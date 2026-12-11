#!/bin/bash
# ft9: FreeType's public headers in Plan 9's data model, for the translation
# usage: [arch=386|arm] sysroot/ft9.sh

# The headers go in work/ft9/include.  On 9front FreeType is built
# natively by its own mkfile (6c, builds/plan9), where long is 32 bits,
# as are size_t and ptrdiff_t (its p9lib.h makes them ulong and int);
# clang's x86-64 long is 64.  LLVM IR has no long, so it matters only
# where the translated code meets FreeType: its structs and calls.
# These headers say what 6c means: every long that is not part of long
# long is int (FT_Long, FT_Pos, FT_Fixed, the structs' unsigned longs),
# size_t unsigned int, FT_PtrDist int, FT_SIZEOF_LONG 4; the options
# are those of the native build (p9ftopt.h: no zlib, no LZW).
# Pointers, long long and enums are the same on both sides.  layout9.c
# checks the structs OpenTTD reads against 6c's.  With arch=386, for
# 8c, in work/386/ft9: clang's i686 long is 32 bits already, as are
# size_t and pointers, so the same rewriting changes nothing there, and
# 8c does not round structs up to 8 bytes: no pad (ft9pad, below).
. "$(dirname "$0")/../bin/ottddefs.sh"
test -d "$freetype/include" || fatal "no $freetype: run bin/setupottd.sh"
# made in ft9.new, kept only if it differs (the build's dependencies
# are the headers' times)
final=$ft9
o=$ft9.new
{
	mkdir -p "$(dirname "$final")" &&
	rm -rf "$o" &&
	mkdir -p "$o" &&
	cp -r "$freetype/include" "$o/include" &&
	find "$o/include" -name '*.h' -print0 |
		xargs -0 sed -i -E '
			s/long long/LONG_LONG_/g
			s/\blong\b/int/g
			s/LONG_LONG_/long long/g
			s/\bsize_t\b/unsigned int/g
			s/\bULONG_MAX\b/UINT_MAX/g
			s/\bLONG_MAX\b/INT_MAX/g
			s/\bLONG_MIN\b/INT_MIN/g
			s/(#define ft_ptrdiff_t +)ptrdiff_t/\1int/
		'
} || exit
# 6c rounds every struct up to a multiple of 8 bytes, clang does not:
# where that makes a size differ (layout9.c), an explicit pad
if [ "$arch" = amd64 ]
then
	ft=$o/include/freetype/freetype.h
	sed -i '/typedef struct  FT_Size_Metrics_/,/} FT_Size_Metrics;/ s/^\( *FT_Pos *max_advance;.*\)$/\1\n    FT_Int     pad6c_;      \/* 6c: 32 bytes *\//' \
		"$ft" || exit
	grep -q pad6c_ "$ft" || fatal 'freetype.h: FT_Size_Metrics not padded'
fi
# integer-types.h would take long's size from the host's limits; the
# native build's options (its mkfile's p9ftopt.h)
it=$o/include/freetype/config/integer-types.h
{
	sed -i '0,/#ifndef FT_SIZEOF_LONG$/s//#define FT_SIZEOF_LONG  ( 32 \/ FT_CHAR_BIT )\n&/' "$it" &&
	sed -i '
		/#define FT_CONFIG_OPTION_USE_LZW/ s!^!// !
		/#define FT_CONFIG_OPTION_USE_ZLIB/ s!^!// !
	' "$o/include/freetype/config/ftoption.h"
} || exit
grep -q '#define FT_SIZEOF_LONG  ( 32' "$it" || fatal 'integer-types.h: FT_SIZEOF_LONG not set'
if test -d "$final" && diff -rq "$o" "$final" >/dev/null
then
	rm -rf "$o"
else
	{
		rm -rf "$final" &&
		mv "$o" "$final"
	} || exit
fi
echo "$final/include"
# FreeType's structs as the translation sees them (layout9.c), for the
# Plan 9 build to compare its compiler's with: work/386/layout9.clang
# (amd64's, work/layout9.clang, is native.sh's)
if test -n "$layoutcc"
then
	$layoutcc -w -I"$final/include" -o "$ft9.layout9" "$repo/sysroot/layout9.c" &&
	$layoutrun "$ft9.layout9" >"$(dirname "$ft9")/layout9.clang" &&
	rm -f "$ft9.layout9" &&
	echo "$(dirname "$ft9")/layout9.clang"
fi
