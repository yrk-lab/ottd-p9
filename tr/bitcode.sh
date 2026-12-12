#!/bin/bash
# bitcode: compile OpenTTD to LLVM bitcode with the bitcode toolchain, into work/build-p9
# usage: [arch=386|arm] tr/bitcode.sh

# bin/p9cmake configures src-p9 (the fork's plan9-$tag; bin/prep.sh)
# for $arch (work/build-p9, or work/$arch/build-p9) and ninja compiles
# each unit once, to bitcode: the units translate.sh takes, the
# generated sources and the data directories (lang, baseset...).  The
# game with its GUI, libraries as test/gate/ref.sh's, the Plan 9
# drivers in.  FreeType's headers are ft9.sh's, in Plan 9's data
# model, which only 9front's native library matches (layout9.c's
# output, work/layout9.clang, is what build.rc compares 6c's with).
# Plan 9's paths: the personal directory is $home/lib/openttd, the
# installed data /sys/lib/openttd, no XDG directories (WITH_PLAN9).  No
# SSE (Plan 9 compilers have no vector types).  The build-time tools
# strgen and settingsgen are the reference build's (HOST_BINARY_DIR,
# upstream's cross-compiling mechanism): they run on Linux and are
# never translated.  fmt prints to a FILE through fwrite and putc
# (FMT_USE_FALLBACK_FILE: its glibc path works on the FILE's internal
# buffer pointers, which the Plan 9 runtime does not keep), without
# __int128.  zlib and liblzma are translated from their sources
# (translate.sh): with no link to find them by, CMake is told they are
# there, with those sources' headers (not the host's /usr/include, which
# as -isystem would come before libc++'s under ARM's --sysroot).
. "$(dirname "$0")/../bin/ottddefs.sh"

log=$bc.log
test -d "$p9" || fatal "no $p9: run bin/prep.sh"
test -f "$work/build-ref/strgen.cmake" || fatal 'no host tools: run test/gate/ref.sh'
"$repo/sysroot/ft9.sh" >/dev/null || exit
CXXFLAGS="$irflags -DFMT_USE_INT128=0 -DFMT_USE_FALLBACK_FILE=1" \
	"$repo/bin/p9cmake" cmake -S "$p9" -B "$bc" -G Ninja -Wno-dev \
	-DCMAKE_BUILD_TYPE=Release \
	-DOPTION_DEDICATED=OFF \
	-DOPTION_PLAN9=ON \
	-DPERSONAL_DIR=lib/openttd \
	-DGLOBAL_DIR=/sys/lib/openttd \
	-DCMAKE_DISABLE_FIND_PACKAGE_Freetype=OFF \
	-DFREETYPE_INCLUDE_DIR_ft2build="$ft9/include" \
	-DFREETYPE_INCLUDE_DIR_freetype2="$ft9/include" \
	-DFREETYPE_LIBRARY=/dev/null \
	-DCMAKE_DISABLE_FIND_PACKAGE_Fontconfig=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Harfbuzz=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_ICU=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_SDL2=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Allegro=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_OpenGL=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Fluidsynth=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_OpusFile=ON \
	-DHOST_BINARY_DIR="$work/build-ref" \
	-DCMAKE_DISABLE_FIND_PACKAGE_LZO=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_LibLZMA=OFF \
	-DZLIB_INCLUDE_DIR="$work/zlib" \
	-DZLIB_LIBRARY=/dev/null \
	-DLIBLZMA_INCLUDE_DIR="$work/xz/src/liblzma/api" \
	-DLIBLZMA_LIBRARY=/dev/null \
	-DLIBLZMA_HAS_AUTO_DECODER=ON \
	-DLIBLZMA_HAS_EASY_ENCODER=ON \
	-DLIBLZMA_HAS_LZMA_PRESET=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_PNG=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_CURL=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_unofficial-breakpad=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Grfcodec=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_SSE=ON \
	-DSSE_FOUND=OFF \
	>"$log" ||
	fatal "cmake failed; log in $log"
if ! ninja -C "$bc" -k 0 openttd >>"$log" 2>&1
then
	grep -c 'error:' "$log" | sed 's/^/errors: /'
	fatal "build failed; log in $log"
fi
echo "built $bc"
