# Cookies

`tigr_http.cookies` uses tigr-cookie; see [installation](installation.md). It reads no clock: `now` is Unix seconds that you pass in.

- Server: `request_cookies(req)`, `request_cookie(req, name)`, `set_cookie(resp, cookie)`, `delete_cookie(resp, name, path="/")`.
- Client: `response_cookies(resp)`, `jar_apply(jar, url, req, now)`, `jar_store(jar, url, resp, now)`.

```tigr
from tigr_http.cookies import request_cookie, set_cookie, jar_apply, jar_store
from tigr_http.message import Request, Response
from cookie import Cookie, CookieJar, PublicSuffixList

req: Request = Request("GET", "/")
req.headers.add("Cookie", "a=1; sid=xyz")
print(request_cookie(req, "sid"))

resp: Response = Response(200)
c: Cookie = Cookie("token", "abc")
c.path = "/"
c.http_only = True
c.max_age = 600
set_cookie(resp, c)
print(resp.headers.get("Set-Cookie"))

psl: PublicSuffixList = PublicSuffixList()
jar: CookieJar = CookieJar(psl)
jar_store(jar, "http://example.com/login", resp, 1000)
next_req: Request = Request("GET", "/home")
jar_apply(jar, "http://example.com/home", next_req, 1100)
print(next_req.headers.get("Cookie"))
```
