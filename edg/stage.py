#!/usr/bin/env python3
# stage: the unit lists plan9/mkfile builds from (cxx=edg)
# usage: edg/stage.py

# Each translated unit under work/edg/out/$objtype, by kind:
# units.game (the program), units.rt (EDG's runtime), units.lib
# (libc++), units.clib (zlib, liblzma).  Run after prelink.py.
import os
HERE = os.path.dirname(os.path.abspath(__file__))	# edg/
REPO = os.path.dirname(HERE)
WORK = os.environ.get("work") or REPO + "/work"
OBJ = os.environ.get("objtype", "amd64")
OUT = WORK + "/edg/out/" + OBJ	# the translation, per unit
lists = {"game": [], "rt": [], "lib": [], "clib": []}
for d, _, names in os.walk(OUT):
	for n in names:
		if not n.endswith(".c") or n.startswith("units."):
			continue
		rel = os.path.relpath(os.path.join(d, n), OUT)[:-2]
		k = rel.split("/")[0]
		lists["clib" if k == "c" else k if k == "rt" else "lib" if k == "libcxx" else "game"].append(rel)
for k, v in lists.items():
	s = "\n".join(sorted(v)) + "\n"
	p = OUT + "/units." + k
	if not os.path.exists(p) or open(p).read() != s:	# mk goes by the times
		open(p, "w").write(s)
	print(k, len(v))
