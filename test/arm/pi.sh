#!/bin/bash
# pi: play the gate on a Plan 9 ARM machine and compare with native
# usage: cpu=machine test/arm/pi.sh [ticks [sys]]

# pi.rc runs on $cpu (auth server $auth, default the same; user $user,
# default glenda) through drawterm ($drawterm; -O, the old cpu
# protocol, at most $limit seconds) with no graphics: the key is
# factotum's (plan9port's, in $NAMESPACE).  It plays the gate for ticks
# (default 1000) with the build obj.sys (default 9legacy); the saves,
# normalized (../gate/savenorm.py), are compared with the native
# build's at as many ticks: work/gate/arm/ref1k for 1000, else $ref (a
# directory of world.sav and regression.sav).  The game's data is
# $data, default the work of $main (default ~/ottd-p9); with $pidata,
# a directory on the machine, pi.rc copies it there once and plays
# from there, so the timed runs read nothing through drawterm.
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
ticks=${1:-1000}
sys=${2:-9legacy}
cpu=${cpu?cpu=machine: the Plan 9 ARM machine}
auth=${auth:-$cpu}
user=${user:-glenda}
drawterm=${drawterm:-${HOME?}/drawterm/drawterm}
main=$(realpath "${main:-${HOME?}/ottd-p9}")
data=${data:-$main/work}
pidata=${pidata-}
if ! test -n "${ref-}" && [ "$ticks" = 1000 ]
then
	ref=$repo/work/gate/arm/ref1k
fi
back=$repo/work/armrun/pi/gate.$ticks
{
	rm -rf "$back" &&
	mkdir -p "$back"
} || exit

# the cpu server hangs up on a long command: the variables go in a
# file next to pi.rc, which reads it
cat >"$repo/work/armrun/pi/env" <<END || exit
ticks=$ticks
sys=$sys
r=/mnt/term$repo
data=/mnt/term$data
pidata=$pidata
END
(cd / && timeout "${limit:-7200}" "$drawterm" -O -G -h "$cpu" -a "$auth" \
	-u "$user" -c "rc /mnt/term$here/pi.rc" </dev/null)
st=$?
if ! test -n "${ref-}"
then
	echo "pi: no native saves at $ticks ticks to compare with"
	exit $st
fi
for s in world regression
do
	if ! test -f "$back/$s.sav"
	then
		echo "$s: no save"
		st=1
		continue
	fi
	{
		python3 "$repo/test/gate/savenorm.py" "$back/$s.sav" "$back/$s.norm" &&
		python3 "$repo/test/gate/savenorm.py" "$ref/$s.sav" "$back/$s.ref.norm"
	} || st=1
	if cmp -s "$back/$s.norm" "$back/$s.ref.norm"
	then
		echo "$s: same as native"
	else
		echo "$s: DIFFERENT from native"
		st=1
	fi
done
exit $st
