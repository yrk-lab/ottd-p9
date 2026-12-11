#!/usr/bin/env python3
# Compile every translated C file with goken's 6c on Linux, a quick
# check before the slow build on Plan 9.  Objects are thrown away.
# usage: edg/gkcheck.py [-j N] [substring ...]
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))	# edg/
REPO = os.path.dirname(HERE)
WORK = os.environ.get("work") or REPO + "/work"
OBJ = os.environ.get("objtype", "amd64")
OUT = WORK + "/edg/out/" + OBJ	# the translation, per unit
CC = os.environ.get("GK6C", WORK + "/goken9cc/ROOT/arch/boot-gcc/bin/6c")
args = sys.argv[1:]
j = 2
if args[:1] == ["-j"]:
	j = int(args[1]); args = args[2:]
fs = []
for d, _, names in os.walk(OUT):
	for n in names:
		if n.endswith(".c"):
			p = os.path.join(d, n)
			if not args or any(a in p for a in args):
				fs.append(p)
fs.sort(key=os.path.getsize, reverse=True)
def one(p):
	o = "/tmp/gk." + str(abs(hash(p))) + ".6"
	r = subprocess.run([CC, "-FVw", "-o", o, p], capture_output=True, text=True)
	if os.path.exists(o):
		os.remove(o)
	err = [l for l in (r.stdout + r.stderr).split("\n") if l and not l.startswith("warning")]
	return p, r.returncode, err
bad = 0
with ThreadPoolExecutor(j) as ex:
	for p, rc, err in ex.map(one, fs):
		if rc:
			bad += 1
			print("FAIL", p[len(OUT)+1:], "|", " / ".join(err[:3])[:400], flush=True)
print("%d files, %d failed" % (len(fs), bad))
