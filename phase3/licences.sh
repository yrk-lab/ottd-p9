#!/bin/bash
# licences dir
#	Copy into dir the licences every bundle carries (bundle.sh, the
#	binary ones; ../phase6/srcbundle.sh, the source): OpenTTD's and its
#	third-party code's, and those of what is translated with it (libc++,
#	libc++abi, zlib, liblzma) or linked (FreeType).  The binaries
#	contain all of them.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/.." && pwd)
. "$repo/phase1/common.sh"
d=$1
mkdir -p "$d"
cp "$ref/COPYING.md" "$d/COPYING.md"
for l in fmt/LICENSE.rst nlohmann/LICENSE.MIT; do
	cp "$ref/src/3rdparty/$l" "$d/3rdparty-$(dirname "$l")-$(basename "$l")"
done
llvm=$repo/phase0/work/llvm-src
cp "$llvm/libcxx/LICENSE.TXT" "$d/libcxx-LICENSE.TXT"
cp "$llvm/libcxxabi/LICENSE.TXT" "$d/libcxxabi-LICENSE.TXT"
cp "$zlib/LICENSE" "$d/zlib-LICENSE"
cp "$xz/COPYING" "$d/xz-COPYING"
cp "$xz/COPYING.0BSD" "$d/xz-COPYING.0BSD"
cp "$freetype/docs/FTL.TXT" "$d/FreeType-FTL.TXT"
