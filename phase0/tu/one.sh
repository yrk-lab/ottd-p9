#!/bin/bash
# one [-x flags] [-e expected] [file...]
#	Each program (one .cpp or .c file; default ../tests/*.cpp and
#	../tests_p9/*.cpp, the Phase 0 tests) built as one unit by
#	build.sh, into out/one/name (with arch=386, out/386/one/name),
#	for goken, run in its source's directory and compared with a
#	native build's output and exit status (ref.out, kept in the
#	same directory).  -x adds clang flags; -e also compares the
#	output with the file expected.  The tree is left for Plan 9,
#	which builds it with mk SYS=...: ../../phase5/tests.rc on
#	9legacy.  Prints "name: PASS" or the reason a test failed.
set -uo pipefail
. "$(dirname "$0")/../common.sh"
xflags=
expected=
while getopts x:e: c; do
	case $c in
	x)	xflags=$OPTARG ;;
	e)	expected=$OPTARG ;;
	*)	fatal "usage: one [-x flags] [-e expected] [file...]" ;;
	esac
done
shift $((OPTIND-1))
[ $# -gt 0 ] || set -- "$top"/tests/*.cpp "$top"/tests_p9/*.cpp
# the native build is the host's (x86-64), whatever arch is
native=x86_64-unknown-linux-gnu
fail=0
for f in "$@"; do
	f=$(realpath "$f")
	t=$(basename "${f%.*}")
	d=$out/one/$t
	mkdir -p "$d/ir"
	case $f in
	*.cpp)	cc="clang++-17 $cxxflags" ;;
	*)	cc="clang-17 $cflags" ;;
	esac
	ncc=${cc/--target=$triple/--target=$native}
	[ -z "$targetflags" ] || ncc=${ncc/"$targetflags"/}
	$cc $xflags -c -emit-llvm "$f" -o "$d/ir/main.bc.new" &&
		$ncc $nativeld $xflags "$f" -o "$d/ref" -lm || {
		echo "$t: CLANG FAILED"; fail=1; continue
	}
	cmp -s "$d/ir/main.bc.new" "$d/ir/main.bc" || mv "$d/ir/main.bc.new" "$d/ir/main.bc"
	rm -f "$d/ir/main.bc.new"
	echo "main $d/ir/main.bc" >"$d/units.new"
	cmp -s "$d/units.new" "$d/units.list" || mv "$d/units.new" "$d/units.list"
	rm -f "$d/units.new"
	sys=goken "$top/tu/build.sh" "$d/units.list" "$d" "$t" >"$d/build.log" 2>&1 || {
		echo "$t: BUILD FAILED"; tail -3 "$d/build.log"; fail=1; continue
	}
	# the output, and the exit status apart (the output may not end
	# in a newline); tests.rc compares 9legacy's with ref.out, both
	(cd "$(dirname "$f")" && timeout 300 "$d/ref" </dev/null >"$d/ref.out" 2>&1; echo rc=$? >"$d/ref.rc")
	(cd "$(dirname "$f")" && timeout 300 $run "$d/obj.goken/$O.$t" </dev/null >"$d/out" 2>&1; echo rc=$? >"$d/rc")
	if ! cmp -s "$d/ref.out" "$d/out" || ! cmp -s "$d/ref.rc" "$d/rc"; then
		echo "$t: DIFFERENT"
		diff "$d/ref.out" "$d/out" | head -6
		echo "	native $(cat "$d/ref.rc"), goken $(cat "$d/rc")"
		fail=1
	elif [ -n "$expected" ] && ! cmp -s "$expected" "$d/out"; then
		echo "$t: DIFFERENT from $expected (native agrees)"
		fail=1
	else
		echo "$t: PASS"
	fi
done
exit $fail
