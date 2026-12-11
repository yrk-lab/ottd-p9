#!/usr/bin/env python3
# The template instances some unit refers to and no unit defines (a linker
# with COMDAT would take any unit's copy): have one unit that instantiates
# them define them (cpfe --kencc_extern_instances, out/.../<unit>.ext) and
# translate it again.  Run after translate.py, before stage.py.
# usage: edg/prelink.py [-j N] [-n]	(-n: only list them)
import os, re, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))	# edg/
REPO = os.path.dirname(HERE)
WORK = os.environ.get("work") or REPO + "/work"
OBJ = os.environ.get("objtype", "amd64")
OUT = WORK + "/edg/out/" + OBJ	# the translation, per unit
j = sys.argv[2] if sys.argv[1:2] == ["-j"] else str(os.cpu_count())
dry = "-n" in sys.argv

NAME = re.compile(r"\b(_Z\w+)\(")

def funcs(text):
	"""(defined external, declared extern, defined static) _Z functions of
	a generated C file: a name at the start of a declaration (after ; { }
	with no ( or = before it) whose parameter list is followed by { or ;"""
	defs, exts, locs = set(), set(), set()
	for m in NAME.finditer(text):
		b = max(text.rfind(";", 0, m.start()), text.rfind("{", 0, m.start()), text.rfind("}", 0, m.start()))
		pre = text[b+1:m.start()]
		if "(" in pre or "=" in pre or "return" in pre:
			continue
		i, depth = m.end() - 1, 0
		while i < len(text):
			c = text[i]
			if c == "(":
				depth += 1
			elif c == ")":
				depth -= 1
				if depth == 0:
					break
			i += 1
		rest = text[i+1:i+200].lstrip()
		while rest.startswith("/*"):
			rest = rest[rest.find("*/")+2:].lstrip()
		w = pre.split()
		if rest[:1] == "{":
			(locs if "static" in w else defs).add(m.group(1))
		elif rest[:1] == ";" and "extern" in w:
			exts.add(m.group(1))
	exts = {e for e in exts if text.count(e) > 1}	# declared and used
	return defs, exts, locs

def scan():
	units = {}
	for d, _, ns in os.walk(OUT):
		for n in ns:
			if n.endswith(".c"):
				p = os.path.join(d, n)
				units[p[len(OUT)+1:-2]] = funcs(open(p, errors="replace").read())
	return units

def token(name):
	# the first source name in a mangled name: _Z[N][K..]<len><id>
	m = re.match(r"_ZN?[rVKL]*(\d+)", name)
	if not m:
		return None
	n = int(m.group(1))
	return m.group(1) + name[m.end():m.end()+n]

def is_instance(name):
	# _Z[N][rVK]* then <len><id>...: an <id> followed by I (its
	# template arguments)
	m = re.match(r"_ZN?[rVKL]*", name)
	i = m.end()
	while i < len(name) and name[i].isdigit():
		m = re.match(r"\d+", name[i:])
		i += len(m.group(0)) + int(m.group(0))
		if name[i:i+1] == "I":
			return True
	return False

def missing(units):
	defs = set().union(*(u[0] for u in units.values()))
	exts = set().union(*(u[1] for u in units.values()))
	return sorted(e for e in exts - defs if is_instance(e))

def extfile(u):
	return OUT + "/" + u + ".ext"

def readext(u):
	p = extfile(u)
	return set(open(p).read().split()) if os.path.exists(p) else set()

def writeext(u, names):
	p = extfile(u)
	if names:
		open(p, "w").write("".join(n + "\n" for n in sorted(names)))
	elif os.path.exists(p):
		os.remove(p)

def translate(us):
	if us:
		subprocess.run([sys.executable, "-I", HERE + "/translate.py", "-j", j] + [u + ".cpp" for u in sorted(us)], check=False)

units = scan()
miss = missing(units)
print("%d instances referred to and defined nowhere" % len(miss))
if dry:
	for e in miss:
		print(e, token(e))
	sys.exit(0)
# candidates: game units with a local instance of the same template
want = {}
for e in miss:
	t = token(e)
	if t is None:
		continue
	for u, (_, _, locs) in units.items():
		if u.startswith(("rt/", "c/")):
			continue
		if any(t in l and "_INTERNAL_" in l for l in locs):
			want.setdefault(u, set()).add(e)
for u, es in want.items():
	writeext(u, readext(u) | es)
translate(want)
# keep each name in the first unit that now defines it, and only there
units = scan()
owner, redo = {}, set()
for u in sorted(want):
	got = units[u][0] & want[u]
	keep = set()
	for e in got:
		if e not in owner:
			owner[e] = u
			keep.add(e)
	drop = want[u] - keep
	if drop:
		writeext(u, readext(u) - drop)
		if got - keep:
			redo.add(u)
translate(redo)
units = scan()
left = missing(units)
for e in left:
	print("still undefined:", e)
print("%d defined by prelink, %d still undefined" % (len(owner), len(left)))
