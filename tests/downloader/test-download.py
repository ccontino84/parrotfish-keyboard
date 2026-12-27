#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""parrotfish-download language CODE and chinese DIR against a local HTTP
server: the download, its checks, resuming, and that a failed download
leaves the installed data as it was.

usage: test-download.py PARROTFISH_DOWNLOAD
"""
import gzip
import hashlib
import http.server
import json
import os
import subprocess
import sys
import tempfile
import threading

PROGRAM = sys.argv[1]
failures = 0


def check(ok, what, got=""):
    global failures
    if not ok:
        failures += 1
        print(f"FAIL {what}" + (f": {got}" if got else ""))


class Server(http.server.BaseHTTPRequestHandler):
    files = {}         # path: bytes
    ranges = True      # answers Range with 206
    requests = []

    def do_GET(self):
        Server.requests.append((self.path, self.headers.get("Range")))
        body = Server.files.get(self.path)
        if body is None:
            body = b"Not Found"   # as short as GitHub's
            self.send_response(404)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        start = 0
        rng = self.headers.get("Range")
        if rng and Server.ranges:
            start = int(rng.split("=")[1].rstrip("-"))
            self.send_response(206)
            self.send_header("Content-Range", f"bytes {start}-{len(body) - 1}/{len(body)}")
        else:
            self.send_response(200)
        self.send_header("Content-Length", str(len(body) - start))
        self.end_headers()
        self.wfile.write(body[start:])

    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Server)
threading.Thread(target=server.serve_forever, daemon=True).start()
base = f"http://127.0.0.1:{server.server_port}"

tmp = tempfile.mkdtemp()
data = os.path.join(tmp, "data")
home = os.path.join(tmp, "home")
dicts = os.path.join(home, ".local/share/parrotfish-keyboard/dictionaries")
os.makedirs(data)
env = dict(os.environ, PARROTFISH_DATA_DIR=data, HOME=home)


def sha(b):
    return hashlib.sha256(b).hexdigest()


def publish(code, content, path=None, gz_hash=None, pfd_hash=None, size=None):
    """Serves CODE's dictionary and lists it in languages.json."""
    gz = gzip.compress(content, mtime=0)
    path = path or f"/languages-1/{code}.pfd.gz"
    Server.files[path] = gz
    catalog = {}
    if os.path.exists(os.path.join(data, "languages.json")):
        catalog = json.load(open(os.path.join(data, "languages.json")))
    catalog[code] = {"name": code, "download": {
        "url": base + path, "size": size or len(gz), "sha256": gz_hash or sha(gz),
        "pfdSize": len(content), "pfdSha256": pfd_hash or sha(content)}}
    json.dump(catalog, open(os.path.join(data, "languages.json"), "w"))
    return gz


def run(code):
    p = subprocess.run([PROGRAM, "language", code], env=env, capture_output=True, text=True, timeout=60)
    return p.returncode, p.stdout.strip().splitlines()


def installed(code):
    pfd = os.path.join(dicts, code + ".pfd")
    if not os.path.exists(pfd) or not os.path.exists(pfd + ".sha256"):
        return None
    return open(pfd, "rb").read(), open(pfd + ".sha256").read().strip()


first = b"the first dictionary " * 5000
second = b"the second dictionary " * 6000

# A download.
publish("xx", first)
code, out = run("xx")
check(code == 0 and out[-1] == "done", "download", " | ".join(out))
check(installed("xx") == (first, sha(first)), "the dictionary and its record")
check(sorted(os.listdir(dicts)) == ["xx.pfd", "xx.pfd.sha256"], "nothing else left", str(os.listdir(dicts)))
check(any(line.startswith("progress ") for line in out), "progress lines")

# An update replaces it.
publish("xx", second)
code, out = run("xx")
check(code == 0 and installed("xx") == (second, sha(second)), "update", " | ".join(out))

# A damaged download, or a dictionary not as listed: the old one stays.
publish("xx", first, gz_hash="0" * 64)
code, out = run("xx")
check(code == 1 and out[-1] == "error checksum xx.pfd.gz", "wrong .gz hash", " | ".join(out))
check(installed("xx") == (second, sha(second)), "old one kept after a damaged download")
publish("xx", first, pfd_hash="1" * 64)
code, out = run("xx")
check(code == 1 and out[-1] == "error checksum xx.pfd", "wrong dictionary hash", " | ".join(out))
check(installed("xx") == (second, sha(second)), "old one kept after a wrong dictionary")
check(sorted(os.listdir(dicts)) == ["xx.pfd", "xx.pfd.sha256"], "failed files removed", str(os.listdir(dicts)))

# Resumed from a partial file: only the rest is asked for.
gz = publish("yy", first)
with open(os.path.join(dicts, "yy.pfd.gz.part"), "wb") as f:
    f.write(gz[:100])
Server.requests.clear()
code, out = run("yy")
check(code == 0 and installed("yy") == (first, sha(first)), "resumed", " | ".join(out))
check(Server.requests == [("/languages-1/yy.pfd.gz", "bytes=100-")], "asked for the rest", str(Server.requests))

# A server that ignores Range: starts over.
Server.ranges = False
gz = publish("zz", first)
with open(os.path.join(dicts, "zz.pfd.gz.part"), "wb") as f:
    f.write(gz[:100])
code, out = run("zz")
check(code == 0 and installed("zz") == (first, sha(first)), "no partial answer: starts over", " | ".join(out))
Server.ranges = True

# A partial file of an older version, or a damaged one: fetched again whole, once.
gz = publish("st", second)
with open(os.path.join(dicts, "st.pfd.gz.part"), "wb") as f:
    f.write(gzip.compress(first, mtime=0)[:100])
Server.requests.clear()
code, out = run("st")
check(code == 0 and installed("st") == (second, sha(second)), "older partial file", " | ".join(out))
check([r for _, r in Server.requests] == ["bytes=100-", None], "asked again for all of it", str(Server.requests))
publish("st", first, gz_hash="0" * 64)
with open(os.path.join(dicts, "st.pfd.gz.part"), "wb") as f:
    f.write(gz[:100])
Server.requests.clear()
code, out = run("st")
check(code == 1 and out[-1] == "error checksum st.pfd.gz" and len(Server.requests) == 2, "again only once",
      f"{out} {Server.requests}")

# A partial file as long as the whole one: there is no rest to ask for.
gz = publish("fu", first)
with open(os.path.join(dicts, "fu.pfd.gz.part"), "wb") as f:
    f.write(gz)
Server.requests.clear()
code, out = run("fu")
check(code == 0 and installed("fu") == (first, sha(first)), "full partial file", " | ".join(out))
check([r for _, r in Server.requests] == [None], "asked for all of it", str(Server.requests))

# An error keeps the partial file.
gz = publish("ke", first)
del Server.files["/languages-1/ke.pfd.gz"]
with open(os.path.join(dicts, "ke.pfd.gz.part"), "wb") as f:
    f.write(gz[:100])
code, out = run("ke")
check(code == 1 and open(os.path.join(dicts, "ke.pfd.gz.part"), "rb").read() == gz[:100],
      "partial file kept after an error", " | ".join(out))

# Not found, too short, not listed.
publish("nf", first, path="/elsewhere/nf.pfd.gz")
del Server.files["/elsewhere/nf.pfd.gz"]
code, out = run("nf")
check(code == 1 and out[-1].startswith("error network"), "not found", " | ".join(out))
gz = Server.files["/elsewhere/nf.pfd.gz"] = gzip.compress(first, mtime=0)
code, out = run("nf")
check(code == 0 and installed("nf") == (first, sha(first)), "found later: the error page isn't in the file", " | ".join(out))
gz = publish("sh", first)
publish("sh", first, size=len(gz) + 10, gz_hash=sha(gz))
code, out = run("sh")
check(code == 1 and out[-1] == "error network incomplete sh.pfd.gz", "too short", " | ".join(out))
code, out = run("qq")
check(code == 1 and out == ["error unavailable"], "not in languages.json", " | ".join(out))

# The Chinese data: several files, all checked before any replaces the
# old ones; DIR/version last.
cdir = os.path.join(dicts, "zh-Hans")


def publish_chinese(tag, files, bad=None):
    pins = []
    for name, content in files.items():
        gz = gzip.compress(content, mtime=0)
        Server.files[f"/{tag}/{name}.gz"] = gz
        pins.append({"name": name, "size": len(content), "gzSize": len(gz), "gzSha256": sha(gz),
                     "sha256": "2" * 64 if name == bad else sha(content)})
    json.dump({"base": base, "tag": tag, "files": pins}, open(os.path.join(data, "chinese.json"), "w"))


def run_chinese():
    p = subprocess.run([PROGRAM, "chinese", cdir], env=env, capture_output=True, text=True, timeout=60)
    return p.returncode, p.stdout.strip().splitlines()


def chinese():
    if not os.path.exists(os.path.join(cdir, "version")):
        return None
    return {n: open(os.path.join(cdir, n), "rb").read() for n in sorted(os.listdir(cdir)) if n != "version"}


one = {"a.dict": b"first a " * 4000, "b.lm": b"first b " * 9000}
two = {"a.dict": b"second a " * 4000, "b.lm": b"second b " * 9000}
publish_chinese("chinese-1", one)
code, out = run_chinese()
check(code == 0 and out[-1] == "done", "Chinese download", " | ".join(out))
check(chinese() == one, "Chinese files", str(os.listdir(cdir)))
check(open(os.path.join(cdir, "version")).read().strip() == "chinese-1", "version written")
publish_chinese("chinese-2", two, bad="b.lm")
code, out = run_chinese()
check(code == 1 and out[-1] == "error checksum b.lm", "a wrong file", " | ".join(out))
check(chinese() == one, "the old data kept whole", str(os.listdir(cdir)))
publish_chinese("chinese-2", two)
code, out = run_chinese()
check(code == 0 and chinese() == two, "Chinese update", " | ".join(out))
os.remove(os.path.join(data, "chinese.json"))
code, out = run_chinese()
check(code == 1 and out == ["error unavailable"], "no chinese.json", " | ".join(out))

server.shutdown()
print(f"{failures} failures" if failures else "all passed")
sys.exit(1 if failures else 0)
