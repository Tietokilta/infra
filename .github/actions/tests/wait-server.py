"""Scripted HTTP server for the deploy-azure wait tests.

Usage: wait-server.py PORT_FILE. Listens on a free local port and writes it
to PORT_FILE.

GET /seq/<v1>,<v2>,... answers each request to the same path with the next
version in the list, then repeats the last one, in the X-Git-Commit-Sha
header. "500" answers HTTP 500. GET /redirect/<v> answers 302 with
X-Git-Commit-Sha <v> and a Location nothing listens on.
"""

import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

counts = {}
lock = threading.Lock()


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path.startswith("/redirect/"):
            self.send_response(302)
            self.send_header("X-Git-Commit-Sha", self.path.rsplit("/", 1)[-1])
            self.send_header("Location", "http://127.0.0.1:1/not-healthy")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        versions = self.path.rsplit("/", 1)[-1].split(",")
        with lock:
            n = counts.get(self.path, 0)
            counts[self.path] = n + 1
        version = versions[min(n, len(versions) - 1)]
        if version == "500":
            self.send_response(500)
        else:
            self.send_response(200)
            self.send_header("X-Git-Commit-Sha", version)
        self.send_header("Content-Length", "0")
        self.end_headers()


server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.daemon_threads = True
with open(sys.argv[1], "w") as f:
    f.write(str(server.server_address[1]))
server.serve_forever()
