#!/bin/bash
# check: from a fresh work/ (or what is already made) to the gates on the systems named
# usage: [sys='goken p9p 9front 9legacy'] [arch=386|arm] bin/check.sh

# The steps of BUILDING.md sections 2 and 3, each skipped when its
# result is there (the sources, the reference build and its saves);
# prep, bitcode, translate and buildtu always run and redo only what
# changed.  Then for each system in $sys (default goken): goken plays
# the gate with goken's build on Linux; p9p builds the units for Linux
# with its C library (mk SYS=linux), plays the gate with that build and
# opens its Plan 9 window through plan9port's devdraw on a virtual
# display (test/p9p/run.sh under xvfb-run), which must show a screenshot; 9front and 9legacy run
# test/vm/run9front.sh and run9legacy.sh (9legacy after the thread
# test t2, test/unit/tu.sh).  With arch=386 or arm the translation and
# goken's build are that architecture's, played against the same
# reference (amd64's, as the reference build is native) under the name
# goken386 or gokenarm, arm's under qemu-arm; with 386, 9legacy boots
# its 386 kernel.  9front is amd64 only, 9legacy amd64 or 386.
# Exits 1 if any system failed.
. "$(dirname "$0")/defs.sh"
# out of the environment: tr/buildtu.sh's sys names the builds it makes
systems=${sys:-goken}
unset sys
tu=$work/tu
name=goken
if [ "$arch" != amd64 ]
then
	tu=$work/$arch/tu
	name=goken$arch
fi

# step script...: run a step, stop if it failed
step()
{
	echo "== $*"
	"$@" || fatal "$1 failed"
}

# the sources and the reference are amd64's whatever $arch is, the
# gate's runs all in work/gate
if ! test -d "$work/src-ref"
then
	arch=amd64 step "$repo/bin/setupottd.sh"
fi
if ! test -x "$work/build-ref/openttd"
then
	arch=amd64 step "$repo/test/gate/ref.sh"
fi
if ! test -f "$work/gate/ref/regression.sav"
then
	arch=amd64 step "$repo/test/gate/gate.sh" run "$work/build-ref/openttd" ref
fi
step "$repo/bin/prep.sh"
step "$repo/tr/bitcode.sh"
step "$repo/tr/translate.sh"
step "$repo/tr/buildtu.sh"

fail=0
for s in $systems
do
	echo "== $s"
	case $s in
	goken)
		{
			run=$run out=$work/gate "$repo/test/gate/gate.sh" run "$tu/obj.goken/$O.openttd" "$name" &&
			out=$work/gate "$repo/test/gate/gate.sh" cmp ref "$name"
		} || fail=1
		;;
	p9p)
		if [ "$arch" != amd64 ]
		then
			warn "p9p: amd64 only"
			fail=1
			continue
		fi
		{
			rm -f "$work/p9p/shot.20.png" &&
			sys=linux "$repo/tr/buildtu.sh" &&
			out=$work/gate "$repo/test/gate/gate.sh" run "$work/tu/obj.linux/o.openttd" p9p &&
			out=$work/gate "$repo/test/gate/gate.sh" cmp ref p9p &&
			shots=20 runtime=25 xvfb-run -a -s '-screen 0 1280x1024x24' \
				"$repo/test/p9p/run.sh" &&
			test -f "$work/p9p/shot.20.png"
		} || fail=1
		;;
	9front)
		if [ "$arch" != amd64 ]
		then
			warn "9front: amd64 only"
			fail=1
			continue
		fi
		"$repo/test/vm/run9front.sh" || fail=1
		;;
	9legacy)
		if [ "$arch" = arm ]
		then
			warn "9legacy: amd64 or 386 only"
			fail=1
			continue
		fi
		# build9legacy.rc runs the thread test t2, translated here
		{
			"$repo/test/unit/tu.sh" t2 &&
			script=test/vm/build9legacy.rc "$repo/test/vm/run9legacy.sh"
		} || fail=1
		;;
	*)
		warn "no system $s: goken, p9p, 9front or 9legacy"
		fail=1
		;;
	esac
done
exit $fail
