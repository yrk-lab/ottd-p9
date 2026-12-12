#!/bin/bash
# buildtu: build the translated OpenTTD unit by unit into work/tu (work/$arch/tu)
# usage: [arch=386|arm] [sys="goken linux"] tr/buildtu.sh
out= work=
. "$(dirname "$0")/../bin/defs.sh"

# From translate.sh's units (work/tr/ir/units.txt, in link order),
# each named after its path, flat (script/api/script_map.cpp is
# script_api_script_map).  Only what changed is translated and
# compiled again.  The goken build is obj.goken/6.openttd; sys adds
# Linux's, obj.linux/o.openttd (test/p9p/run.sh's); 9front and 9legacy
# build the same tree with mk SYS=...
case $arch in
amd64)
	ir=$work/tr/ir
	d=$work/tu
	bc=$work/build-p9
	;;
*)
	ir=$work/$arch/tr/ir
	d=$work/$arch/tu
	bc=$work/$arch/build-p9
	;;
esac
# units.txt names the IR by its real path: work/tr may be a link
ir=$(realpath "$ir" 2>/dev/null || echo "$ir")
test -f "$ir/units.txt" || fatal "no $ir/units.txt: run tr/translate.sh"
mkdir -p "$d" || exit
sed "s|^$ir/||" "$ir/units.txt" |
	while read -r p
	do
		n=$(echo "${p%.bc}" | sed 's/\.cpp$//; s/\.c$//; s|/|_|g; s/[^A-Za-z0-9_]/_/g')
		echo "$n $ir/$p"
	done >"$d/program.new"
cmp -s "$d/program.new" "$d/program" || mv "$d/program.new" "$d/program"
rm -f "$d/program.new"

"$repo/tr/build.sh" "$d/program" "$d" openttd || exit
# the data directories next to the binaries, as for the Linux builds,
# from the architecture's bitcode build (bitcode.sh)
for o in "$d"/obj.goken "$d"/obj.linux
do
	test -d "$o" || continue
	for x in lang ai game baseset media bin
	do
		ln -sfn "$bc/$x" "$o/$x"
	done
done
