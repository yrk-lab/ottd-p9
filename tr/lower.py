#!/usr/bin/env python3
"""lower [--unit] [--strict-align] [--switch32] < cbe.c > plan9.c

What is left of the Plan 9 rewrites of llvm-cbe's C after its -cbe-plan9
dialect (preamble, attributes, function pointer typedefs, 64-bit
literals, static constructors): the per-thread exception state, the
32-bit ARM steps, and the prelude, which includes rename.h first (the
C library names: rt/shim/rename.h, rt/shim/unix/rename.h on Linux).
"""
import re, sys
s = sys.stdin.read()
# --strict-align: the architecture faults on a load or store at an
# address not a multiple of its size (32-bit ARM: 5e, the Pi's kernel);
# llvm-cbe's under-aligned accesses go a byte at a time (8.)
ALIGN = "--strict-align" in sys.argv[1:]
# --switch32: the compiler switches on 32 bits at most (5c: "switch
# expression must be integer" for a vlong); a switch on a 64-bit
# variable is made one on 32 bits (9.)
SWITCH32 = "--switch32" in sys.argv[1:]
# --unit: one of separately translated units (build.sh)
UNIT = "--unit" in sys.argv[1:]
# 7. --unit: each thread has its own exception state (../rt/eh/eh.h,
#    EH_TLS): __THREW__ is the first field of the thread's, which
#    eh_self gives
threw = ""
if UNIT:
	s = re.sub(r"^extern \w+ __THREW__;\n", "", s, flags=re.M)
	threw = "extern uint64_t *eh_self(void);\n#define __THREW__ (*eh_self())\n"
# 8. --strict-align: llvm-cbe's __UNALIGNED_LOAD__(type, align, p), a
#    load or, followed by "= v", a store, aligned less than 5c's access
#    of the type needs (2 for 16 bits, 4 for 32 and 64: two words),
#    become calls of byte-wise accessors, little-endian, defined below
NATURAL = {"uint8_t": 1, "uint16_t": 2, "uint32_t": 4, "uint64_t": 4}
def args(s, i):
	"""s[i] is '(': the top-level comma-separated arguments and the index after ')'"""
	depth, a, start = 0, [], i + 1
	for j in range(i, len(s)):
		c = s[j]
		if c in "([{":
			depth += 1
		elif c in ")]}":
			depth -= 1
			if depth == 0:
				a.append(s[start:j])
				return a, j + 1
		elif c == "," and depth == 1:
			a.append(s[start:j])
			start = j + 1
	sys.exit("lower: unbalanced __UNALIGNED_LOAD__")
def unaligned(s):
	out, i, used = [], 0, set()
	pat = re.compile(r"\b__UNALIGNED_LOAD__\s*\(")
	while True:
		m = pat.search(s, i)
		if not m:
			break
		a, e = args(s, m.end() - 1)
		if len(a) != 3 or a[0].strip() == "type":	# the macro's definition
			out.append(s[i:e])
			i = e
			continue
		t, al = a[0].strip(), a[1].strip()
		ptr, u = unaligned(a[2])
		used |= u
		if t not in NATURAL:
			sys.exit("lower: unaligned %s: no accessor" % t)
		n = int(t[4:-2])
		st = re.match(r"\s*=(?!=)", s[e:])
		if int(al) >= NATURAL[t]:
			out.append(s[i:m.start()] + "(*(%s*)(%s))" % (t, ptr))
			i = e
			continue
		used.add(n)
		if not st:
			out.append(s[i:m.start()] + "p9uld%d(%s)" % (n, ptr))
			i = e
			continue
		# a store: the value runs to the statement's ';'
		depth, j = 0, e + st.end()
		while depth > 0 or s[j] != ";":
			if s[j] in "([{":
				depth += 1
			elif s[j] in ")]}":
				depth -= 1
			j += 1
		v, u = unaligned(s[e + st.end():j])
		used |= u
		out.append(s[i:m.start()] + "p9ust%d(%s, %s)" % (n, ptr, v))
		i = j
	out.append(s[i:])
	return "".join(out), used
# 9. --switch32: llvm-cbe's switch on a 64-bit value (its cases
#    are 59ull; or a variable _N whose last declaration before it,
#    a local or a parameter, is 64-bit), its cases all 32-bit ints as
#    64-bit signed ones (printed unsigned: 18446744073709551615ull is
#    -1), becomes a switch on the value as an int where that is the
#    value, and otherwise on an int no case has (to the default, as
#    before).  Other cases are an error.  The value is evaluated more
#    than once: llvm-cbe's are variables and casts of them.
def switch32(s):
	out, i = [], 0
	for m in re.finditer(r"\bswitch \(", s):
		if m.start() < i:
			continue
		a, k = args(s, m.end() - 1)
		v = a[0].strip()
		if s[k:k+2] != " {":
			continue
		decl = None
		if re.fullmatch(r"_\w+", v):
			f = max(s.rfind("\n}\n", 0, m.start()), 0)	# the function's start
			for d in re.finditer(r"(?:^\s+|[(,] *)(u?int\w+_t) %s\b[;,)]" % re.escape(v), s[f:m.start()], re.M):
				decl = d.group(1)
		# the switch's body: to its closing brace
		depth, j = 0, k + 1
		while True:
			if s[j] == "{":
				depth += 1
			elif s[j] == "}":
				depth -= 1
				if depth == 0:
					break
			j += 1
		body = s[k+2:j]
		if decl not in ("uint64_t", "int64_t") and not re.search(r"\bcase \d+ull:", body):
			continue
		cases = set()
		def case(c):
			n = int(c.group(1))
			if n >= 1 << 63:
				n -= 1 << 64
			if not -0x80000000 <= n <= 0x7fffffff:
				sys.exit("lower: switch on 64-bit %s: case %d" % (v, n))
			cases.add(n)
			return "case %d:" % n
		body = re.sub(r"\bcase (\d+)u?ll:", case, body)
		none = -0x7fffffff	# a literal 5c reads as an int
		while none in cases:
			none += 1
		out.append(s[i:m.start()] + "switch ((int64_t)(%s) == (int)(%s) ? (int)(%s) : %d) {" % (v, v, v, none) + body)
		i = j
	out.append(s[i:])
	return "".join(out)
if SWITCH32:
	s = switch32(s)
accessors = ""
if ALIGN:
	s, used = unaligned(s)
	for n in sorted(used):
		t = "uint%d_t" % n
		ld = " | ".join("(%s)b[%d]<<%d" % (t, k, 8*k) for k in range(n // 8))
		st = " ".join("b[%d] = v>>%d;" % (k, 8*k) for k in range(n // 8))
		accessors += ("static %s p9uld%d(void *p) { uint8_t *b = p; return %s; }\n"
			"static void p9ust%d(void *p, %s v) { uint8_t *b = p; %s }\n" % (t, n, ld, n, t, st))
sys.stdout.write(
	"#include <rename.h>\n"
	"#include <stdint.h>\n"
	"#include <limits.h>\n"
	"#include <math.h>\n"
	"#include <stdarg.h>\n"
	"#include <setjmp.h>\n"
	"typedef unsigned char bool;\n"
	"#define __UNALIGNED_LOAD__(type, align, op) (*(type*)(op))\n"
	"void abort(void);\n"
	"#define __builtin_unreachable() for(;;) abort()\n"
	"#define __builtin_trap() abort()\n" + threw + accessors + s)
