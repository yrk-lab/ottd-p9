#!/usr/bin/env python3
# units: the program's bitcode units from the bitcode build, named for their sources
# usage: tr/units.py compile_commands.json outdir

# outdir/<source path under src/>.bc links to each unit's object (the
# bitcode build's .o), and outdir/units.txt lists them in the build's
# order.  Only the openttd executable's units: not the unit tests
# (openttd_test, which has its own main), not the precompiled header.
import json
import os
import sys

if len(sys.argv) != 3:
	sys.exit("usage: units compile_commands.json outdir")
outdir = sys.argv[2]
units = []
for e in json.load(open(sys.argv[1])):
	f = e["file"]
	if f.endswith(".hxx.cxx") or "/openttd_test.dir/" in e["output"]:
		continue
	rel = f.split("/src/", 1)[-1] if "/src/" in f else os.path.basename(f)
	out = os.path.join(outdir, rel + ".bc")
	obj = os.path.join(e["directory"], e["output"])
	os.makedirs(os.path.dirname(out), exist_ok=True)
	if not os.path.islink(out) or os.readlink(out) != obj:
		if os.path.lexists(out):
			os.remove(out)
		os.symlink(obj, out)
	units.append(out)
open(os.path.join(outdir, "units.txt"), "w").write("".join(u + "\n" for u in units))
print("units: %d" % len(units))
