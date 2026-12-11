# ottddefs: the OpenTTD build's settings, shared by the scripts
# usage: . bin/ottddefs.sh

# These may be set in the environment:
#	work	OpenTTD clone, source trees, builds, game data
#	out	gate runs
#	tag	OpenTTD release, and the other versions in ../pins
#	arch	the Plan 9 architecture (defs.sh): amd64
#		(default), 386 or arm.  What is translated for 386 is kept
#		apart: the gate runs in out/386, the translation in
#		work/386/tr, FreeType's headers in work/386/ft9; for arm, the
#		same in arm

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

work=${work:-$repo/work}
. "$repo/pins"
arch=${arch:-amd64}
xzflags=		# liblzma's flags for the architecture (translate.sh)
layoutrun=		# what runs layoutcc's program (arm: cat, layoutir.py)
case $arch in
amd64)
	out=${out:-$work/gate}
	tr=$work/tr		# translate.sh's
	ft9=$work/ft9		# FreeType's headers in Plan 9's model (ft9.sh)
	irflags=
	layoutcc=		# ft9.sh's layout9.c (native.sh's on amd64)
	;;
386)
	out=${out:-$work/gate/386}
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
	out=${out:-$work/gate/arm}
	tr=$work/arm/tr
	ft9=$work/arm/ft9
	irflags="-UPOINTER_IS_64BIT -mllvm -inline-threshold=200 -idirafter $work/zlib -idirafter $work/xz/src/liblzma/api"
	# liblzma's configuration is the x86-64 host's (translate.sh,
	# build-xz): not what it found of x86's
	xzflags="-UHAVE_CPUID_H -UHAVE_IMMINTRIN_H -UHAVE__MM_MOVEMASK_EPI8"
	# FreeType's structs as clang lays them out for the translation's
	# ARM target (defs.sh's archflags), with no ARM linker
	# here, not linked but read from the IR (layoutir.py); the arm Plan 9
	# build compares 5c's with them
	layoutcc="$repo/sysroot/layoutir.py clang-17 --target=armv7-unknown-linux-gnueabihf --sysroot=/usr/arm-linux-gnueabihf -mabi=apcs-gnu -mfloat-abi=hard -fsigned-char"
	layoutrun=cat
	;;
*)
	fatal "no architecture $arch: amd64, 386 or arm"
	;;
esac

git=$work/openttd		# clone of the fork
ref=$work/src-ref		# stock source, no .git
p9=$work/src-p9			# the fork's plan9-$tag (prep.sh)
data=$work/data			# XDG_DATA_HOME for test runs: baseset

zlib=$work/zlib			# its sources, translated with the program
xz=$work/xz			# its sources, translated with the program
freetype=$work/freetype		# built natively on 9front; its headers in 6c's model for the translation

PATH=/usr/lib/llvm-17/bin:$PATH

