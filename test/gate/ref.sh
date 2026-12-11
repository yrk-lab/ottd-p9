#!/bin/bash
# ref: build the reference, stock OpenTTD (src-ref) as upstream builds it on Linux
# usage: test/gate/ref.sh
. "$(dirname "$0")/../../bin/ottddefs.sh"

# System compiler, libstdc++, exceptions, threads; the game with its
# GUI, which draws to the null driver for the gate (-D runs a
# dedicated server).  Libraries the Plan 9 build lacks are left out,
# as they don't affect the simulation: zlib and liblzma are the
# system's (the translation has the same versions), fonts the built-in
# sprite font.  ALLEGRO_FOUND only satisfies upstream's "SDL2 or
# Allegro" check: the Allegro driver tests Allegro_FOUND, still unset
b=$work/build-ref
log=$work/build-ref.log
test -d "$ref" || fatal "no $ref: run bin/setupottd.sh"
cmake -S "$ref" -B "$b" -G Ninja -Wno-dev \
	-DCMAKE_BUILD_TYPE=Release \
	-DOPTION_DEDICATED=OFF \
	-DALLEGRO_FOUND=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Freetype=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Fontconfig=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Harfbuzz=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_ICU=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_SDL2=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Allegro=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_OpenGL=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Fluidsynth=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_OpusFile=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_LZO=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_LibLZMA=OFF \
	-DCMAKE_DISABLE_FIND_PACKAGE_PNG=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_CURL=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_unofficial-breakpad=ON \
	-DCMAKE_DISABLE_FIND_PACKAGE_Grfcodec=ON \
	>"$log" ||
	fatal "cmake failed; log in $log"
if ! ninja -C "$b" openttd >>"$log" 2>&1
then
	tail -20 "$log"
	fatal "build failed; log in $log"
fi
echo "built $b/openttd"
