# Multipart

`tigr_http.multipart` reads and writes multipart bodies (RFC 2046, RFC 7578) without I/O. Decisions follow Go `mime/multipart`.

## Writing and reading a form

`parse_form` reads a whole body that is already in memory. `MultipartWriter` produces the bytes piece by piece.

```tigr
from tigr_http.multipart import MultipartWriter, MultipartLimits, FormResult, parse_form, boundary_of
from tigr_http._bytes import utf8, decode_all, append_bytes

w: MultipartWriter = MultipartWriter("xYzBoundary")
body: list[int] = w.form_field("title", utf8("report"))
append_bytes(body, w.form_file_head("file", "a.txt", "text/plain"))
append_bytes(body, utf8("file content"))
append_bytes(body, w.finish())

boundary: str = boundary_of(w.content_type())
form: FormResult = parse_form(body, boundary, MultipartLimits(), 1000000)
if form.ok:
    for i in range(len(form.parts)):
        print(form.parts[i].name + " " + form.parts[i].filename + " " + decode_all(form.parts[i].data))
else:
    print(form.error)
```

`form.too_large` is true when the data exceeded the last argument.

## Streaming

For large uploads drive `MultipartParser` yourself: `feed` pieces of any size, call `next()` until it returns `MP_NEED_DATA`, and call `feed_eof()` when the body ends. Send each `MP_DATA` piece to a file or another sink.

```tigr
from tigr_http.multipart import MultipartParser, MultipartLimits, MultipartEvent, MP_NEED_DATA, MP_PART, MP_DATA, MP_DONE, MP_ERROR
from tigr_http._bytes import utf8

body: list[int] = utf8("--B\r\nContent-Disposition: form-data; name=\"f\"; filename=\"x/y.bin\"\r\n\r\n0123456789\r\n--B--\r\n")
p: MultipartParser = MultipartParser("B", MultipartLimits())
pos: int = 0
size: int = 0
running: bool = True
while running:
    if pos < len(body):
        p.feed(body[pos:pos + 7])
        pos += 7
    else:
        p.feed_eof()
    while True:
        ev: MultipartEvent = p.next()
        if ev.kind == MP_NEED_DATA:
            break
        if ev.kind == MP_PART:
            print(ev.part.form_name() + " " + ev.part.base_name())
        elif ev.kind == MP_DATA:
            size += len(ev.data)
        elif ev.kind == MP_DONE or ev.kind == MP_ERROR:
            running = False
            break
print(size)
```

Other events: `MP_PART_END`. On `MP_ERROR`, `ev.error` says why.

`file_name()` returns the parameter as sent. Use `base_name()` to strip directory parts before using it as a file name.

## Limits and helpers

`MultipartLimits` defaults: `max_parts` 1000, `max_header_bytes` 10485760, `max_headers` 10000, `max_line_bytes` 65536, `max_chunk` 65536.

`valid_boundary` applies Go's boundary rules. `MultipartWriter.part_head(headers)` starts a part with any headers.

## Where it differs from Go

These are decisions checked by the tests: a truncated part header or final delimiter line is an error (Go reports a clean end of input), a space before the colon of a part header is rejected (RFC 9112), and the bytes handed out before a truncation error differ by the held-back delimiter prefix.
