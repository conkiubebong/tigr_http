# Testing

```sh
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_tests.ps1 [-Daomai PATH] [-Linux] [-Interop] [-Net PATH] [-Compression PATH] [-Deflate PATH]
```

The script runs the tests in the interpreter, with `--strict`, natively and, with `-Linux`, in WSL Debian. The gzip and cookie tests use checkouts of tigr_compression, tigr_deflate, tigr_bytesutil, tigr_base64, tigr_checksums, tigr_cookie and tigr_url beside this repository.

| Test | Compares with | Checks |
| --- | --- | --- |
| `core_test`, `handler_test`, `fuzz_test`, probes | unit tests; fuzz with input cut in pieces | 93, 17, 5310 runs |
| `golden_test` | Rust httparse 1.10.1 and Go `net/http` (24 documented divergences) | 236 |
| `golden_serve` | Go `http.ServeContent` | 459 |
| `golden_multipart` | Go `mime/multipart` reader and writer | 397 |
| `golden_params` | Go `mime.ParseMediaType` | 59 |
| `test_optional` | gzip, `Accept-Encoding`, cookies | 33 |
| `interop/run_interop.ps1` (`-Interop`, needs Go) | server against the Go `net/http` client, client against a Go server | 89 per platform |

The Go and Rust programs under [`tests/golden`](../../tests/golden) regenerate the vectors.

## Output queue regression

`tests/output_queue_regression.tg` is a native server/client gate for large whole
responses, pipelined response ordering, eight paused readers with small socket
send buffers, streamed output backpressure, and write-timeout recovery. It checks
every delivered body byte and asserts that retained queue length is bounded by
`2 * pending + 1048576`; unused prefix bytes never count as pending output.

Build it with the same tigr_net source as the server, then run these in separate
terminals (the server uses port 32374 here):

```sh
daomai build tests/output_queue_regression.tg --path . --path ../tigr_net --release -o queue-test
./queue-test server 32374
./queue-test client 127.0.0.1:32374
curl http://127.0.0.1:32374/quit
```

For a Linux cross-build, select `from tigr_net.linux.sys import *` in the local
`tigr_net_sys.tg` as described in [platforms](platforms.md). The client prints
`OUTPUT-QUEUE-OK`, and `/quit` shuts the owned fixture server down gracefully.

Queue prefix reclamation requires both a consumed prefix above 1 MiB and a prefix
at least as large as the remaining suffix. Whole large responses therefore copy
their suffix geometrically rather than after every MiB. Fully drained queues are
still cleared immediately. The native regression passed on Windows and Linux;
the separate 30 MB profile observed 5 suffix copies totaling 28,693,249 bytes,
compared with 26 copies totaling 388,948,690 bytes before this change.

## Pipelined planned responses

`tests/serve_job_pipeline.tg` and its raw client `serve_job_pipeline.mjs` verify
file and in-memory `ServeJob` completion when the next request is already
buffered. The client sends the initial four requests in one TCP write, then
checks every byte across full responses, HEAD, empty content, final-fragment
ranges and keep-alive reuse. Eight paused readers, 4 KiB socket send buffers
and a 1 KiB output threshold exercise partial writes and backpressure.

Select the platform adapter from `tests/fixtures/pipeline/linux` or `windows`
when building. The Windows file adapter also needs tigr_win32. Create a
65,560-byte `payload.bin` with byte `i % 251` and an empty `empty.bin` in the
fixture root, then run the native server with `PORT FILE_ROOT`. Run the raw
client with `node tests/serve_job_pipeline.mjs HOST PORT RESULT.json`, and stop
the owned fixture with `GET /quit` after the client finishes.

The fixed-length final send completes the connection response immediately.
File and memory jobs must therefore mark themselves finished in that same
turn; waiting for the next cursor advance could finish the following response.
The regression fails against v0.4.19 on both Windows and Linux after the third
response (a 206 head is sent without its 24-byte body), and passes 352 exact
responses per platform with the fix. No request/response generation, framing,
deadline or backpressure API changed.

## State of the interop run

Checked on 2026-12-15 with a DaoMai development build and tigr_net 0.2.1:

- The driver builds with `--strict`, which fails on findings inside tigr_net, so `-Interop` stops at the build.
- A copy of the driver without `--strict` passed 88 of 89 checks on windows-x64 and on linux-x64. The failing check is the server memory bound, the growth described in [troubleshooting](troubleshooting.md). The connection limit check (503) also failed in some Windows runs and passed in others.

## Benchmarks

[`tests/benchmarks`](../../tests/benchmarks): `bench_parse.tg` (parser) and `bench_http3.tg` (multipart, `plan_content`, `parse_media_type`; it imports tigr_net for the clock).

```sh
daomai build tests/benchmarks/bench_parse.tg --path . --release -o bench
```
