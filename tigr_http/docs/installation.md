# Installation

```sh
daomai install tigr_http
```

`daomai install` does not install dependencies. Install what the imports you use need:

| Import | Also install |
| --- | --- |
| parser, serializer, connections, `pull`, `router`, `server`, `multipart`, `params`, `serve`, `httpdate`, `negotiate`, `oneshot`, `client`, `wire`, `json` | nothing |
| `netserver`, `netclient` | `tigr_net-0.3.0` |
| `static_windows` | `tigr_net-0.3.0`, `tigr_fs-0.1.1`, `tigr_win32-0.2.0` |
| `static_linux` | `tigr_net-0.3.0`, `tigr_fs-0.1.1` |
| `gzip` | `tigr_compression`, `tigr_deflate`, `tigr_bytesutil-0.2.0`, `tigr_base64-0.2.0`, `tigr_checksums-0.3.0` (see [compression](compression.md) for the versions) |
| `cookies` | `tigr_cookie-0.2.0`, `tigr_url-0.3.0` |

The package import `tigr_http` and `tigr_http.stream`, `.streams` and `.transport` use the `net` module of the language.

On Linux, tigr_net needs a one-line file named `tigr_net_sys.tg` next to your program:

```text
from tigr_net.linux.sys import *
```
