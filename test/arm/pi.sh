#!/bin/bash
# pi [ticks [sys]]
#	pi.rc on a Plan 9 ARM machine ($cpu, which must be set; its auth
#	server $auth, default the same; user $user, default glenda),
#	through drawterm ($drawterm, default ~/drawterm/drawterm; -O, the old
#	cpu protocol, at most $limit seconds, default 7200) with
#	no graphics: the key is factotum's (plan9port's, in $NAMESPACE).
#	Plays the gate for ticks (default 1000) with the build obj.sys
#	(default 9legacy) and compares the saves, normalized
#	(../gate/savenorm.py), with the native build's at as many ticks:
#	../../work/gate/arm/ref1k for 1000, else $ref (a directory of
#	world.sav and regression.sav).  The game's data is $main's
#	(default ~/ottd-p9) work.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$here/../..")
ticks=${1:-1000}
sys=${2:-9legacy}
cpu=${cpu:?cpu=machine: the Plan 9 ARM machine}
auth=${auth:-$cpu}
user=${user:-glenda}
drawterm=${drawterm:-$HOME/drawterm/drawterm}
main=$(realpath "${main:-$HOME/ottd-p9}")
ref=${ref:-}
[ -n "$ref" ] || { [ "$ticks" = 1000 ] && ref=$repo/work/gate/arm/ref1k; }
back=$repo/work/armrun/pi/gate.$ticks
rm -rf "$back"
mkdir -p "$back"

# the command short (the cpu server hangs up on a long one): the
# variables in a file next to pi.rc, which reads it
cat >"$repo/work/armrun/pi/env" <<EOF
ticks=$ticks
sys=$sys
r=/mnt/term$repo
data=/mnt/term$main/work
EOF
(cd / && timeout "${limit:-7200}" "$drawterm" -O -G -h "$cpu" -a "$auth" -u "$user" -c "rc /mnt/term$here/pi.rc" </dev/null)
st=$?
[ -n "$ref" ] || { echo "pi: no native saves at $ticks ticks to compare with"; exit $st; }
for s in world regression; do
	if [ ! -f "$back/$s.sav" ]; then
		echo "$s: no save"; st=1; continue
	fi
	python3 "$repo/test/gate/savenorm.py" "$back/$s.sav" "$back/$s.norm" &&
	python3 "$repo/test/gate/savenorm.py" "$ref/$s.sav" "$back/$s.ref.norm" &&
	if cmp -s "$back/$s.norm" "$back/$s.ref.norm"; then
		echo "$s: same as native"
	else
		echo "$s: DIFFERENT from native"; st=1
	fi
done
exit $st
