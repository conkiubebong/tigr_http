# Utilities

## Media type parameters and HTTP dates

`parse_media_type` reads `Content-Type` and `Content-Disposition` values as Go's `mime.ParseMediaType` does, RFC 2231 included. `format_http_date` writes the IMF-fixdate form; `parse_http_date` also reads RFC 850 and asctime and returns -1 for other text.

```tigr
from tigr_http.params import parse_media_type, MediaParams
from tigr_http.httpdate import format_http_date, parse_http_date

m: MediaParams = parse_media_type("attachment; filename*=utf-8''caf%C3%A9.txt")
print(m.media_type + " " + m.param("filename"))
print(format_http_date(784111777))
print(parse_http_date("Sun, 06 Nov 1994 08:49:37 GMT"))
```

## JSON tokens

`tigr_http.json` composes JSON from encoded tokens: `json_string`, `json_int`, `json_bool`, `json_null`, `json_array`, `json_object` with `JsonField`. It returns an empty string when the byte budget (default 1048576) is exceeded or a field name repeats. It does not parse JSON.

```tigr
from tigr_http.json import JsonField, json_object, json_array, json_string, json_int, json_bool, json_null

items: list[str] = [json_int(1), json_int(2)]
fields: list[JsonField] = [JsonField("name", json_string("tigr")), JsonField("list", json_array(items)), JsonField("ok", json_bool(True)), JsonField("none", json_null())]
print(json_object(fields))
```

## The `str` API

`tigr_http.wire` keeps the v0.1.x API for whole messages as text: `build_request`, `parse_request`, `parse_response`, `serialize_response`, with `HttpRequest` and `HttpResponse`. New code should use [the protocol core](protocol.md), which keeps binary bodies and repeated headers.

```tigr
from tigr_http.wire import HttpRequest, HttpResponse, build_request, parse_request, serialize_response, parse_response

text: str = build_request("GET", "/", "example.com", {}, "")
r: HttpRequest = parse_request(text)
print(r.method + " " + r.headers["host"])
out: str = serialize_response(HttpResponse(200, "OK", {}, "hi"))
back: HttpResponse = parse_response(out)
print(str(back.status) + " " + back.body)
```
