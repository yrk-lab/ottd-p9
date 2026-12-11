#!/bin/bash
# bundle: OpenTTD for 9front (or 9legacy) as one file
# usage: [sys=9legacy] [arch=386|arm] dist/bundle.sh

# The file is work/bundle/openttd-<version>-9front-amd64.tgz, or
# -plan9-amd64 for 9legacy (Plan 9 from Bell Labs carried on); arch=386
# gives -386 with 8.openttd, arch=arm -arm with 5.openttd (the binary
# test/arm/game.rc or legacy.rc built).  The version is the release's
# (work/ottdrev).  It holds the directory openttd/ with the binary as
# Plan 9 names it before it is installed (6.openttd), the data the game
# finds next to it (lang, ai, game, media, bin, baseset with OpenGFX,
# OpenSFX and OpenMSX), the licences of all that is in the binary
# (licences.sh), OpenTTD's README.md, README.Plan9 (bundle.README.Plan9,
# the system named: how to run and install it, and where its source
# is) and an mkfile that installs it (bundle.mkfile: mk install, BIN as
# usual).  The binary is the one test/vm/run9front.sh built on 9front
# (work/tu/obj.9front), or test/vm/run9legacy.sh on 9legacy
# (obj.9legacy): run that first.
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../bin/ottddefs.sh"
sys=${sys:-9front}
arch=${arch:-amd64}
case $arch in
amd64)
	O=6
	tu=$work/tu
	;;
386)
	O=8
	tu=$work/386/tu
	;;
arm)
	O=5
	tu=$work/arm/tu
	;;
*)
	fatal "arch=$arch: amd64, 386 or arm"
	;;
esac
case $sys in
9front)
	name=9front
	title=9front
	run=test/vm/run9front.sh
	;;
9legacy)
	name=plan9
	title=9legacy
	run='test/vm/run9legacy.sh (script=test/vm/build9legacy.rc)'
	;;
*)
	fatal "sys=$sys: 9front or 9legacy"
	;;
esac
bin=$tu/obj.$sys/$O.openttd
test -f "$bin" || fatal "no $bin: run arch=$arch $run"
for s in opengfx opensfx openmsx
do
	test -d "$data/openttd/baseset/$s" || fatal "no $s: run bin/setupottd.sh"
done

version=$(cut -f1 "$work/ottdrev")
test -n "$version" || fatal "no version in $work/ottdrev: run bin/setupottd.sh"
tgz=$work/bundle/openttd-$version-$name-$arch.tgz
b=$work/bundle/tree
{
	rm -rf "${b:?}" &&
	mkdir -p "$b/openttd" &&
	cp "$bin" "$b/openttd/$O.openttd"
} || exit
# the build's data (-L: copies, not links)
for d in lang ai game media bin baseset
do
	cp -rL "$work/build-p9/$d" "$b/openttd/$d" || exit
done
for s in opengfx opensfx openmsx
do
	cp -rL "$data/openttd/baseset/$s" "$b/openttd/baseset/$s" || exit
done
"$here/licences.sh" "$b/openttd/doc" || exit
commit=$(git -C "$here/.." rev-parse --short=12 HEAD) || exit
if ! git -C "$here/.." diff --quiet HEAD --
then
	commit="$commit (with uncommitted changes)"
fi
ottdhash=$(cut -f4 "$work/ottdrev")
{
	sed \
		-e "s/@SYSTEM@/$title/g" \
		-e "s/@ARCH@/$arch/g" \
		-e "s/@BIN@/$O.openttd/g" \
		-e "s/@VERSION@/$version/g" \
		-e "s/@COMMIT@/$commit/g" \
		-e "s/@OTTDHASH@/$ottdhash/g" \
		"$here/bundle.README.Plan9" >"$b/openttd/README.Plan9" \
		&&
	cp "$here/bundle.mkfile" "$b/openttd/mkfile" &&
	cp "$ref/README.md" "$b/openttd/README.md"
} || exit
# Plan 9's tar reads ustar; owner and times as in a release
tar -C "$b" \
	--format=ustar \
	--owner=0 \
	--group=0 \
	--numeric-owner \
	-czf "$tgz" openttd \
	&&
echo "$tgz: $(du -h "$tgz" | cut -f1)"
