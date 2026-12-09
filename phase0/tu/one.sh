#!/bin/bash
# one [test...]
#	Each of ../tests/*.cpp (the whole-program tests run_phase0.sh
#	builds) built as one unit by build.sh, into out/one/test (with
#	arch=386, out/386/one/test), for goken, run and compared with the
#	native build's output (out/test/ref.out, from run_phase0.sh).  The
#	tree is left for Plan 9, which builds it with mk SYS=...:
#	../../phase5/tests.rc on 9legacy.
set -uo pipefail
. "$(dirname "$0")/../common.sh"
[ $# -gt 0 ] || set -- $(cd "$top/tests" && ls *.cpp | sed 's/\.cpp$//')
fail=0
for t in "$@"; do
	d=$out/one/$t
	mkdir -p "$d/ir"
	clang++-17 $cxxflags -c -emit-llvm "$top/tests/$t.cpp" -o "$d/ir/main.bc.new" || {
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
	(cd "$d" && timeout 60 $run "./obj.goken/$O.$t" >out 2>&1; echo rc=$? >>out)
	if cmp -s "$top/out/$t/ref.out" "$d/out"; then
		echo "$t: PASS"
	else
		echo "$t: DIFFERENT"
		diff "$top/out/$t/ref.out" "$d/out" | head -6
		fail=1
	fi
done
exit $fail
