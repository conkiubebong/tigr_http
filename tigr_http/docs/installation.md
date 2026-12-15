# Installation

```sh
daomai install tigr_http
```

`daomai install` does not install dependencies. Install what the imports you use need:

| Import | Also install |
| --- | --- |
| parser, serializer, connections, `pull`, `router`, `server`, `multipart`, `params`, `serve`, `httpdate`, `negotiate`, `oneshot`, `client`, `wire`, `json` | nothing |
| `netserver`, `netclient` | `tigr-net-0.2.1` |
| `static_windows` | `tigr-net-0.2.1`, `tigr-fs-0.1.1`, `tigr-win32-0.1.0` |
| `static_linux` | `tigr-net-0.2.1`, `tigr-fs-0.1.1` |
| `gzip` | `tigr_compression`, `tigr_deflate`, `tigr-bytesutil-0.1.5`, `tigr-base64-0.1.5`, `tigr-checksums-0.2.0` (see [compression](compression.md) for the versions) |
| `cookies` | `tigr-cookie-0.1.0`, `tigr-url-0.2.0` |

The package import `tigr_http` and `tigr_http.stream`, `.streams` and `.transport` use the `net` module of the language.

On Linux, tigr_net needs a one-line file named `tigr_net_sys.tg` next to your program:

```text
from tigr_net.linux.sys import *
```
