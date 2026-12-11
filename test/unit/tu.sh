#!/bin/bash
# tu: the separately translated tests (test/unit/tu/tN), built unit by unit, run and compared
# usage: [arch=386|arm] test/unit/tu.sh [tN...]
. "$(dirname "$0")/../../bin/defs.sh"

# Each tN holds C++ units and the output a native build gives
# (expected).  Built into $out/tu/tN for goken (no threads) and Linux
# with plan9port (the program's threads on glibc's: thread.c,
# threadp9p.c); 9front builds the same tree with mk SYS=9front
# (test/vm/vmsh).  Other architectures build for goken only: plan9port
# is amd64's, and arm's binaries run under qemu-arm ($run)
test $# -gt 0 || set -- $(cd "$repo/test/unit/tu" && ls)
case $arch in
amd64)	systems='goken linux'; bins='obj.goken/6 obj.linux/o' ;;
*)	systems=goken; bins=obj.goken/$O ;;
esac
fail=0
for t
do
	src=$repo/test/unit/tu/$t
	d=$out/tu/$t
	mkdir -p "$d/ir" || exit
	: >"$d/units.new"
	for f in "$src"/*.cpp
	do
		n=$(basename "${f%.cpp}")
		if ! clang++-17 $cxxflags -c -emit-llvm "$f" -o "$d/ir/$n.bc.new"
		then
			fail=1
			continue 2
		fi
		cmp -s "$d/ir/$n.bc.new" "$d/ir/$n.bc" || mv "$d/ir/$n.bc.new" "$d/ir/$n.bc"
		rm -f "$d/ir/$n.bc.new"
		echo "$n $d/ir/$n.bc" >>"$d/units.new"
	done
	cmp -s "$d/units.new" "$d/units.list" || mv "$d/units.new" "$d/units.list"
	rm -f "$d/units.new"
	if ! sys=$systems "$repo/tr/build.sh" "$d/units.list" "$d" "$t" >"$d/build.log" 2>&1
	then
		echo "$t: BUILD FAILED"
		tail -5 "$d/build.log"
		fail=1
		continue
	fi
	for b in $bins
	do
		timeout 120 $run "$d/$b.$t" >"$d/out" 2>&1
		if cmp -s "$d/out" "$src/expected"
		then
			echo "$t ($b.$t): PASS"
		else
			echo "$t ($b.$t): DIFFERENT"
			diff "$src/expected" "$d/out" | sed 10q
			fail=1
		fi
	done
done
exit $fail
