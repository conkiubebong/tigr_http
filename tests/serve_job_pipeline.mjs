// Raw client: four requests in ONE write, exact bodies including HEAD/ranges.
import net from 'node:net';
import fs from 'node:fs';
import path from 'node:path';
const host=process.argv[2],port=Number(process.argv[3]),output=process.argv[4];
const payload=Buffer.from(Array.from({length:65560},(_,i)=>i%251));
const definitions=[
  ['GET','/file',200,payload,65560],['GET','/memory',200,payload,65560],
  ['HEAD','/file',200,Buffer.alloc(0),65560],['GET','/memory',206,payload.subarray(65536),24,'bytes=65536-65559'],
  ['GET','/file',206,payload.subarray(0,8),8,'bytes=0-7'],['GET','/emptyfile',200,Buffer.alloc(0),0],
  ['GET','/emptymemory',200,Buffer.alloc(0),0],['HEAD','/memory',200,Buffer.alloc(0),65560],
  ['GET','/file',206,payload.subarray(65536),24,'bytes=65536-65559'],['GET','/memory',200,payload,65560],
  ['GET','/nobody',204,Buffer.alloc(0),null]
];
const cases=Array.from({length:4},()=>definitions).flat();
const result={host,port,cases:cases.length,connections:8,checks:[],errors:[]};
const sockets=new Set();
function run(index){return new Promise((resolve,reject)=>{
  const s=net.connect(port,host);sockets.add(s);let buffer=Buffer.alloc(0),sent=0,received=0,done=false;
  const fail=e=>{if(done)return;done=true;e.raw=buffer.subarray(0,1024).toString('hex');s.destroy();reject(e);};
  const fill=()=>{const requests=[];while(sent<cases.length&&sent-received<4){const [method,url,,,,range]=cases[sent++];requests.push(`${method} ${url} HTTP/1.1\r\nHost:fixture\r\nConnection:keep-alive\r\n${range?'Range:'+range+'\r\n':''}\r\n`);}if(requests.length)s.write(requests.join(''));};
  s.setTimeout(15000,()=>fail(new Error(`connection ${index} timeout at ${received}`)));
  s.on('connect',()=>{fill();s.pause();setTimeout(()=>s.resume(),100);});
  s.on('error',fail);s.on('close',()=>{sockets.delete(s);if(!done)fail(new Error(`connection ${index} closed at ${received}`));});
  s.on('data',data=>{buffer=Buffer.concat([buffer,data]);while(!done){
    const end=buffer.indexOf('\r\n\r\n');if(end<0)break;
    const head=buffer.subarray(0,end).toString('latin1'),[method,url,status,body,declared]=cases[received];
    if(!head.startsWith(`HTTP/1.1 ${status} `)){fail(new Error(`bad status ${method} ${url}: ${head.slice(0,80)}`));break;}
    const match=/\r\nContent-Length:\s*(\d+)\r?$/im.exec(head),cl=match?Number(match[1]):null;
    if(cl!==declared){fail(new Error(`length ${method} ${url}: ${cl} expected ${declared}`));break;}
    if(buffer.length<end+4+body.length)break;
    if(!buffer.subarray(end+4,end+4+body.length).equals(body)){fail(new Error(`body ${method} ${url}`));break;}
    buffer=buffer.subarray(end+4+body.length);received++;
    if(received===cases.length){done=true;s.end();resolve(received);break;}fill();
  }});
});}
try{const jobs=Array.from({length:8},(_,i)=>run(i));for(const j of jobs)j.catch(()=>{});const counts=await Promise.all(jobs);result.replies=counts.reduce((a,b)=>a+b,0);result.status='PASS';}
catch(e){result.status='FAIL';result.errors.push({error:String(e.stack||e),rawHex:e.raw});process.exitCode=1;}
finally{for(const s of sockets)s.destroy();fs.mkdirSync(path.dirname(output),{recursive:true});fs.writeFileSync(output,JSON.stringify(result,null,2));console.log(JSON.stringify(result));}
