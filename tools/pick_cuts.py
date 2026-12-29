#!/usr/bin/env python3
"""Finds where in the song each moment should start.

A moment wants to open on a word, not halfway through one. So this measures the song's
loudness every 10ms and, for every possible start, scores three things:

  * is there a breath just BEFORE this point   (we want quiet)
  * does a word land just AFTER it             (we want loud)
  * where does the clip END, that many seconds later (quiet again is nicer)

The chorus is wall-to-wall and has no gaps at all, so those moments score badly however
you cut them - there the fade-out does the work and only the start really matters.

Run:  python3 -I tools/pick_cuts.py
Then put the starts you like into the CLIPS table in tools/make_clips.sh.
"""
import os, subprocess, numpy as np

SONG = os.path.expanduser(
    "~/Library/Mobile Documents/com~apple~CloudDocs/Downloads Archive/We're Grand.mp3")
SR, HOP = 11025, 0.010

# Roughly where each moment's lines sit in the song, and how long its video is.
WINDOWS = {
    1: (  0.00,  12.60, 4.0),
    2: ( 25.20,  38.00, 4.0),
    3: ( 60.00,  70.60, 4.0),
    5: (157.30, 167.00, 4.0),
    6: (194.80, 210.40, 8.0),
}

raw = subprocess.run(["ffmpeg", "-v", "error", "-i", SONG, "-ac", "1",
                      "-ar", str(SR), "-f", "s16le", "-"], capture_output=True).stdout
x = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
h = int(SR * HOP)
env = np.sqrt(np.array([(x[i*h:(i+1)*h] ** 2).mean() for i in range(len(x)//h)]) + 1e-12)
peak = env.max()


def seg(a, b):
    a, b = max(0, int(round(a / HOP))), min(len(env), int(round(b / HOP)))
    return env[a:b] if b > a else np.array([1.0])


for m, (t0, t1, L) in WINDOWS.items():
    rows, s = [], t0
    while s + L <= t1:
        before = seg(s - 0.18, s - 0.02).min() / peak
        onset = seg(s + 0.02, s + 0.28).mean() / peak
        at_end = seg(s + L - 0.10, s + L + 0.14).mean() / peak
        rows.append((onset - 1.2 * before - 1.5 * at_end, s, before, onset, at_end))
        s += 0.01
    rows.sort(reverse=True)
    kept = []
    for r in rows:                      # one candidate per stretch of song
        if all(abs(r[1] - k[1]) > 0.6 for k in kept):
            kept.append(r)
        if len(kept) == 5:
            break
    print("\n=== moment %d  (%.0fs clip, looking between %.1fs and %.1fs) ===" % (m, L, t0, t1))
    for sc, s, b, o, e in kept:
        print("  start %7.3f  ends %7.3f   score %+.3f   breath-before %.3f  word-after %.3f  at-end %.3f"
              % (s, s + L, sc, b, o, e))
