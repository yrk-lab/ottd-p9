#!/bin/bash
# setup_vm.sh 9front|9legacy
#	Make the system's VM for ../../phase2/run9front.sh or
#	../../phase5/run9legacy.sh: instance ottdf or ottdl of p9vm
#	($p9vm, default ~/p9vm: github.com/yrk-lab/p9vm), in the
#	system's root, with this repository its host dir ottd, on
#	/n/ottd.  Run it once, and again after p9vm changes: the old
#	instance is removed first (p9vm's del), as nothing is kept in it.
#	The roots, made first (../../BUILDING.md): 9front's is $nine/root
#	(setup_9front.sh), 9legacy's phase5/work/root.  repo= makes the
#	instance for another checkout.
set -uo pipefail
. "$(dirname "$0")/../common.sh"
p9vm=${p9vm:-$HOME/p9vm}
repo=${repo:-$(cd "$top/.." && pwd)}

# sys name root vmsh vmfs game args: the instance's rc on host port
# vmsh, exportfs on vmfs, OpenTTD's port 3979 on game, args for its
# boot line
case ${1:-} in
9front)	set -- 9front ottdf "$nine/root" 17019 17564 13979 'vgasize=1024x768x32 monitor=vesa mouseport=ps2intellimouse' ;;
9legacy)	set -- 9legacy ottdl "$repo/phase5/work/root" 17020 17565 13980 'monitor=vesa vgasize=1024x768x32 mouseport=ps2' ;;
*)	echo "usage: setup_vm.sh 9front|9legacy" >&2; exit 2 ;;
esac
export root=$3
c=$root/cfg/$2
[ -d "$root/rc" ] || { echo "setup_vm.sh: no root $root (../../BUILDING.md)" >&2; exit 1; }

if [ -d "$c" ]; then "$p9vm/bin/del" $2 || exit 1; fi
# the root's passwd for u9fs, its mount point /mnt/host
"$p9vm/bin/setup" $1 >/dev/null || exit 1
"$p9vm/bin/new" -s $1 $2 ottd="$repo" >/dev/null || exit 1
sed -i "s/^mem=.*/mem=\${mem:-4G}/
	s/^vmsh=.*/vmsh=$4/
	s/^args='\(.*\)'/args='\1 $7'/
	s/^args=' /args='/
	s/^fwd=.*/fwd=hostfwd=tcp:127.0.0.1:$6-:3979,hostfwd=udp:127.0.0.1:$6-:3979,hostfwd=tcp:127.0.0.1:$5-:17564/" "$c/vm"
echo 'bind /mnt/host/ottd /n/ottd' >>"$c/ns"
# before the script: the screen (9front's screenrc: termrc's is
# after), the sound card if QEMU has one, exportfs for vmfs
sed -i '/^if(! ~ $"script/i\
if(test -x /rc/bin/screenrc)\
	screenrc\
bind -a '"'#A'"' /dev >[2]/dev/null\
aux/listen1 -t tcp!*!17564 /bin/exportfs -s \&\
' "$c/termrc"
echo "$c"
