#!/usr/bin/env python3
"""layoutir clang [flag...] -o out layout9.c

layout9.c's output for a target this host cannot link for (arm: no
ARM linker here), without running it: compiled to LLVM IR at -O1,
where its printf calls have only constant arguments, a format and a
name, both strings, and a number; out gets the lines they would
print, as text (common.sh's layoutrun for it is cat).  Any other
call or argument is an error.
"""
import re, subprocess, sys

a = sys.argv[1:]
i = a.index("-o")
out = a[i + 1]
cmd = a[:i] + a[i + 2:] + ["-O1", "-S", "-emit-llvm", "-o", "-"]
ir = subprocess.run(cmd, check=True, capture_output=True, text=True).stdout

def cstring(s):
	return re.sub(r"\\([0-9A-Fa-f]{2})", lambda m: chr(int(m.group(1), 16)), s)

strs = {}
for m in re.finditer(r'^(@[\w.]+) = .*?constant \[\d+ x i8\] c"(.*)\\00"', ir, re.M):
	strs[m.group(1)] = cstring(m.group(2))
lines = []
for m in re.finditer(r"call .*?@(\w+)\((.*)\)\s*$", ir, re.M):
	if m.group(1) != "printf":
		sys.exit("layoutir: a call of %s" % m.group(1))
	args = []
	for x in m.group(2).split(", "):
		v = x.split()[-1]
		if v in strs:
			args.append(strs[v])
		elif re.fullmatch(r"-?\d+", v):
			args.append(int(v))
		else:
			sys.exit("layoutir: printf argument %s" % x)
	lines.append(args[0] % tuple(args[1:]))
if not lines:
	sys.exit("layoutir: no printf calls")
open(out, "w").write("".join(lines))
