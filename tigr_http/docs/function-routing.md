# Function routing

`FnMux` provides the same method/path matching as `Mux` while storing ordinary
Tigr function values. It is useful when an application port has top-level
handlers or closures and does not need virtual method dispatch.

```tigr
from tigr_http.fnserver import FnMux
from tigr_http.message import Request, Response, text_response

def health(req: Request) -> Response:
    return text_response(200, "ok\n")

mux = FnMux()
mux.get("/health", health)
```

The route table owns the function values. `serve` returns 404, 405 with an
`Allow` header, or 400 using the same rules as `tigr_http.server.Mux`.
