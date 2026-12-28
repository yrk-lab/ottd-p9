#!/usr/bin/env python3
"""ir: compile what a build's compile_commands.json lists to LLVM IR

usage: tr/ir.py [-x regexp] list prefix=dir ... [name=file@unit] -- compile_commands.json flags...

Takes the sources under each dir.  A unit is named for the prefix and
its path below dir, / as _, and goes to ir/name.ll in list's directory;
the names go to list.  With name=file@unit, another file is compiled
as unit is, name its name.  A unit is compiled again when its source or its
command changed.  -x leaves out the names it matches.  The commands are the build's, but for the output;
flags come last.
"""
import json, os, re, shlex, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

skip = None
if sys.argv[1] == '-x':
	skip = re.compile(sys.argv[2])
	del sys.argv[1:3]
i = sys.argv.index('--')
lst, *prefixes = sys.argv[1:i]
db, *flags = sys.argv[i+1:]
ir = os.path.join(os.path.dirname(os.path.abspath(lst)), 'ir')
os.makedirs(ir, exist_ok=True)
dirs, like = [], {}
for p in prefixes:
	pre, d = p.split('=', 1)
	if '@' in d:
		f, u = d.rsplit('@', 1)
		like[u] = (pre, os.path.realpath(f))
		continue
	dirs.append((pre, os.path.realpath(d) + '/'))

def compile(job):
	name, src, args, cwd = job
	out = os.path.join(ir, name + '.ll')
	line = shlex.join(args)
	try:
		with open(out + '.cmd') as f:
			old = f.read()
		if old == line and os.path.getmtime(out) > os.path.getmtime(src):
			return 0
	except FileNotFoundError:
		pass
	r = subprocess.run(args + ['-o', out], cwd=cwd).returncode
	if r == 0:
		with open(out + '.cmd', 'w') as f:
			f.write(line)
	return r

jobs = {}
for c in json.load(open(db)):
	src = os.path.realpath(os.path.join(c['directory'], c['file']))
	for pre, d in dirs:
		if src.startswith(d):
			break
	else:
		continue
	args = shlex.split(c['command'])
	o = args.index('-o')
	del args[o:o+2]
	args = [a for a in args if a not in ('-c', '-g') and not a.startswith(('-O', '-W'))]
	name = pre + os.path.splitext(src[len(d):])[0].replace('/', '_')
	if skip and skip.search(name):
		continue
	args += flags + ['-O1', '-g0', '-w', '-S', '-emit-llvm']
	jobs[name] = (name, src, args, c['directory'])
	if name in like:
		n, f = like[name]
		a = [f if x == c['file'] else x for x in args]
		jobs[n] = (n, f, a + ['-I' + os.path.dirname(src)], c['directory'])
with ThreadPoolExecutor(os.cpu_count()) as pool:
	bad = [n for n, r in zip(jobs, pool.map(compile, jobs.values())) if r]
if bad:
	sys.exit('ir: failed: ' + ' '.join(bad))
with open(lst, 'w') as f:
	f.write(''.join(n + '\n' for n in jobs))
print(f'{lst}: {len(jobs)} units')
