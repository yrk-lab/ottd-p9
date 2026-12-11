# defs: the translator's settings, shared by the scripts
# usage: . bin/defs.sh

# These may be set in the environment:
#	work	clones and builds (llvm-cbe, libc++ sources, goken9cc)
#	out	per-test output
#	cbe	the llvm-cbe binary
#	goken	goken9cc tree (Plan 9 compilers hosted on Linux)
#	nine	9front root, kernel and u9fs for test/vm/run9front.sh
#	arch	the Plan 9 architecture, as $objtype names it: amd64
#		(default), 386 or arm.  It picks the clang target, the
#		compilers (O=6: 6c, 6l; O=8: 8c, 8l; O=5: 5c, 5l), the
#		runtime's C ABI header (rt/$arch/cabi.h); 386 and arm
#		output is kept apart, in out/386 and out/arm
#	triple	clang target
#	run	what runs goken's binaries for $arch on this host: nothing
#		(natively) or QEMU's user-mode emulator (arm: qemu-arm)
#	fe	the C++ front end: cbe (default: clang, then llvm-cbe;
#		tr/) or edg (EDG's cpfe, C++ to C directly; edg/,
#		amd64 on 9front only)

# repo: this checkout, or (from the environment) another one whose
# tree and work the scripts then use
repo=${repo:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}

# messages for the scripts that source this: warn goes on, fatal stops
warn()
{
	echo "$(basename "$0"): $*" >&2
}
fatal()
{
	warn "$@"
	exit 1
}

. "$repo/pins"
work=${work:-$repo/work}
cbe=${cbe:-$work/llvm-cbe/build/tools/llvm-cbe/llvm-cbe}
goken=${goken:-$work/goken9cc}
nine=${nine:-${HOME?}/9front}
arch=${arch:-amd64}
fe=${fe:-cbe}
export arch	# unit.sh, which mk runs, translates for it
run=
ld64=-mlong-double-64
lowerflags=
targetflags=	# archflags only the target takes (not a native build)
case $arch in
amd64)
	O=6
	out=${out:-$work/out}
	triple=${triple:-x86_64-unknown-linux-gnu}	# Phase 2+: a Plan 9 triple
	archflags=
	cbeflags=
	;;
386)
	# ILP32, but with glibc's 64-bit off_t and time_t, as on amd64:
	# glibc's calls then have names of their own (__stat64_time64,
	# lseek64), which lower.py maps back (plan9/386/glibc.names)
	O=8
	out=${out:-$work/out/386}
	triple=${triple:-i686-unknown-linux-gnu}
	archflags="-D_FILE_OFFSET_BITS=64 -D_TIME_BITS=64"
	# a variable for each 64-bit value: 8c has too few registers
	# for llvm-cbe's deep 64-bit expressions (out of fixed registers);
	# float to int through int64_t: 8c's float-to-unsigned rounds to
	# nearest (tests/fptoi.cpp)
	cbeflags="-cbe-split-i64 -cbe-fptoi-via-i64"
	;;
arm)
	# 32-bit ARM Linux's glibc headers (--sysroot: the
	# libc6-dev-armhf-cross package), ILP32 with 64-bit off_t and
	# time_t as on 386 (plan9/arm/glibc.names).  The old APCS
	# (-mabi=apcs-gnu) aligns 64-bit integers and doubles to 4 bytes,
	# as 5c lays out structures; EABI's 8 would not match 5c.  char
	# is signed, as 5c's; ARM Linux's is unsigned.
	O=5
	out=${out:-$work/out/arm}
	triple=${triple:-armv7-unknown-linux-gnueabihf}
	targetflags="--sysroot=/usr/arm-linux-gnueabihf -mabi=apcs-gnu -mfloat-abi=hard"
	archflags="$targetflags -fsigned-char -D_FILE_OFFSET_BITS=64 -D_TIME_BITS=64"
	cbeflags=
	ld64=
	# ARM faults on a misaligned word: llvm-cbe's under-aligned
	# loads and stores a byte at a time, and 5c switches on 32 bits at
	# most (plan9/lower.py)
	lowerflags="--strict-align --switch32"
	run=qemu-arm
	;;
*)
	fatal "no architecture $arch: amd64, 386 or arm"
	;;
esac

PATH=/usr/lib/llvm-17/bin:$PATH

# The language mode the OpenTTD build will use: C++20 with exceptions
# and RTTI.  Exceptions are lowered in the IR (lowereh) and run on the
# setjmp/longjmp runtime in eh/.  Plan 9 compilers have no 128-bit
# integers: libc++ is configured as for a target without __int128
# (std::filesystem's file_time_type then counts nanoseconds in 64 bits),
# and long double is double (-mlong-double-64, $ld64; ARM's already is,
# and clang takes no such flag there), as on Plan 9: there is no
# x87 80-bit type there.  Not position independent (-fno-pic -fno-pie):
# Plan 9 binaries are not, and for PIC LLVM turns lookup tables into
# relative ones (&x - &table), which are no C constant expressions.
# Programs and the libc++ IR are compiled alike, so the ABI agrees.
cxxflags="--target=$triple -std=c++20 -stdlib=libc++ -O1 -g0 $ld64 -fno-pic -fno-pie -D_LIBCPP_DISABLE_EXTERN_TEMPLATE -D_LIBCPP_HAS_NO_INT128 $archflags"
cflags="--target=$triple -std=gnu11 -fgnu89-inline -O1 -g0 -w $ld64 -fno-pic -fno-pie $archflags"
nativeld="-no-pie"	# native reference builds link such objects

# parts of libc++ that are not header-only
# (OpenTTD needs iostreams and locale for its console, regex, and
# mutex/condition_variable/thread/chrono, which run single threaded)
libcxxsrcs="string hash charconv algorithm memory variant optional system_error
	filesystem/path filesystem/operations filesystem/directory_iterator filesystem/directory_entry
	filesystem/filesystem_clock filesystem/filesystem_error filesystem/int128_builtins
	ios ios.instantiations iostream locale regex
	mutex mutex_destructor condition_variable condition_variable_destructor thread chrono future
	ryu/d2fixed ryu/d2s ryu/f2s"

# put goken's 6c, 6l, rc etc. first in PATH
gokenpath()
{
	test -x "$goken/ROOT/arch/boot-gcc/bin/6c" || fatal "no goken9cc in $goken: run bin/setupgoken.sh"
	PATH=$goken/bin:$goken/ROOT/arch/boot-gcc/bin:$PATH
	export objtype=amd64
}

# lowereh in.ll out.ll invoke.c: Emscripten-style exception lowering.
# Invokes become calls through __invoke_<sig> wrappers (generated into
# invoke.c) and a test of __THREW__; see eh/eh.h.  The wrappers are
# plain C functions and there are no threads: drop cc99, thread_local,
# and arm_apcscc (the APCS of arch=arm, which llvm-cbe takes for
# __stdcall: the C compiler's own convention is the one wanted).
# Also make member-pointer calls independent of function alignment
# (eh/pmf.py: Plan 9's linker does not align functions).
lowereh()
{
	opt-17 -wasm-lower-em-ehsjlj -enable-emscripten-cxx-exceptions "$1" -S -o - |
		sed 's/ thread_local / /; s/ cc99 / /; s/ arm_apcscc / /g' >"$2.em" &&
	test -s "$2.em" &&
	python3 "$repo/tr/pmf.py" "$2.em" "$2.pmf" >/dev/null &&
	python3 "$repo/tr/mkinvoke.py" "$2.pmf" "$2" "$3"
}

# the libc++/libc++abi IR modules (libcxx.sh), from which
# tu/libunits.py takes what a program needs, as a static linker would
libir=$out/libcxx-ir
