# Local HTTP for desktop applications

Import `tigr_http.loopback` when a native application needs to expose a small local browser interface. It uses `tigr_net_sys` directly and the existing HTTP parser and serializer. On Linux use the same platform selector as the socket server.

```tigr
from tigr_http.loopback import Loopback, read_request, reply
from tigr_http.message import text_response

listener: Loopback = Loopback(0)
if listener.fd >= 0:
    print(listener.port)
    conn: int = listener.accept(10000)
    if conn >= 0:
        request = read_request(conn)
        answer = text_response(200, "Hello") if request.method == "GET" else text_response(400, "Bad request")
        reply(conn, answer)
    listener.close()
```

`Loopback(port)` binds to IPv4 loopback. A port of zero selects an available port. The resulting port is available as `port`. A negative `fd` signals failure. `accept(timeout_ms)` returns an open connection descriptor or a negative value. `close()` releases the listener.

`read_request(fd)` reads a request head of up to 24 KiB within two seconds. A request with a body, invalid fields or a timed-out head returns a request with an empty method.

`reply(fd, response)` writes one response with Content-Length and closes the connection. The total write deadline is five seconds. There is one request per connection. The application controls authorization, routing and storage. For local browser applications, check Host and use a per-session credential for private routes.
