#!/bin/bash
# licences: copy into dir the licences of OpenTTD and of all that is translated or linked with it
# usage: dist/licences.sh dir
. "$(dirname "$0")/../bin/ottddefs.sh"

# every bundle carries them (bundle.sh, srcbundle.sh): the binaries
# contain libc++, libc++abi, zlib, liblzma and FreeType
d=${1?}
llvm=$work/llvm-src
mkdir -p "$d" &&
	cp "$ref/COPYING.md" "$d/COPYING.md" &&
	cp "$ref/src/3rdparty/fmt/LICENSE.rst" "$d/3rdparty-fmt-LICENSE.rst" &&
	cp "$ref/src/3rdparty/nlohmann/LICENSE.MIT" "$d/3rdparty-nlohmann-LICENSE.MIT" &&
	cp "$llvm/libcxx/LICENSE.TXT" "$d/libcxx-LICENSE.TXT" &&
	cp "$llvm/libcxxabi/LICENSE.TXT" "$d/libcxxabi-LICENSE.TXT" &&
	cp "$zlib/LICENSE" "$d/zlib-LICENSE" &&
	cp "$xz/COPYING" "$d/xz-COPYING" &&
	cp "$xz/COPYING.0BSD" "$d/xz-COPYING.0BSD" &&
	cp "$freetype/docs/FTL.TXT" "$d/FreeType-FTL.TXT"
