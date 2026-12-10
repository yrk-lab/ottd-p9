#!/bin/bash
# Play the gate on a Plan 9 ARM machine (pi.rc) and compare its saves with the native build's.
# usage: cpu=machine pi.sh [ticks [sys]]
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$here/..")
ticks=${1:-1000}
sys=${2:-9legacy}	# the build: obj.$sys
cpu=${cpu?cpu=machine: the Plan 9 ARM machine}
auth=${auth:-$cpu}
user=${user:-glenda}
drawterm=${drawterm:-${HOME?}/drawterm/drawterm}
# the game's data: the main checkout's phase1/work
main=$(realpath "${main:-${HOME?}/ottd-p9}")
# a directory on the machine to copy the data to, so that the timed
# runs read nothing through drawterm (pi.rc)
pidata=${pidata:-}
# the native saves at as many ticks (a directory of world.sav and regression.sav)
ref=${ref:-}
if test -z "$ref" && [ "$ticks" = 1000 ]; then ref=$repo/phase1/out/arm/ref1k; fi
back=$here/work/pi/gate.$ticks
rm -rf "$back"
mkdir -p "$back" || exit

# the cpu server hangs up on a long command: the variables go in a file
# next to pi.rc, which reads it
cat >"$here/work/pi/env" <<EOF
ticks=$ticks
sys=$sys
r=/mnt/term$repo
data=/mnt/term$main/phase1/work
pidata=$pidata
EOF
# -O: the old cpu protocol, which 9legacy serves; -G: no graphics, the
# key from plan9port's factotum
(
	cd / &&
	timeout "${limit:-7200}" "$drawterm" \
		-O \
		-G \
		-h "$cpu" \
		-a "$auth" \
		-u "$user" \
		-c "rc /mnt/term$here/pi.rc" \
		</dev/null
)
st=$?
if test -z "$ref"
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
	# the saves' random session ids blanked
	if ! {
		python3 "$repo/phase1/savenorm.py" "$back/$s.sav" "$back/$s.norm" &&
		python3 "$repo/phase1/savenorm.py" "$ref/$s.sav" "$back/$s.ref.norm"
	}
	then
		st=1
		continue
	fi
	if cmp -s "$back/$s.norm" "$back/$s.ref.norm"
	then
		echo "$s: same as native"
	else
		echo "$s: DIFFERENT from native"
		st=1
	fi
done
exit $st
