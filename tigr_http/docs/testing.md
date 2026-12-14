# Testing

```sh
powershell -NoProfile -ExecutionPolicy Bypass -File tests/run_tests.ps1 [-Daomai PATH] [-Linux] [-Interop] [-Net PATH] [-Compression PATH] [-Deflate PATH]
```

The script runs the tests in the interpreter, with `--strict`, natively and, with `-Linux`, in WSL Debian. The gzip tests use checkouts of tigr-compression and tigr-deflate (default: beside this repository). The other optional dependencies are installed with `daomai install`, which needs the network.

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

## State of the interop run

Checked on 2026-12-15 with a DaoMai development build and tigr-net 0.2.1:

- The driver builds with `--strict`, which fails on findings inside tigr-net, so `-Interop` stops at the build.
- A copy of the driver without `--strict` passed 88 of 89 checks on windows-x64 and on linux-x64. The failing check is the server memory bound, the growth described in [troubleshooting](troubleshooting.md). The connection limit check (503) also failed in some Windows runs and passed in others.

## Benchmarks

[`tests/benchmarks`](../../tests/benchmarks): `bench_parse.tg` (parser) and `bench_http3.tg` (multipart, `plan_content`, `parse_media_type`; it imports tigr-net for the clock).

```sh
daomai build tests/benchmarks/bench_parse.tg --path . --release -o bench
```
