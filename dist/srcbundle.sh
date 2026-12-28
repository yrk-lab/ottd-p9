#!/bin/bash
# srcbundle: OpenTTD's source for Plan 9 as one file
# usage: dist/srcbundle.sh

# The file is work/srcbundle/openttd-<version>-src.tgz: the C that
# tr/translate.sh made of the release (work/tu), what it links with (the
# Plan 9 glue, rt, and the C library, cxx9), FreeType's source, the
# data, the licences, and an mkfile that builds and installs it with the
# system's own compilers on 9front or 9legacy, amd64.  README.Plan9
# (srcbundle.README) says that the C is generated, how, and from what:
# this repository's commit and the tools' versions are filled in.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../bin/defs.sh"
tu=$work/tu
test -f "$tu/units.c" || fatal "no $tu: run tr/translate.sh"
test -x "$clang/clang" || fatal "no $clang/clang: run bin/setup.sh"
for s in opengfx opensfx openmsx
do
	test -d "$data/openttd/baseset/$s" || fatal "no $s: run bin/setupottd.sh"
done

{
	version=$(cut -f1 "$work/ottdrev") &&
	ottdhash=$(cut -f4 "$work/ottdrev") &&
	commit=$(git -C "$repo" rev-parse --short=12 HEAD)
} || exit
dirty=
if ! git -C "$repo" diff --quiet HEAD --
then
	dirty=' (with uncommitted changes)'
fi
b=$work/srcbundle/src
d=$b/openttd-$version-src
{
	rm -rf "${b:?}" &&
	mkdir -p "$d/tu/c" "$d/plan9" "$d/doc"
} || exit

# the generated C, with its lists; the mkfile and the glue; cxx9
n=0
for u in $(cat "$tu"/units.{game,lib,c})
do
	cp "$tu/c/$u.c" "$tu/c/$u.i.c" "$d/tu/c/" || exit
	n=$((n + 1))
done
{
	cp "$tu"/units.{game,lib,c} "$d/tu/" &&
	cp "$repo/plan9/mkfile" "$d/plan9/mkfile" &&
	cp -r "$repo/rt" "$d/rt" &&
	mkdir -p "$d/cxx9" &&
	cp -rL "$cxx9"/{README.md,files.mk,cbe,clang,edg,include,rt} "$d/cxx9/" &&
	# FreeType's source, with its Plan 9 mkfile
	mkdir -p "$d/freetype" &&
	tar -c -C "$freetype" --exclude .git --exclude '*.6' --exclude '*.a6' \
		--exclude p9ftopt.h . | tar -x -C "$d/freetype"
} || exit

# the data, as the binary bundle's
for x in lang ai game media bin baseset
do
	cp -rL "$work/build-p9/$x" "$d/$x" || exit
done
for s in opengfx opensfx openmsx
do
	cp -rL "$data/openttd/baseset/$s" "$d/baseset/$s" || exit
done

# the licences: OpenTTD's and its third-party code's, and of what was
# translated with it (libc++, libc++abi, zlib, liblzma) or is linked
# (FreeType); the mkfile, and README.Plan9 with what it was made from
{
	"$repo/dist/licences.sh" "$d/doc" &&
	cp "$ref/README.md" "$d/README.md" &&
	cp "$here/srcbundle.mkfile" "$d/mkfile" &&
	clangv=$("$clang/clang" --version | sed 1q)
} || exit
sed \
	-e "s|@VERSION@|$version|g" \
	-e "s|@OTTDHASH@|$ottdhash|g" \
	-e "s|@COMMIT@|$commit$dirty|g" \
	-e "s|@CLANG@|$clangv|g" \
	-e "s|@LLVM@|$llvmrev|g" \
	-e "s|@CXX9@|$cxx9rev|g" \
	-e "s|@CBE@|$cberev|g" \
	-e "s|@FREETYPE@|$fttag|g" \
	-e "s|@ZLIB@|$zlibtag|g" \
	-e "s|@XZ@|$xztag|g" \
	"$here/srcbundle.README" >"$d/README.Plan9" || exit

tgz=$work/srcbundle/openttd-$version-src.tgz
tar -C "$b" \
	--format=ustar \
	--owner=0 \
	--group=0 \
	--numeric-owner \
	-czf "$tgz" "openttd-$version-src" \
	&&
echo "$tgz: $(du -h "$tgz" | cut -f1); $n generated units"
