"""Serve a Flutter web build and proxy the OREUM IT API on the same origin.

python scripts/preview.py --port 8080

- /api/*                         -> https://www.oreumit.com/api/* (every method)
- /assets/i18n/*, /assets/data/* -> https://www.oreumit.com/assets/* when the
  build has no such file (web dictionaries, static data)
- any other unknown path         -> index.html (SPA fallback for go_router URLs)

Request bodies (JSON or binary, up to 8 MB) and the Authorization, Cookie and
Set-Cookie headers are forwarded so member and community calls work. The
upstream is always www.oreumit.com: the apex domain 308-redirects and drops
bodies. No credentials are stored. Binds to localhost only.
"""
import argparse
import functools
import http.server
import pathlib
import urllib.error
import urllib.request

UPSTREAM = 'https://www.oreumit.com'
MAX_BODY = 8 * 1024 * 1024
FORWARD_REQUEST = ('Content-Type', 'Accept', 'Accept-Language', 'Authorization', 'Cookie', 'If-None-Match', 'Range')
FORWARD_RESPONSE = ('Content-Type', 'Content-Disposition', 'ETag', 'Cache-Control', 'Last-Modified', 'Retry-After')
SITE_ASSETS = ('/assets/i18n/', '/assets/data/')


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


_opener = urllib.request.build_opener(_NoRedirect)


class Handler(http.server.SimpleHTTPRequestHandler):
    def _route(self):
        path = self.path.split('?', 1)[0]
        if path.startswith('/api/'):
            self.proxy()
            return
        if self.command not in ('GET', 'HEAD'):
            self.send_error(405)
            return
        local = pathlib.Path(self.translate_path(path))
        if path.startswith(SITE_ASSETS) and not local.is_file():
            self.proxy()
            return
        if not local.exists() and '.' not in path.rsplit('/', 1)[-1]:
            self.path = '/index.html'
        if self.command == 'HEAD':
            super().do_HEAD()
        else:
            super().do_GET()

    do_GET = do_HEAD = do_POST = do_PUT = do_PATCH = do_DELETE = _route

    def do_OPTIONS(self):
        # Same-origin requests need no CORS preflight; answer politely anyway.
        self.send_response(204)
        self.send_header('Allow', 'GET, HEAD, POST, PUT, PATCH, DELETE, OPTIONS')
        self.end_headers()

    def proxy(self):
        try:
            length = int(self.headers.get('Content-Length', '0') or '0')
        except ValueError:
            self.send_error(400)
            return
        if length > MAX_BODY:
            self.send_error(413)
            return
        data = self.rfile.read(length) if length else None
        headers = {k: self.headers[k] for k in FORWARD_REQUEST if self.headers.get(k)}
        headers.setdefault('Accept', 'application/json')
        request = urllib.request.Request(UPSTREAM + self.path, data=data, method=self.command, headers=headers)
        try:
            response = _opener.open(request, timeout=130)
        except urllib.error.HTTPError as error:
            response = error
        except (OSError, urllib.error.URLError):
            self.send_error(502, 'Upstream API unavailable')
            return
        with response:
            content = response.read()
            self.send_response(response.status)
            for name in FORWARD_RESPONSE:
                value = response.headers.get(name)
                if value:
                    self.send_header(name, value)
            for cookie in response.headers.get_all('Set-Cookie') or []:
                # Local preview runs on http://127.0.0.1 — drop Secure so the
                # browser keeps the community guest cookie.
                self.send_header('Set-Cookie', cookie.replace('; Secure', '').replace('; secure', ''))
            if not response.headers.get('Cache-Control'):
                self.send_header('Cache-Control', 'no-store')
            self.send_header('Content-Length', str(len(content)))
            self.end_headers()
            if self.command != 'HEAD':
                self.wfile.write(content)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', type=int, default=8080)
    args = parser.parse_args()
    root = pathlib.Path(__file__).resolve().parents[1] / 'build' / 'web'
    if not (root / 'index.html').exists():
        parser.error('Run flutter build web first.')
    server = http.server.ThreadingHTTPServer(('127.0.0.1', args.port), functools.partial(Handler, directory=str(root)))
    print(f'OREUM IT preview: http://127.0.0.1:{args.port}  (API -> {UPSTREAM})', flush=True)
    server.serve_forever()
