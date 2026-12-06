#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
"""The voice helper's protocol and recording logic, with its stand-in
(voice/helper/standin.cpp: tones of 1.2 s with pauses of 0.8 s, heard as
alpha, bravo, charlie...): requests answered at once, a recording's events
as replies to its start, phrases fixed at pauses, final and idle on stop,
nothing more after cancel, a start right after a cancel while the last
phrases decode, continue, a second start while one records, the model
messages, idle exit (not while recording or decoding).
  test-helper.py HELPER"""

import os
import select
import subprocess
import sys
import time

HELPER = sys.argv[1]
failures = 0


def check(ok, what, got=""):
    global failures
    if not ok:
        failures += 1
        print(f"FAIL {what}" + (f": {got}" if got != "" else ""))


class Helper:
    def __init__(self, idle=60):
        self.p = subprocess.Popen([HELPER, "/nonexistent-model", str(idle)], stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, bufsize=1)
        self.seq = 0
        self.lines = []
        self.buffer = b""

    def line(self, timeout=5.0):
        # Its own buffer: select() doesn't see what a file object has read ahead.
        end = time.monotonic() + timeout
        while b"\n" not in self.buffer:
            ready, _, _ = select.select([self.p.stdout], [], [], max(0.0, end - time.monotonic()))
            if not ready:
                return None
            chunk = os.read(self.p.stdout.fileno(), 4096)
            if not chunk:
                return None
            self.buffer += chunk
        text, self.buffer = self.buffer.split(b"\n", 1)
        return text.decode().split("\t")

    def send(self, *fields):
        self.seq += 1
        self.p.stdin.write("\t".join(["1", str(self.seq)] + list(fields)) + "\n")
        return str(self.seq)

    def until(self, test, timeout=10.0):
        """Lines until one passes `test` (kept in self.lines, levels left out)."""
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            r = self.line(end - time.monotonic())
            if r is None:
                return None
            if r[2:3] != ["level"]:
                self.lines.append(r)
            if test(r):
                return r
        return None

    def close(self):
        self.p.stdin.close()
        self.p.wait(5)


def events(lines, seq):
    return [r[2:] for r in lines if r[:2] == ["1", seq]]


h = Helper()
check(h.until(lambda r: r == ["0", "0", "ready"]) is not None, "ready")
check(["0", "0", "model", "loading"] in h.lines, "model loading", h.lines)
check(h.until(lambda r: r == ["0", "0", "model", "ready"]) is not None, "model ready")

# A recording of three tones: answered at once, then its events.
rec = h.send("start")
check(h.until(lambda r: r == ["1", rec, "."], 1.0) is not None, "start answered at once")
check(h.until(lambda r: r[:2] == ["1", rec] and r[2:4] == ["fixed", "1"], 10.0) is not None, "phrases fixed at pauses",
      h.lines)
stop = h.send("stop")
check(h.until(lambda r: r == ["1", rec, "idle"]) is not None, "idle after stop")
got = events(h.lines, rec)
check(["listening"] in got, "listening", got)
check(["open", "0", "alpha"] in got and ["fixed", "0", "alpha"] in got and ["fixed", "1", "bravo"] in got,
      "the tones as words", got)
finals = [e for e in got if e[0] == "final"]
check(len(finals) == 1 and finals[0][1].startswith("alpha bravo"), "final: all of it", finals)
check(got.index(finals[0]) < got.index(["idle"]), "final before idle", got)
check(["1", stop, "."] in h.lines, "stop answered")

# Cancelled: idle, no final, nothing after it.
h.lines = []
rec = h.send("start")
h.until(lambda r: r[:2] == ["1", rec] and r[2:3] == ["open"], 5.0)
h.send("cancel")
check(h.until(lambda r: r == ["1", rec, "idle"]) is not None, "idle after cancel")
check(not [e for e in events(h.lines, rec) if e[0] == "final"], "no final after cancel", events(h.lines, rec))
check(h.until(lambda r: r[:2] == ["1", rec], 1.5) is None, "nothing after idle", h.lines[-1:])

# Stopped, then cancelled while its phrases decode, then started again: the
# new one starts at once; the old one's final text is dropped.
h.lines = []
old = h.send("start")
h.until(lambda r: r[:2] == ["1", old] and r[2:3] == ["open"], 5.0)
h.send("stop")
h.send("cancel")
new = h.send("start")
check(h.until(lambda r: r[:2] == ["1", new] and r[2:3] in (["listening"], ["error"]), 2.0) == ["1", new, "listening"],
      "a start right after a cancel", h.lines[-3:])
h.send("cancel")
h.until(lambda r: r == ["1", new, "idle"], 3.0)
check(not [e for e in events(h.lines, old) if e[0] == "final"], "the cancelled one's final dropped", events(h.lines, old))

# continue records (its first phrase decoded after the previous speech).
h.lines = []
rec = h.send("continue")
check(h.until(lambda r: r[:2] == ["1", rec] and r[2:3] == ["open"], 5.0) is not None, "continue records")
# A second start while one runs: refused (after waiting a second).
other = h.send("start")
check(h.until(lambda r: r == ["1", other, "error", "busy"], 3.0) is not None, "a second start refused")
h.send("stop")
check(h.until(lambda r: r == ["1", rec, "idle"]) is not None, "continue: idle after stop")

unknown = h.send("frobnicate")
check(h.until(lambda r: r == ["1", unknown, "error", "unknown request frobnicate"], 2.0) is not None,
      "unknown request answered")
h.send("quit")
check(h.until(lambda r: r == ["0", "0", "bye", "quit"]) is not None, "bye on quit")
h.close()

# Idle exit, but not while recording.
h = Helper(idle=1)
h.until(lambda r: r == ["0", "0", "model", "ready"])
rec = h.send("start")
check(h.until(lambda r: r[:3] == ["0", "0", "bye"], 2.5) is None, "no idle exit while recording")
h.send("cancel")
check(h.until(lambda r: r[:3] == ["0", "0", "bye"], 4.0) == ["0", "0", "bye", "idle"], "idle exit afterwards")
h.close()

if failures:
    sys.exit(1)
print("voice helper: all checks passed")
