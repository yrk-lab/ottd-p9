#!/bin/bash
# unit: translate one unit's IR to C, if it is newer than the C
# usage: tr/unit.sh ir/name.ll dir (cxx9 and llvm in the environment)
c=$2/$(basename "$1" .ll).c
if [ "$c" -nt "$1" ] && [ "$c" -nt "$cxx9/cbe/ll2c" ]
then
	exit
fi
"$cxx9/cbe/ll2c" "$1" "$2" 2>"$c.log" || {
	echo "FAIL $1: $c.log"
	exit 1
}
rm -f "$c.log"
