#!/bin/bash
# libcxx: libc++'s and libc++abi's compiled parts, and eh/match.cpp, as LLVM IR modules
# usage: sysroot/libcxx.sh
. "$(dirname "$0")/../bin/defs.sh"

# one module per source, with exceptions and RTTI, in $libir: an
# archive tr/libunits.py takes what a program needs from
src=$work/llvm-src/libcxx/src
abi=$work/llvm-src/libcxxabi
# built in a directory of its own and moved into place whole: two
# builds at once (tr/build.sh starts one when there is none) would
# otherwise write the same files, and a half-made $libir looks done
o=$libir.new.$$
trap 'rm -rf "$o"' EXIT
{
	rm -rf "$o" &&
	mkdir -p "$o"
} || exit
# as when libc++ is built on libc++abi: the std exception classes come from there
for f in $libcxxsrcs stdexcept
do
	clang++-17 $cxxflags -emit-llvm -D_LIBCPP_BUILDING_LIBRARY -DLIBCXX_BUILDING_LIBRARY \
		-DLIBCXX_BUILDING_LIBCXXABI -D_LIBCPPABI_VERSION=17000 \
		-I"$src" -I"$src/include" "$src/$f.cpp" -c -o "$o/cxx_$(basename "$f").bc" ||
		exit
done
for f in private_typeinfo stdlib_typeinfo stdlib_exception stdlib_stdexcept
do
	clang++-17 $cxxflags -emit-llvm -D_LIBCXXABI_BUILDING_LIBRARY -D_LIBCPP_BUILDING_LIBRARY \
		-I"$abi/include" -I"$abi/src" -I"$src" -I"$src/include" \
		-c "$abi/src/$f.cpp" -o "$o/abi_$f.bc" ||
		exit
done
{
	clang++-17 $cxxflags -emit-llvm -c -I"$abi/include" -I"$abi/src" \
		"$repo/rt/eh/match.cpp" -o "$o/match.bc" &&
	touch "$o/stamp"
} || exit
# another build may have finished first: its modules are the same
if ! test -f "$libir/stamp"
then
	{
		rm -rf "$libir" &&
		mv "$o" "$libir"
	} || exit
fi
echo "$libir: $(ls "$libir"/*.bc | wc -l) modules"
