#!/bin/bash
# check: from a fresh work/ (or what is already made) to the gates on the systems named
# usage: [sys='goken 9front 9legacy'] bin/check.sh

# The steps of BUILDING.md sections 2 and 3, each skipped when its
# result is there (the sources, the reference build and its saves);
# prep, bitcode, translate and buildtu always run and redo only what
# changed.  Then for each system in $sys (default goken): goken plays
# the gate with goken's build on Linux; 9front and 9legacy run
# test/vm/run9front.sh and run9legacy.sh (9legacy after the thread
# test t2, test/unit/tu.sh).
# Exits 1 if any system failed.
. "$(dirname "$0")/defs.sh"
# out of the environment: tr/buildtu.sh's sys names the builds it makes
systems=${sys:-goken}
unset sys

# step script...: run a step, stop if it failed
step()
{
	echo "== $*"
	"$@" || fatal "$1 failed"
}

if ! test -d "$work/src-ref"
then
	step "$repo/bin/setupottd.sh"
fi
if ! test -x "$work/build-ref/openttd"
then
	step "$repo/test/gate/ref.sh"
fi
if ! test -f "$work/gate/ref/regression.sav"
then
	step "$repo/test/gate/gate.sh" run "$work/build-ref/openttd" ref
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
			"$repo/test/gate/gate.sh" run "$work/tu/obj.goken/6.openttd" goken &&
			"$repo/test/gate/gate.sh" cmp ref goken
		} || fail=1
		;;
	9front)
		"$repo/test/vm/run9front.sh" || fail=1
		;;
	9legacy)
		# build9legacy.rc runs the thread test t2, translated here
		{
			"$repo/test/unit/tu.sh" t2 &&
			script=test/vm/build9legacy.rc "$repo/test/vm/run9legacy.sh"
		} || fail=1
		;;
	*)
		warn "no system $s: goken, 9front or 9legacy"
		fail=1
		;;
	esac
done
exit $fail
