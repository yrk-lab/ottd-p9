#!/bin/bash
# setupvm: make p9vm's instance for a system's VM (ottdf, ottdl), this repository on /n/ottd
# usage: bin/setupvm.sh 9front|9legacy

# Run once, and again after p9vm changes: nothing is kept in the
# instance, so the old one is removed first.  The roots come first
# (BUILDING.md): 9front's $nine/root (setup9front.sh), 9legacy's
# work/9legacy/root.  The instance is written here, not by p9vm's run
# on its first boot: its termrc and port forwards are this
# repository's.  run9front.sh and run9legacy.sh still name sys= and
# vols= on run's command line.
. "$(dirname "$0")/defs.sh"
p9vm=${p9vm:-${HOME?}/p9vm}
# sys name root vmsh vmfs game args: the instance's rc on host port
# vmsh, exportfs on vmfs, OpenTTD's port 3979 on game, args for its
# boot line
case ${1-} in
9front)
	set -- 9front ottdf "$nine/root" 17019 17564 13979 \
		'vgasize=1024x768x32 monitor=vesa mouseport=ps2intellimouse'
	;;
9legacy)
	set -- 9legacy ottdl "$repo/work/9legacy/root" 17020 17565 13980 \
		'monitor=vesa vgasize=1024x768x32 mouseport=ps2'
	;;
*)
	echo 'usage: bin/setupvm.sh 9front|9legacy' >&2
	exit 2
	;;
esac
export root=$3
c=$root/cfg/$2
test -d "$root/rc" || fatal "no root $root (BUILDING.md)"
test -f "$p9vm/lib/$1" || fatal "no p9vm in $p9vm"
if test -d "$c"
then
	"$p9vm/bin/del" "$2" || exit
fi

# vm as p9vm's run writes it, with the system's kernel, network device
# and boot line (lib/$sys), and the environment winning
mkvm()
(
	. "$p9vm/lib/$1" || exit
	cat <<END
# instance $2, made by ottd-p9's bin/setupvm.sh: the environment wins
mem=\${mem:-4G}
cpus=\${cpus:-2}
kernel=\${kernel:-$kernel}
qemu=\${qemu:-}
nic=\${nic:-$nic}
rootfs=\${rootfs:-$rootfs}
args=\${args:-'${args:+$args }$7'}
vmsh=\${vmsh:-$4}
fwd=hostfwd=tcp:127.0.0.1:$6-:3979,hostfwd=udp:127.0.0.1:$6-:3979,hostfwd=tcp:127.0.0.1:$5-:17564
vols=\${vols-'ottd=$repo'}
END
)

# setup: the root's passwd for u9fs.  Before the script, termrc gets
# the screen (9front's screenrc: termrc's comes after), the sound card
# if QEMU has one, exportfs for vmfs
{
	"$p9vm/bin/setup" "$1" >/dev/null &&
	mkdir -p "$c" &&
	mkvm "$@" >"$c/vm" &&
	{
		cat "$p9vm/lib/ns" &&
		echo 'bind /mnt/host/ottd /n/ottd'
	} >"$c/ns" &&
	sed '/^if(! ~ $"script/i\
if(test -x /rc/bin/screenrc)\
	screenrc\
bind -a '"'#A'"' /dev >[2]/dev/null\
aux/listen1 -t tcp!*!17564 /bin/exportfs -s \&\
' "$p9vm/lib/termrc" >"$c/termrc" &&
	grep -q exportfs "$c/termrc"
} || fatal "cannot make $c"
echo "$c"
