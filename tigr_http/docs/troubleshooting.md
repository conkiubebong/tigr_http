# Troubleshooting

## A server's memory keeps growing

Native Tigr frees owned values at the end of their scope only when the ownership pass can prove who owns them. A finding anywhere in the program (E0403, E0406, E0407, E0650...) makes values of that type shared, program-wide, and shared values are not freed. `daomai build` without `--strict` accepts such a program silently.

- Build servers with `daomai build --strict`, or look at `daomai build --explain-shared`.
- tigr-net 0.2.1 has such findings (`addr.tg`, `sock.tg`). With it a server grows with the bytes it transfers.
- tigr-deflate and tigr-compression can have findings too, so keep run-time gzip out of long-running servers or accept the growth.

## `daomai run` fails with sockets

`netserver` and `netclient` use tigr-net, which needs a native build (`daomai build`).

## Module not found

`daomai install` does not install dependencies; see [installation](installation.md). For `gzip`, see the version requirement in [compression](compression.md).

## Linux build cannot find `tigr_net_sys`

Put the one-line file described in [installation](installation.md) next to your program.

## Known limits

- HTTP/1.1 only. No HTTP/2 (see tigr-http2).
- No upgrade helper beyond `take_upgraded` and `detach`.
- `netclient` speaks `http://` only: no redirects, no pooling, no TLS (`tigr-tls` can carry the sans-IO `ClientSession`).
- The `str` socket helpers (`stream`, `transport`) read at most 4096 bytes per call and carry UTF-8 text only.
- Router captures are not percent-decoded.
- Static files: no directory listing, no content sniffing.
