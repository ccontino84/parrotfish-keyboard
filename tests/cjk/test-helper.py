#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""The Chinese helper parrotfish-cjk with the real pinyin data
(tools/data/build-chinese.sh): conversion, partial selection, Backspace,
raw commits, learning on and off, clearing and reloading it, its count, the same candidates in
every run, missing data, idle exit (not while pinyin is pending).
  test-helper.py HELPER DATA_DIR"""

import os
import select
import subprocess
import sys
import tempfile

HELPER, DATA = sys.argv[1], sys.argv[2]
failures = 0


def check(ok, what, got=""):
    global failures
    if not ok:
        failures += 1
        print(f"FAIL {what}" + (f": {got}" if got != "" else ""))


def esc(s):
    return s.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n")


def unesc(s):
    out, i = [], 0
    while i < len(s):
        if s[i] == "\\" and i + 1 < len(s):
            out.append({"t": "\t", "n": "\n"}.get(s[i + 1], s[i + 1]))
            i += 2
        else:
            out.append(s[i])
            i += 1
    return "".join(out)


class Helper:
    def __init__(self, user, idle=60, glyphs=None):
        args = [HELPER, DATA, user, str(idle)] + ([glyphs] if glyphs else [])
        self.p = subprocess.Popen(args, stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1)
        self.seq = 0
        check(self.line() == ["0", "0", "ready"], "ready first")

    def line(self):
        return [unesc(f) for f in self.p.stdout.readline().rstrip("\n").split("\t")]

    def ask(self, *fields):
        """The replies to one request, until its "." line."""
        self.seq += 1
        self.p.stdin.write("\t".join(["1", str(self.seq)] + [esc(f) for f in fields]) + "\n")
        replies = []
        while True:
            r = self.line()
            check(r[:2] == ["1", str(self.seq)], "reply of the request", r)
            if r[2:] == ["."]:
                return replies
            replies.append(r[2:])

    def state(self, *fields):
        r = self.ask(*fields)[-1]
        check(r[0] == "state", "a state", r)
        check(len(r[4]) == len(r) - 5 and set(r[4]) <= {"0", "1"}, "a flag for each candidate", r[:5])
        return {"preedit": r[1], "cursor": int(r[2]), "count": int(r[3]), "candidates": r[5:],
                "whole": [f == "1" for f in r[4]]}

    def close(self):
        self.p.stdin.close()
        self.p.wait(10)


with tempfile.TemporaryDirectory() as user:
    h = Helper(user)
    check(h.ask("config", "page=10") == [["ok"]], "config")

    s = h.state("key", "nihao")
    check(s["preedit"] == "ni hao" and s["cursor"] == 6, "preedit and cursor", s)
    check("你好" in s["candidates"][:3], "你好 among the first", s["candidates"])
    check(s["count"] > len(s["candidates"]) == 10, "one page of many", s["count"])
    page = h.ask("page", "1")[0]
    check(page[:3] == ["candidates", "1", str(s["count"])] and len(page[3]) == 10 and len(page) == 14,
          "second page", page[:4])
    whole = dict(zip(s["candidates"], s["whole"]))
    check(whole.get("你好") is True, "你好 takes all the pinyin", whole)
    check(any(not w for w in s["whole"]), "single characters don't", whole)

    # Partial selection, Backspace undoing it, then the rest.
    h.state("reset")
    s = h.state("key", "womenyiqi")
    i = s["candidates"].index("我们") if "我们" in s["candidates"] else -1
    check(i >= 0, "我们 offered", s["candidates"])
    check(not s["whole"][i], "我们 takes only part", s["whole"])
    r = h.ask("select", str(i))
    check(len(r) == 1 and r[0][1].startswith("我们") and "yi" in r[0][1], "partial: 我们 then the pinyin", r)
    rest = dict(zip(r[0][5:], [f == "1" for f in r[0][4]]))
    check(rest.get("一起") is True, "after it, 一起 takes the rest", rest)
    s = h.state("backspace")
    check(s["preedit"] == "wo men yi qi", "Backspace undid the selection", s["preedit"])
    r = h.ask("select", str(i))
    r = h.ask("first")
    check(r[0] == ["commit", "我们一起"] and r[1][1] == "", "first commits the rest", r)

    r = h.ask("predict")
    check(r[0][0] == "predictions" and len(r[0]) > 1, "next words after a commit", r)

    # Raw: the selected part and the letters as typed.
    h.state("key", "nihaoabc")
    r = h.ask("raw")
    check(r[0] == ["commit", "nihaoabc"], "raw letters", r)

    # Learning: files after a pick; none written with learning off.
    history = os.path.join(user, "user.history")
    check(os.path.exists(history) and os.path.exists(os.path.join(user, "user.dict")), "learning saved")
    for name in ("user.history", "user.dict", "count"):
        os.remove(os.path.join(user, name))
    h.ask("reload-learning")
    h.ask("config", "learning=0")
    h.state("key", "nihao")
    h.ask("first")
    check(not os.path.exists(history), "nothing saved with learning off")
    h.ask("config", "learning=1")

    # The settings delete the files; reload-learning forgets what they held.
    count = os.path.join(user, "count")
    for text in ("nihao", "women"):
        h.state("key", text)
        h.ask("first")
    check(open(count).read().strip() == "2", "a count of the sentences learned", open(count).read())
    for name in ("user.history", "user.dict", "count"):
        os.remove(os.path.join(user, name))
    check(h.ask("reload-learning") == [["ok"]], "reload-learning")
    h.state("key", "zhongguo")
    h.ask("first")
    check(open(count).read().strip() == "1", "only what was learned since", open(count).read())

    check(h.ask("frobnicate") == [["error", "unknown request frobnicate"]], "unknown request answered")
    h.close()

    # Damaged learning files (a write cut short): the helper still starts
    # and converts; the next pick replaces them.
    for name, junk in (("user.history", b"\x00\x01junk"), ("user.dict", b"junk")):
        with open(os.path.join(user, name), "wb") as f:
            f.write(junk)
    h = Helper(user)
    s = h.state("key", "nihao")
    check("你好" in s["candidates"][:3], "converts with damaged learning files", s["candidates"])
    h.ask("first")
    check(os.path.getsize(history) > 10, "damaged history replaced", os.path.getsize(history))
    h.close()

    # Every run the same candidates (separate processes, so different
    # memory layouts).
    # Single syllables have many candidates of equal score: without a fixed
    # order, a few of these differ between runs.
    inputs = ("a ai an ang ao ba bai ban bang bao bei ben beng bi bian biao bie bin bing bo bu ca cai can "
              "cang cao ce cen ceng cha chai chan chang chao che chen cheng chi chong chou chu chuan chuang "
              "chui chun chuo ci cong cou cu cuan cui cun cuo da dai dan dang dao de deng di dian diao die "
              "ding diu dong dou du duan dui dun duo e en er fa fan fang fei fen feng fo fou fu ga gai gan "
              "gang gao ge gei gen geng gong gou gu gua guai guan guang gui gun guo ha hai han hang hao he "
              "hei hen heng hong hou hu hua huai huan huang hui hun huo ji jia jian jiang jiao jie jin jing "
              "jiong jiu ju juan jue jun zhongguo jintiantianqihenhao").split()
    runs = []
    for _ in range(4):
        with tempfile.TemporaryDirectory() as fresh:
            h = Helper(fresh)
            h.ask("config", "page=20", "learning=0")
            run = []
            for text in inputs:
                run.append(h.state("key", text)["candidates"])
                h.state("reset")
            h.close()
            runs.append(run)
    check(all(r == runs[0] for r in runs), "the same candidates in every run")

    # Only what the fonts can draw: here 你 and 好 alone.
    glyphs = os.path.join(user, "glyphs")
    with open(glyphs, "w") as f:
        f.write("4f60 4f60\n597d 597d\n")
    h = Helper(user, glyphs=glyphs)
    s = h.state("key", "nihao")
    check(s["candidates"] and all(set(c) <= {"你", "好"} for c in s["candidates"]),
          "only drawable candidates", s["candidates"][:5])
    check(s["count"] == len(s["candidates"]) or s["count"] > 0, "a count of the drawable ones", s["count"])
    h.close()

    # Idle: stays while pinyin is pending, then says bye and exits.
    h = Helper(user, idle=1)
    h.state("key", "nihao")
    check(not select.select([h.p.stdout], [], [], 2.5)[0], "no bye with pinyin pending")
    check(h.state("first")["preedit"] == "", "still answers after the wait")
    check(h.line() == ["0", "0", "bye", "idle"], "bye when idle")
    check(h.p.wait(5) == 0, "exit 0 when idle")

    # No data: exit 2, the keyboard won't retry at once.
    with tempfile.TemporaryDirectory() as empty:
        code = subprocess.run([HELPER, empty, user], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                              stderr=subprocess.DEVNULL).returncode
        check(code == 2, "exit 2 without data", code)

if failures:
    sys.exit(1)
print("cjk helper: all checks passed")
