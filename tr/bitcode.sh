#!/bin/bash
# bitcode: compile OpenTTD to LLVM IR, into work/build-p9
# usage: tr/bitcode.sh

# CMake configures src-p9 (the fork's plan9-$tag; bin/prep.sh) with the
# toolchain plan9.cmake and ninja compiles each unit once: the units
# translate.sh takes, the generated sources and the data directories
# (lang, baseset...).  The game with its GUI, libraries as
# test/gate/ref.sh's, the Plan 9 drivers in.  Plan 9's paths: the
# personal directory is $home/lib/openttd, the installed data
# /sys/lib/openttd, no XDG directories (WITH_PLAN9).  No SSE (Plan 9's
# compilers have no vector types).  The build-time tools strgen and
# settingsgen are the reference build's (HOST_BINARY_DIR, upstream's
# cross-compiling mechanism): they run on Linux.  zlib, liblzma and
# FreeType: with no link to find them by, CMake is told they are there,
# with their sources' headers.
#
# The flags: 6c has no __int128, for libc++ nor for fmt; every template
# instance is in the unit that uses it; fmt prints to a FILE through
# fwrite and putc (its glibc path works on the FILE's buffer), and
# takes malloc from headers that libc++'s don't include.
. "$(dirname "$0")/../bin/defs.sh"

log=$bc.log
test -d "$p9" || fatal "no $p9: run bin/prep.sh"
test -f "$work/build-ref/strgen.cmake" || fatal 'no host tools: run test/gate/ref.sh'
test -d "$inc/v1" || fatal "no libc++ in $root: run bin/setup.sh"
flags="$target -U__SIZEOF_INT128__ -D_LIBCPP_DISABLE_EXTERN_TEMPLATE"
cmake -S "$p9" -B "$bc" -G Ninja -Wno-dev \
	-DCMAKE_TOOLCHAIN_FILE="$repo/tr/plan9.cmake" \
	-DCMAKE_C_FLAGS="$flags" \
	-DCMAKE_CXX_FLAGS="$flags -DFMT_USE_INT128=0 -DFMT_USE_FALLBACK_FILE=1 -include stdlib.h" \
	-DCMAKE_BUILD_TYPE=Release \
	-DOPTION_DEDICATED=OFF \
	-DOPTION_PLAN9=ON \
	-DPERSONAL_DIR=lib/openttd \
	-DGLOBAL_DIR=/sys/lib/openttd \
	-DHOST_BINARY_DIR="$work/build-ref" \
	-DFREETYPE_INCLUDE_DIR_ft2build="$freetype/include" \
	-DFREETYPE_INCLUDE_DIR_freetype2="$freetype/include" \
	-DFREETYPE_LIBRARY=/dev/null \
	-DZLIB_INCLUDE_DIR="$zlib" \
	-DZLIB_LIBRARY=/dev/null \
	-DLIBLZMA_INCLUDE_DIR="$xz/src/liblzma/api" \
	-DLIBLZMA_LIBRARY=/dev/null \
	-DLIBLZMA_HAS_AUTO_DECODER=ON \
	-DLIBLZMA_HAS_EASY_ENCODER=ON \
	-DLIBLZMA_HAS_LZMA_PRESET=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Fontconfig=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Harfbuzz=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_ICU=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_SDL2=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Allegro=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_OpenGL=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Fluidsynth=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_OpusFile=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_LZO=ON \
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
