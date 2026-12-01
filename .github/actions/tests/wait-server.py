"""Scripted HTTP server for the deploy-azure wait tests.

Usage: wait-server.py PORT_FILE. Listens on a free local port and writes it
to PORT_FILE.

Paths:
  /seq/<v1>,<v2>,...  Each request to the same path answers the next version
                      in the list, then repeats the last one. The version goes
                      in the X-App-Version header and in the body as
                      "App 1.0 <version>". A version of "500" answers HTTP 500
                      and "none" answers 200 without a header or version.
  /redirect/<v>       302 to /seq/<v>.
  /slow/<s>/<v>       Waits <s> seconds, then answers like /seq/<v>.
  /no-cache/<v>       Like /seq/<v>, but 400 without "Cache-Control: no-cache".
"""

import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

counts = {}
lock = threading.Lock()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self, version):
        if version == "500":
            self.send_response(500)
            self.end_headers()
            return
        body = b"healthy\n" if version == "none" else f"App 1.0 {version}\n".encode()
        self.send_response(200)
        if version != "none":
            self.send_header("X-App-Version", version)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        parts = self.path.strip("/").split("/")
        kind = parts[0]
        if kind == "seq":
            versions = parts[1].split(",")
            with lock:
                n = counts.get(self.path, 0)
                counts[self.path] = n + 1
            self.answer(versions[min(n, len(versions) - 1)])
        elif kind == "redirect":
            self.send_response(302)
            self.send_header("Location", f"/seq/{parts[1]}")
            self.end_headers()
        elif kind == "slow":
            time.sleep(float(parts[1]))
            self.answer(parts[2])
        elif kind == "no-cache":
            if self.headers.get("Cache-Control") != "no-cache":
                self.send_response(400)
                self.end_headers()
            else:
                self.answer(parts[1])
        else:
            self.send_response(404)
            self.end_headers()


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.daemon_threads = True
with open(sys.argv[1], "w") as f:
    f.write(str(server.server_address[1]))
server.serve_forever()
