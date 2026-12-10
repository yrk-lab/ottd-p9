#!/bin/bash
# setupvm: make p9vm's instance for a system's VM (ottdf, ottdl), this repository on /n/ottd
# usage: bin/setupvm.sh 9front|9legacy
. "$(dirname "$0")/defs.sh"

# Run once, and again after p9vm changes: nothing is kept in the
# instance, so the old one is removed first.  The roots come first
# (BUILDING.md): 9front's $nine/root (setup9front.sh), 9legacy's
# work/9legacy/root.  repo= makes it for another checkout
p9vm=${p9vm:-${HOME?}/p9vm}
# sys name root vmsh vmfs game args: the instance's rc on host port
# vmsh, exportfs on vmfs, OpenTTD's port 3979 on game, args for its
# boot line
case ${1:-} in
9front)	set -- 9front ottdf "$nine/root" 17019 17564 13979 'vgasize=1024x768x32 monitor=vesa mouseport=ps2intellimouse' ;;
9legacy)	set -- 9legacy ottdl "$repo/work/9legacy/root" 17020 17565 13980 'monitor=vesa vgasize=1024x768x32 mouseport=ps2' ;;
*)	echo 'usage: setupvm.sh 9front|9legacy' >&2; exit 2 ;;
esac
export root=$3
c=$root/cfg/$2
test -d "$root/rc" || fatal "no root $root (BUILDING.md)"
if test -d "$c"
then
	"$p9vm/bin/del" "$2" || exit
fi
# setup: the root's passwd for u9fs, its mount point /mnt/host.  Before
# the script, termrc gets the screen (9front's screenrc: termrc's comes
# after), the sound card if QEMU has one, exportfs for vmfs
"$p9vm/bin/setup" "$1" >/dev/null &&
	"$p9vm/bin/new" -s "$1" "$2" ottd="$repo" >/dev/null &&
	sed -i "s/^mem=.*/mem=\${mem:-4G}/
		s/^vmsh=.*/vmsh=$4/
		s/^args='\(.*\)'/args='\1 $7'/
		s/^args=' /args='/
		s/^fwd=.*/fwd=hostfwd=tcp:127.0.0.1:$6-:3979,hostfwd=udp:127.0.0.1:$6-:3979,hostfwd=tcp:127.0.0.1:$5-:17564/" "$c/vm" &&
	echo 'bind /mnt/host/ottd /n/ottd' >>"$c/ns" &&
	sed -i '/^if(! ~ $"script/i\
if(test -x /rc/bin/screenrc)\
	screenrc\
bind -a '"'#A'"' /dev >[2]/dev/null\
aux/listen1 -t tcp!*!17564 /bin/exportfs -s \&\
' "$c/termrc" &&
	echo "$c"
