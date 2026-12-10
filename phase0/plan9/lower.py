#!/usr/bin/env python3
"""lower [--libc] [--unit=name,ctors] < cbe.c > plan9.c

Probe-grade stand-in for a cbe 'Plan 9 dialect' mode: llvm-cbe's C on stdin,
C that kencc 6c accepts on stdout.  Everything here is mechanical; the
long-term home for these rules is a dialect switch inside llvm-cbe.
"""
import re, sys
s = sys.stdin.read()
LIBC = "--libc" in sys.argv[1:]
# --strict-align: the architecture faults on a load or store at an
# address not a multiple of its size; llvm-cbe's under-aligned accesses
# go a byte at a time (8.).  --strict-align=64: it loads and stores 16-
# and 32-bit words at any address (ARMv7 with SCTLR.A clear, as the
# Pi's 9legacy and 9front kernels leave it), but 5c moves a vlong with
# MOVM, which faults below a word's alignment: only those go, as two
# words.
ALIGN = "--strict-align" in sys.argv[1:] or "--strict-align=64" in sys.argv[1:]
ALIGN64 = "--strict-align=64" in sys.argv[1:]
# --switch32: the compiler switches on 32 bits at most (5c: "switch
# expression must be integer" for a vlong); a switch on a 64-bit
# variable is made one on 32 bits (9.)
SWITCH32 = "--switch32" in sys.argv[1:]	# translated ISO C program: route libc references through libc_p9.c
# --unit=name,ctors: one of separately translated units (../tu); its
# constructors are exported as __p9_ctors_<name>[_<priority>], listed in
# the file ctors, for ../tu/mkctors.py's table
UNIT = [a[7:].split(",", 1) for a in sys.argv[1:] if a.startswith("--unit=")]
# ISO C names whose Plan 9 counterparts are missing or have a different ABI
# (long = 32 bit on Plan 9 amd64); the pthread calls, the program's own
# threads (thread_p9.c), apart from plan9port's use of glibc's
RENAMED = """printf fprintf vprintf vfprintf snprintf vsnprintf putc fputc putchar fputs puts fwrite fflush fopen fclose
getc fgetc getchar fgets perror strtol strtoul atol labs strlen exit stdin stdout stderr main
stat lstat fstat opendir readdir closedir mkdir remove rename getcwd realpath
open read write lseek dup close time strerror isatty
fread fseek fseeko ftell ftello feof ferror clearerr fileno flockfile funlockfile fflush_unlocked ungetc
getwc ungetwc fputwc vasprintf tan
socket bind listen accept connect send sendto recv recvfrom setsockopt getsockopt getsockname getpeername
getaddrinfo freeaddrinfo getnameinfo gai_strerror getifaddrs freeifaddrs select ioctl
pthread_create pthread_join pthread_detach pthread_self pthread_setname_np pthread_key_create
pthread_setspecific pthread_getspecific pthread_mutex_init pthread_mutex_destroy pthread_mutex_lock
pthread_mutex_trylock pthread_mutex_unlock pthread_mutexattr_init pthread_mutexattr_destroy
pthread_mutexattr_settype pthread_cond_destroy pthread_cond_signal pthread_cond_broadcast
pthread_cond_wait pthread_cond_timedwait pthread_cond_clockwait""".split()
# Names Plan 9 libraries define that a program may define too: renamed
# p_<name> (libdraw's globals)
PROGRAM = "display font screen _screen".split()
# --names=file: the architecture's glibc names for calls the runtime
# knows by others (386, with 64-bit off_t and time_t: lseek64 for lseek,
# __stat64_time64 for stat), one "glibc's ours" a line, # comments.
# A file that is not there maps nothing (amd64 has none).
NAMES = {}
for a in sys.argv[1:]:
	if a.startswith("--names="):
		try:
			for l in open(a[8:]):
				w = l.split("#")[0].split()
				if len(w) == 2:
					NAMES[w[0]] = w[1]
				elif w:
					sys.exit("lower: %s: not a name pair: %s" % (a[8:], l.strip()))
		except FileNotFoundError:
			pass

# 0. The architecture's glibc names become the runtime's, before
#    anything else sees them (never inside string literals)
if NAMES:
	ident = re.compile(r"\b(" + "|".join(map(re.escape, NAMES)) + r")\b")
	parts = re.split(r'("(?:\\.|[^"\\])*")', s)
	s = "".join(p if i % 2 else ident.sub(lambda m: NAMES[m.group(1)], p) for i, p in enumerate(parts))

# 1. Preamble: 6c has no #if.  Drop every #if..#endif block and all
#    #includes; keep the helper function definitions.
m = re.search(r"/\* Provide Declarations \*/(.*?)/\* Global Declarations \*/", s, flags=re.S)
depth, kept = 0, []
for line in m.group(1).split("\n"):
	t = line.strip()
	if re.match(r"#\s*if", t):
		depth += 1
		continue
	if re.match(r"#\s*endif", t):
		depth -= 1
		continue
	if depth == 0 and not re.match(r"#\s*include", t):
		kept.append(line)
s = (s[:m.start()] + "/* Provide Declarations */\n" + "\n".join(kept) +
	"\n/* Global Declarations */" + s[m.end():])

# 2. GNU attribute macros, with balanced parentheses
def strip_call(s, name):
	out, i = [], 0
	pat = re.compile(r"\b" + name + r"\s*\(")
	while True:
		m = pat.search(s, i)
		if not m:
			out.append(s[i:])
			break
		out.append(s[i:m.start()])
		j, d = m.end(), 1
		while d:
			d += {'(': 1, ')': -1}.get(s[j], 0)
			j += 1
		i = j
	return "".join(out)
for n in ("__ATTRIBUTELIST__", "__attribute__", "__POSTFIXALIGN__", "__PREFIXALIGN__", "__FUNCTIONALIGN__"):
	s = strip_call(s, n)
#    Visibility (a unit's hidden symbols, which a whole-program link
#    internalized): Plan 9 has none
s = re.sub(r"\b__HIDDEN__\b", "", s)
s = re.sub(r"__ATTRIBUTE_WEAK__|\b__forceinline\b|\b__noreturn\b", "", s)
s = re.sub(r"\bstatic\s+inline\b", "static", s)

# 3. 6c rejects 'typedef R f(args);': pointer-to-function typedefs instead
s = re.sub(r"typedef\s+([^;(]*?)\s+(l_fptr_\d+)\s*\(([^;]*)\);", r"typedef \1 (*\2)(\3);", s)
s = re.sub(r"\b(l_fptr_\d+)\s*\*", r"\1 ", s)

# 4. 64-bit literals: there is no ## in 6c's preprocessor, so emit
#    suffixed literals directly
s = re.sub(r"\bUINT64_C\(\s*(\d+)\s*\)", r"\1ull", s)
s = re.sub(r"\bINT64_C\(\s*(-?\d+)\s*\)", lambda m: m.group(1) + "ll", s)

# 5. Static constructors: kencc has no __attribute__((constructor)).
#    Collect them in the order cbe declares them (module order) and call
#    them from __p9_ctors, which libc_p9.c's main runs before the
#    program's.  Static destructors are not run (as with rt_p9's
#    __cxa_atexit).
ctors = re.findall(r"\b(\w+)\(void\)[^;\n]*__ATTRIBUTE_CTOR__\s*;", s)
#    Constructors with an init_priority (clang names them _GLOBAL__I_<priority>,
#    libc++'s iostreams use 100) run first, lowest priority first.
prio = sorted((c for c in ctors if re.match(r"_GLOBAL__I_\d+$", c)), key=lambda c: int(c[11:]))
ctors = prio + [c for c in ctors if c not in prio]
s = re.sub(r"__ATTRIBUTE_(CTOR|DTOR)__", "", s)
if not UNIT:
	s += "\nvoid __p9_ctors(void) {\n" + "".join("  %s();\n" % c for c in dict.fromkeys(ctors)) + "}\n"
else:
	#    By priority: 65535 for the ordinary ones.
	byprio = {}
	for c in dict.fromkeys(ctors):
		m = re.match(r"_GLOBAL__I_(\d+)$", c)
		byprio.setdefault(int(m.group(1)) if m else 65535, []).append(c)
	listed = []
	for p in sorted(byprio):
		f = "__p9_ctors_%s%s" % (UNIT[0][0], "" if p == 65535 else "_%d" % p)
		s += "\nvoid %s(void) {\n" % f + "".join("  %s();\n" % c for c in byprio[p]) + "}\n"
		listed.append("%d %s\n" % (p, f))
	open(UNIT[0][1], "w").write("".join(listed))

# 6. --libc: route the RENAMED names to libc_p9.c's c_ versions
if LIBC:
	# rename identifiers only, never inside string literals ("save/autosave/exit.sav")
	ident = re.compile(r"\b(" + "|".join(RENAMED) + r")\b")
	parts = re.split(r'("(?:\\.|[^"\\])*")', s)
	s = "".join(p if i % 2 else ident.sub(r"c_\1", p) for i, p in enumerate(parts))
	# the program's globals that libdraw has too (C++ does not mangle a
	# namespace-scope variable's name: OpenTTD's _screen)
	ident = re.compile(r"\b(" + "|".join(PROGRAM) + r")\b")
	parts = re.split(r'("(?:\\.|[^"\\])*")', s)
	s = "".join(p if i % 2 else ident.sub(r"p_\1", p) for i, p in enumerate(parts))
	# glibc's setjmp is _setjmp: it must be Plan 9's setjmp itself, not a wrapper
	s = re.sub(r"\b_setjmp\b", "setjmp", s)
# 7. --unit: each thread has its own exception state (../eh/eh_rt.h,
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
		if int(al) >= NATURAL[t] or ALIGN64 and t != "uint64_t":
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
		if ALIGN64:	# n is 64: two words, little-endian
			accessors += ("static uint64_t p9uld64(void *p) { uint32_t *w = p; return w[0] | (uint64_t)w[1]<<32; }\n"
				"static void p9ust64(void *p, uint64_t v) { uint32_t *w = p; w[0] = v; w[1] = v>>32; }\n")
			continue
		ld = " | ".join("(%s)b[%d]<<%d" % (t, k, 8*k) for k in range(n // 8))
		st = " ".join("b[%d] = v>>%d;" % (k, 8*k) for k in range(n // 8))
		accessors += ("static %s p9uld%d(void *p) { uint8_t *b = p; return %s; }\n"
			"static void p9ust%d(void *p, %s v) { uint8_t *b = p; %s }\n" % (t, n, ld, n, t, st))
sys.stdout.write(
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
