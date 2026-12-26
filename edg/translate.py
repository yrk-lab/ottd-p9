#!/usr/bin/env python3
# translate: OpenTTD's units to C with EDG's cpfe (cxx=edg)
# usage: edg/translate.py [-j N] [-rt|-lib|-c] [unit-substring ...]

# The units and their flags are the bitcode build's
# (work/build-p9/compile_commands.json, tr/bitcode.sh); -rt is EDG's
# runtime, -lib libc++'s sources, -c zlib and liblzma.  Output:
# work/edg/out/$objtype/<path under src-p9>.c, a log beside each.
# cpfe, edg9 and the libc++ headers are bin/setupedg.sh's.
import json, os, re, shlex, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
HERE = os.path.dirname(os.path.abspath(__file__))	# edg/
REPO = os.path.dirname(HERE)
WORK = os.environ.get("work") or REPO + "/work"
OBJ = os.environ.get("objtype", "amd64")
OUT = WORK + "/edg/out/" + OBJ	# the translation, per unit
W = WORK
SRC = W + "/src-p9/"
E9 = WORK + "/edg9"		# edg9: cpfe's configuration, headers, runtime
EDG = WORK + "/edgcpp"		# EDG with edg9's patches (yrk-lab/edgcpp)
CPFE = os.environ.get("CPFE", EDG + "/build/plan9/bin/cpfe")
NINE = os.environ.get("nine", os.environ["HOME"] + "/9front") + "/root"	# its /sys/include, /$objtype/include
LIBCXX = WORK + "/edg-libcxx"	# libc++'s headers with edg9's patches
LLVM = WORK + "/llvm-src"
FLAGS = ["--edg_base_dir", E9 + "/edg/base", "--target", "plan9_" + OBJ,
	"--c++20", "--kencc_packed_layout", "--no_auto_instantiation", "--instantiate", "local",
	"--clang", "--clang_version", "170000", "--preinclude", "u.h",
	"-D_Noreturn=",
	"--preinclude", HERE + "/include/ottd9.h",
	"--sys_include", HERE + "/include",
	"--sys_include", W + "/zlib",
	"--sys_include", W + "/xz/src/liblzma/api",
	"--sys_include", E9 + "/libcxx/include",
	"--sys_include", LIBCXX + "/include",
	"--sys_include", E9 + "/include",
	"--sys_include", EDG + "/include_c++",
	"--sys_include", NINE + "/" + OBJ + "/include",
	"--sys_include", NINE + "/sys/include"]

FLAGS = [f for f in FLAGS if f not in os.environ.get("CPFEDROP", "").split()]	# and flags to leave out
FLAGS += os.environ.get("CPFEX", "").split()	# extra cpfe flags for a trial

# Units translated without EDG's inliner: their hotkey lists' static
# initializers, inlined, become one expression of more than 500 comma
# operands, more than 6c takes ("comma list overflow", cc/com.c)
NOINLINE = {"src/main_gui.cpp", "src/toolbar_gui.cpp"}

def units():
	cc = json.load(open(W + "/build-p9/compile_commands.json"))
	for e in cc:
		f = e["file"]
		gen = f.startswith(W + "/build-p9/generated/")
		if not (f.startswith(SRC) or gen) or not f.endswith((".cpp", ".cc")):
			continue
		if f.startswith(SRC + "src/tests/"):	# the unit tests: not the game
			continue
		a = shlex.split(e["command"]) if "command" in e else e["arguments"]
		opts = []
		i = 0
		while i < len(a):
			x = a[i]
			if x in ("-I", "-isystem", "-D"):
				opts += ["-I" if x != "-D" else "-D", a[i+1]]; i += 2; continue
			if x.startswith("-D") or x.startswith("-I"):
				if x != "-D_FORTIFY_SOURCE=2":
					opts.append(x)
			i += 1
		if gen:		# rev.cpp: read where it is
			yield f[len(W + "/build-p9/"):], f, opts
			continue
		rel = f[len(SRC):]
		if rel.endswith(".cc"):	# fmt
			rel = rel[:-3] + ".cpp"
		yield rel, f, opts

def one(u):
	rel, f, opts = u
	out = OUT + "/" + rel[:-4] + ".c"
	os.makedirs(os.path.dirname(out), exist_ok=True)
	if rel.startswith("rt/") or rel.startswith("c/"):
		cmd = [CPFE] + opts + ["--gen_c_file_name", out, f]
	else:
		cmd = [CPFE] + FLAGS + opts + ["--gen_c_file_name", out, f]
		if rel in NOINLINE:
			cmd[1:1] = ["--no_inlining"]
		if os.path.exists(out[:-2] + ".ext"):	# instances it defines for the others (prelink.py)
			cmd[1:1] = ["--kencc_extern_instances", out[:-2] + ".ext"]
	r = subprocess.run(cmd, capture_output=True, text=True)
	open(out[:-2] + ".log", "w").write(r.stdout + r.stderr)
	if r.returncode != 0 and os.path.exists(out):
		os.remove(out)
	return rel, r.returncode

# EDG's runtime, as ../mkfile's RT, with the program's layout flags:
# its structures (the exception handling regions) are shared with the
# program's C
RT = """array_del array_del_aligned array_new array_new_aligned
	array_nodel array_nodel_aligned array_nonew array_nonew_aligned
	array_pdel array_pnew bad_alloc del_virt delete delete_aligned
	delnothrow delnothrow_aligned dtor_list edg_exit eh_util error
	exception exit memzero munch_dtors new new_aligned
	newhandler newnothrow newnothrow_aligned placedel placenew
	pure_virt rtti set_new sized_array_del sized_array_del_aligned
	sized_del sized_del_aligned static_init stdexcept throw typeinfo
	vars vec_cctor vec_newdel vla_alloc""".split()
RTFLAGS = ["--edg_base_dir", E9 + "/edg/base", "--target", "plan9_" + OBJ,
	"--c++20", "--kencc_packed_layout",
	"--deprecated_string_conv", "-D_Noreturn=",
	"--sys_include", E9 + "/include",
	"--sys_include", EDG + "/include_c++",
	"--sys_include", NINE + "/" + OBJ + "/include",
	"--sys_include", NINE + "/sys/include",
	"--building_runtime", "--preinclude", "u.h"]

# libc++'s sources, as edg9's libcxx/mkfile's SRC, and those of the locale
LIB = """string hash charconv system_error stdexcept memory algorithm
	optional variant vector functional any bind verbose_abort
	thread mutex mutex_destructor condition_variable
	condition_variable_destructor shared_mutex chrono atomic random
	ryu/d2s ryu/d2fixed ryu/f2s
	filesystem/path filesystem/operations filesystem/directory_iterator
	filesystem/directory_entry filesystem/filesystem_clock filesystem/filesystem_error
	locale ios ios.instantiations iostream strstream regex""".split()
LIBFLAGS = ["-D_LIBCPP_BUILDING_LIBRARY", "-I" + LLVM + "/libcxx/src",
	"-I" + LLVM + "/libcxx/src/include"]

# C: cpfe's C mode over the same headers (stdarg is u.h's macros)
CFLAGS = ["--edg_base_dir", E9 + "/edg/base", "--target", "plan9_" + OBJ,
	"--c11", "--clang", "--clang_version", "170000", "--no_stdarg_builtin", "--kencc_packed_layout",
	"-D_Noreturn=", "--preinclude", "u.h",
	"--preinclude", HERE + "/include/ottd9c.h",
	"--sys_include", E9 + "/include",
	"--sys_include", NINE + "/" + OBJ + "/include",
	"--sys_include", NINE + "/sys/include"]
ZLIB = "adler32 compress crc32 deflate gzclose gzlib gzread gzwrite infback inffast inflate inftrees trees uncompr zutil".split()
# what liblzma's CMake chose on Linux, less what Plan 9 has not
XZDROP = ("-DHAVE_CPUID_H", "-DHAVE_IMMINTRIN_H", "-DHAVE__MM_MOVEMASK_EPI8",
	"-DHAVE___BUILTIN_ASSUME_ALIGNED", "-DHAVE___BUILTIN_BSWAPXX",
	"-DHAVE_FUNC_ATTRIBUTE_CONSTRUCTOR", "-DHAVE_VISIBILITY=1",
	"-DHAVE_CLOCK_GETTIME", "-DHAVE_CLOCK_MONOTONIC", "-DHAVE_PTHREAD_CONDATTR_SETCLOCK")

def clibs():
	for n in ZLIB:
		yield "c/zlib/" + n + ".cpp", W + "/zlib/" + n + ".c", CFLAGS + ["-DHAVE_UNISTD_H", "-DHAVE_STDARG_H", "-I" + W + "/zlib"]
	for e in json.load(open(W + "/build-xz/compile_commands.json")):
		a = shlex.split(e["command"]) if "command" in e else e["arguments"]
		opts = []
		i = 0
		while i < len(a):
			x = a[i]
			if x in ("-I", "-D"):
				x = x + a[i+1]; i += 1
			if x.startswith("-D") and x not in XZDROP or x.startswith("-I"):
				if x.startswith("-I") and not x.startswith("-I/"):
					x = "-I" + os.path.join(e["directory"], x[2:])
				opts.append(x)
			i += 1
		f = e["file"]
		rel = f.split("/xz/src/", 1)[1]
		yield "c/xz/" + rel[:-2] + ".cpp", f, CFLAGS + opts

def others(kind):
	if kind == "c":
		yield from clibs()
		return
	if kind == "rt":
		for n in RT:
			yield "rt/" + n + ".cpp", EDG + "/lib_src/" + n + ".c", RTFLAGS + ["-I" + EDG + "/lib_src"]
	else:
		for n in LIB:
			yield "libcxx/" + n + ".cpp", LLVM + "/libcxx/src/" + n + ".cpp", LIBFLAGS
		yield "libcxx/ottd_new.cpp", HERE + "/libsrc/ottd_new.cpp", LIBFLAGS

def main():
	args = sys.argv[1:]
	j = os.cpu_count()
	if args[:1] == ["-j"]:
		j = int(args[1]); args = args[2:]
	if args[:1] in (["-rt"], ["-lib"], ["-c"]):
		us = list(others(args[0][1:]))
		args = args[1:]
	else:
		us = list(units())
	us = [u for u in us if not args or any(s in u[0] for s in args)]
	bad = 0
	with ThreadPoolExecutor(j) as ex:
		for rel, rc in ex.map(one, us):
			if rc:
				bad += 1
				print("FAIL", rel, flush=True)
	print("%d units, %d failed" % (len(us), bad))
main()
