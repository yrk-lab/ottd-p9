# Phase 1 settings shared by the scripts; sourced, not run.
# These may be set in the environment:
#	work	OpenTTD clone, source trees, builds, game data
#	out	gate runs
#	tag	OpenTTD release
#	arch	the Plan 9 architecture (../phase0/common.sh): amd64
#		(default), 386 or arm.  What is translated for 386 is kept
#		apart: the gate runs in out/386, the translation in
#		work/386/tr, FreeType's headers in work/386/ft9; for arm, the
#		same in arm

top=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=${work:-$top/work}
tag=${tag:-15.3}
arch=${arch:-amd64}
xzflags=		# liblzma's flags for the architecture (translate.sh)
layoutrun=		# what runs layoutcc's program (arm: cat, layoutir.py)
case $arch in
amd64)
	out=${out:-$top/out}
	tr=$work/tr		# translate.sh's
	ft9=$work/ft9		# FreeType's headers in Plan 9's model (ft9.sh)
	irflags=
	layoutcc=		# ft9.sh's layout9.c (build_p9.sh's on amd64)
	;;
386)
	out=${out:-$top/out/386}
	tr=$work/386/tr
	ft9=$work/386/ft9
	# the native build (build-p9, x86-64) is configured for 64-bit
	# pointers.  The inliner a little below its default (225):
	# network/core/tcp_content.cpp calls TryGetBaseSetFile<SoundsSet>,
	# which it sees only declared, and sound.cpp's implicit instance,
	# the only one, is inlined away for i686 at 225 (8l: undefined);
	# at 200 sound.cpp keeps it, and the code barely changes
	irflags="-UPOINTER_IS_64BIT -mllvm -inline-threshold=200"
	# FreeType's structs as clang lays them out for i686 (layout9.c),
	# which the 386 Plan 9 build compares 8c's with
	layoutcc="clang-17 --target=i686-unknown-linux-gnu -static"
	;;
arm)
	# as 386: ILP32, and the inliner as 386's (sound.cpp's instance).
	# ARM's glibc headers (--sysroot) have no zlib.h or lzma.h, which
	# 386 takes from the host's: those of the sources translated with
	# the program (the same versions)
	out=${out:-$top/out/arm}
	tr=$work/arm/tr
	ft9=$work/arm/ft9
	irflags="-UPOINTER_IS_64BIT -mllvm -inline-threshold=200 -idirafter $work/zlib -idirafter $work/xz/src/liblzma/api"
	# liblzma's configuration is the x86-64 host's (translate.sh,
	# build-xz): not what it found of x86's
	xzflags="-UHAVE_CPUID_H -UHAVE_IMMINTRIN_H -UHAVE__MM_MOVEMASK_EPI8"
	# FreeType's structs as clang lays them out for the translation's
	# ARM target (../phase0/common.sh's archflags), with no ARM linker
	# here, not linked but read from the IR (layoutir.py); the arm Plan 9
	# build compares 5c's with them
	layoutcc="$top/layoutir.py clang-17 --target=armv7-unknown-linux-gnueabihf --sysroot=/usr/arm-linux-gnueabihf -mabi=apcs-gnu -mfloat-abi=hard -fsigned-char"
	layoutrun=cat
	;;
*)
	echo "common.sh: no architecture $arch: amd64, 386 or arm" >&2
	exit 1
esac

git=$work/openttd		# clone of the release tag
ref=$work/src-ref		# stock source, no .git
p9=$work/src-p9			# with patches/series applied
data=$work/data			# XDG_DATA_HOME for test runs: baseset

opengfx=7.1
opensfx=1.0.3			# the free sound set (Phase 3, sound)
openmsx=0.4.2			# the free music set (MIDI)
zlibtag=v1.3.1			# the system's version, so native and translated builds agree
zlib=$work/zlib			# its sources, translated with the program
xztag=v5.8.3			# liblzma: the system's version too
xz=$work/xz			# its sources, translated with the program
fttag=VER-2-15-0		# FreeType: the first release with a Plan 9 port (its mkfile)
freetype=$work/freetype		# built natively on 9front; its headers in 6c's model for the translation

PATH=/usr/lib/llvm-17/bin:$PATH

fatal()
{
	echo "$(basename "$0"): $*" >&2
	exit 1
}
