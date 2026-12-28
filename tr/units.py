#!/usr/bin/env python3
# units: name the bitcode build's units for the translation
# usage: tr/units.py compile_commands.json irdir

# irdir/<name>.ll links to each unit's IR (the build's .o), name being
# its path under src/ with _ for /; the names are printed, in the
# build's order.  Only the openttd executable's units: not the unit
# tests (openttd_test, which has its own main), not the precompiled
# header.
import json
import os
import re
import sys

if len(sys.argv) != 3:
	sys.exit("usage: units compile_commands.json irdir")
irdir = sys.argv[2]
for e in json.load(open(sys.argv[1])):
	f = e["file"]
	if f.endswith(".hxx.cxx") or "/openttd_test.dir/" in e["output"]:
		continue
	rel = f.split("/src/", 1)[-1] if "/src/" in f else os.path.basename(f)
	name = re.sub(r"[^A-Za-z0-9_]", "_", os.path.splitext(rel)[0])
	ll = os.path.join(irdir, name + ".ll")
	obj = os.path.join(e["directory"], e["output"])
	if not os.path.islink(ll) or os.readlink(ll) != obj:
		if os.path.lexists(ll):
			os.remove(ll)
		os.symlink(obj, ll)
	print(name)
