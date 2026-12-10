#!/usr/bin/env python3
# pmf in.ll out.ll
#	Make member-function-pointer calls independent of function alignment.
#	The Itanium C++ ABI marks a virtual member pointer by bit 0 of its
#	pointer word (1 + the vtable offset); a non-virtual one holds the
#	function's address, assumed even.  Plan 9's linker does not align
#	functions, so a member function can have an odd address and would be
#	called as if virtual.  Virtual offsets are small and code lies above
#	the text base, so the test becomes "bit 0 set and below the text
#	base", which is the module's pointer width's (its datalayout):
#	64 bits, 0x200000 (Plan 9 amd64; Linux non-PIE: 0x400000); 32 bits,
#	0x1000 (Plan 9 386 starts text at 0x1020, Linux at 0x8048000): a
#	vtable of up to 1024 entries.
#
#	Clang emits, per member-pointer call (X is the pointer word, iN the
#	pointer's width):
#		%A = and iN %X, 1		-> is it virtual?
#		%B = add iN %X, -1		the vtable offset
#		%C = getelementptr i8, ptr %vt, iN %B
#		%D = inttoptr iN %X to ptr	the function itself
#	Only an "and iN %X, 1" whose function also has the other three for
#	the same %X is rewritten.
import re
import sys

TEXTBASE = {64: 0x200000, 32: 0x1000}

if len(sys.argv) != 3:
	sys.exit("usage: pmf in.ll out.ll")
lines = open(sys.argv[1]).readlines()

# the pointer width: the datalayout's p:<size>, 64 if none
bits = 64
for l in lines:
	m = re.match(r'target datalayout = "(.*)"', l)
	if m:
		for f in m.group(1).split("-"):
			if f.startswith("p:"):
				bits = int(f.split(":")[1])
		break
if bits not in TEXTBASE:
	sys.exit("pmf: no text base for %d-bit pointers" % bits)
w = "i%d" % bits
textbase = TEXTBASE[bits]

andre = re.compile(r"^(\s*)(%[-\w.]+) = and " + w + r" (%[-\w.]+), 1$")
n = 0
start = 0
while start < len(lines):
	if not lines[start].startswith("define "):
		start += 1
		continue
	end = start
	while end < len(lines) and lines[end] != "}\n":
		end += 1
	body = "".join(lines[start:end])
	for i in range(start, end):
		m = andre.match(lines[i].rstrip("\n"))
		if not m:
			continue
		ind, a, x = m.groups()
		xs = re.escape(x)
		add = re.search(r"(%[-\w.]+) = add " + w + " " + xs + r", -1\b", body)
		if not add:
			continue
		if not re.search(r"= getelementptr (inbounds )?i8, ptr %[-\w.]+, " + w + " " + re.escape(add.group(1)) + r"\b", body):
			continue
		if not re.search(r"= inttoptr " + w + " " + xs + r" to ptr\b", body):
			continue
		k = "%%pmf%d" % n
		lines[i] = ("%s%s.lo = icmp ult %s %s, %d\n" % (ind, k, w, x, textbase) +
			"%s%s.bit = and %s %s, 1\n" % (ind, k, w, x) +
			"%s%s = select i1 %s.lo, %s %s.bit, %s 0\n" % (ind, a, k, w, k, w))
		n += 1
	start = end + 1
open(sys.argv[2], "w").writelines(lines)
print("pmf: %d member-pointer calls" % n)
