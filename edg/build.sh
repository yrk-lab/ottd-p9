#!/bin/bash
# build: translate OpenTTD with EDG's cpfe for the Plan 9 build (cxx=edg)
# usage: edg/build.sh

# After bin/setupedg.sh and tr/bitcode.sh (whose compile_commands.json
# gives the units and their flags): the game, EDG's runtime, libc++,
# zlib and liblzma to C (translate.py, into work/edg/out/amd64), the
# template instances no unit defines given to one each (prelink.py),
# the unit lists (stage.py).  test/vm/run9front.sh with cxx=edg
# compiles and tests it on 9front.  Every unit is translated again each
# run, about 8 minutes on 16 processors; $NPROC jobs at a time.
. "$(dirname "$0")/../bin/defs.sh"
[ "$arch" = amd64 ] || fatal 'cxx=edg is amd64 only'
test -x "$work/edgcpp/build/plan9/bin/cpfe" || fatal 'no cpfe: run bin/setupedg.sh'
test -f "$work/build-p9/compile_commands.json" || fatal 'no work/build-p9: run tr/bitcode.sh'
export objtype=amd64
j=${NPROC:-$(nproc)}
e=$repo/edg
out=$work/edg/out/amd64

# the instances prelink.py gave out last time may be another unit's now
{
	mkdir -p "$out" &&
	find "$out" -name '*.ext' -exec rm -f {} +
} || exit
bad=
for k in '' -rt -lib -c
do
	s=$(python3 -I "$e/translate.py" -j "$j" $k | tail -1)
	echo "translate $k: $s"
	case $s in
	*' 0 failed')
		;;
	*)
		bad=1
		;;
	esac
done
test -z "$bad" || fatal "units failed: their logs are beside them in $out"
s=$(python3 -I "$e/prelink.py" -j "$j" | tail -1)
echo "prelink: $s"
case $s in
*' 0 still undefined')
	;;
*)
	fatal 'instances still undefined'
	;;
esac
python3 -I "$e/stage.py"
