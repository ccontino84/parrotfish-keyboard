#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""The Chinese pinyin data the settings download: data/chinese.json pins
each file of tools/data/build-chinese.sh's output in a GitHub release,
gzipped, with its size and SHA-256 (compressed and not). The data builds
the same on every machine, so the built files must match the pinned ones.

  chinese-release.py check DATA_DIR PINNED_JSON
      the built data is the pinned one
  chinese-release.py prepare DATA_DIR PINNED_JSON TAG OUT_DIR
      FILE.gz of each file in OUT_DIR, to publish as release TAG, and
      PINNED_JSON pointing at them
  chinese-release.py fetch PINNED_JSON OUT_DIR [FROM_DIR]
      the pinned files in OUT_DIR (the RPM's offline package): copied from
      FROM_DIR (a local build), else downloaded from the release
  chinese-release.py tag PINNED_JSON
      the release it pins

PINNED_JSON: {"base": URL of the releases' downloads, "tag": TAG, "files":
[{"name", "size", "sha256", "gzSize", "gzSha256"}]}
"""
import gzip
import hashlib
import json
import os
import shutil
import sys
import urllib.request

BASE = "https://github.com/ccontino84/parrotfish-keyboard/releases/download"


def read(data_dir):
    """Every file build-chinese.sh wrote (their names: the pins' only list)."""
    out = {}
    for name in sorted(os.listdir(data_dir)):
        path = os.path.join(data_dir, name)
        if os.path.isfile(path) and not name.startswith("."):
            with open(path, "rb") as f:
                out[name] = f.read()
    return out


def check(data_dir, pinned):
    with open(pinned, encoding="utf-8") as f:
        pins = {p["name"]: p for p in json.load(f)["files"]}
    built = read(data_dir)
    problems = [name for name, content in built.items()
                if name not in pins or pins[name]["sha256"] != hashlib.sha256(content).hexdigest()]
    problems += [name + " missing" for name in pins if name not in built]
    if problems:
        sys.exit("Chinese data changed (" + ", ".join(problems) + "): publish it and commit " + pinned)


def prepare(data_dir, pinned, tag, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    files = []
    for name, content in read(data_dir).items():
        packed = gzip.compress(content, compresslevel=9, mtime=0)   # the same bytes every time
        with open(os.path.join(out_dir, name + ".gz"), "wb") as f:
            f.write(packed)
        files.append({"name": name, "size": len(content), "sha256": hashlib.sha256(content).hexdigest(),
                      "gzSize": len(packed), "gzSha256": hashlib.sha256(packed).hexdigest()})
    with open(pinned, "w", encoding="utf-8") as f:
        json.dump({"base": BASE, "tag": tag, "files": files}, f, indent=1)
        f.write("\n")


def fetch(pinned, out_dir, from_dir=None):
    with open(pinned, encoding="utf-8") as f:
        pins = json.load(f)
    os.makedirs(out_dir, exist_ok=True)
    for p in pins["files"]:
        out = os.path.join(out_dir, p["name"])
        if os.path.exists(out) and hashlib.sha256(open(out, "rb").read()).hexdigest() == p["sha256"]:
            continue
        if from_dir:
            with open(os.path.join(from_dir, p["name"]), "rb") as f:
                content = f.read()
        else:
            url = f"{pins['base']}/{pins['tag']}/{p['name']}.gz"
            with urllib.request.urlopen(url) as r:
                content = gzip.decompress(r.read())
        if hashlib.sha256(content).hexdigest() != p["sha256"]:
            sys.exit(f"{p['name']}: not the pinned file ({from_dir or pins['tag']})")
        with open(out + ".part", "wb") as f:
            f.write(content)
        shutil.move(out + ".part", out)


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "check":
        check(sys.argv[2], sys.argv[3])
    elif len(sys.argv) == 6 and sys.argv[1] == "prepare":
        prepare(*sys.argv[2:])
    elif len(sys.argv) in (4, 5) and sys.argv[1] == "fetch":
        fetch(*sys.argv[2:])
    elif len(sys.argv) == 3 and sys.argv[1] == "tag":
        with open(sys.argv[2], encoding="utf-8") as f:
            print(json.load(f)["tag"])
    else:
        sys.exit(__doc__)
