# Platforms

| Target | What the tests cover |
| --- | --- |
| windows-x64 | interpreter, `--strict`, native builds, loopback, and the interop run with Go |
| linux-x64 (cross-built, run in WSL Debian) | core, golden vectors (httparse, Go serve, multipart, params), fuzz, loopback with `PullSession`, and the interop driver |

Not covered:

- `server.tg` and `streams.tg` on Linux (virtual calls).
- `gzip` and `cookies` on Linux (not tested there by this module).
- macOS and Android: not verified.
- TLS: only the transport interface exists, tested with a stand-in layer.

See [testing](testing.md) for the current state of the interop run.
