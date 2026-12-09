#!/bin/bash
# run5e [script]
#	Boot the amd64 9front diskless under QEMU, as
#	../phase2/run9front.sh does (root: the 9front tree, $nine/root,
#	by u9fs; this repository by a second u9fs, on /n/ottd), run an rc
#	script of the repository (default arm/tests.rc: phase 0's tests
#	for arm under 5e) and power off.  The script's output is
#	work/results.txt, the console's work/console.log.  First, on the
#	host: arch=arm ../phase0/tu/test.sh and tu/one.sh, which leave
#	the trees (../phase0/out/arm), and run_phase0.sh's ref.out.
#	The 9front tree is written only in rc/bin/termrc.local, as by
#	the other runs: one run at a time.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(realpath "$here/..")
out= work=
. "$repo/phase0/common.sh"
root=$nine/root
w=$here/work
script=${1:-arm/tests.rc}
[ -x "$nine/u9fs" ] && [ -f "$nine/9pc64" ] && [ -d "$root/rc" ] ||
	fatal "no 9front in $nine: run ../phase0/plan9/setup_9front.sh"
[ -f "$repo/$script" ] || fatal "no $script in the repository"
pgrep -f "qemu-system.*$nine/9pc64" >/dev/null && fatal "a VM on $nine is running"

# FreeType for 9front builds in a copy of the tree, sources only, as
# for amd64 (run9front.sh); ftsrc names another checkout's
ftsrc=${ftsrc:-$repo/phase1/work/freetype}
[ -d "$ftsrc" ] || fatal "no FreeType in $ftsrc: ../phase1/setup.sh"
mkdir -p "$repo/phase1/work"
rsync -a --exclude .git --exclude '*.[5678]' --exclude '*.a[5678]' --exclude p9ftopt.h \
	"$ftsrc/" "$repo/phase1/work/freetype9f/"

mkdir -p "$w"
rm -f "$w/results.txt"
cat >"$root/rc/bin/termrc.local" <<'RC'
#!/bin/rc
# termrc.local for arm/run5e.sh: on a boot with p9test=arm5e, mount
# the repository, run the script, power off.
if(~ $p9test arm5e){
	if(! grep -s '^127\.0\.0\.1 ' /net/ipselftab)
		ip/ipconfig -P loopback /dev/null 127.1
	srv -nc tcp!10.0.2.100!565 ottd /n/ottdfs
	bind /n/ottdfs/ottd /n/ottd
	objtype=amd64 NPROC=2 rc /n/ottd/SCRIPT >/n/ottd/arm/work/results.txt >[2=1]
	cat /n/ottd/arm/work/results.txt
	echo reboot >/dev/reboot
}
RC
sed -i "s|SCRIPT|$script|" "$root/rc/bin/termrc.local"

accel=
wrap=
if [ -w /dev/kvm ]; then
	accel="-enable-kvm -cpu host"
elif id -nG "$(id -un)" | grep -qw kvm && sudo -n true 2>/dev/null; then
	accel="-enable-kvm -cpu host"
	wrap="sudo -n setpriv --reuid=$(id -u) --regid=$(id -g) --init-groups"
fi
fs=10.0.2.100
u9fs="unshare -r $nine/u9fs -a none -u $(id -un) $root"
# the repository bind-mounted on ottd in a tree with an etc/passwd for
# u9fs (run9front.sh)
rr=$w/9fsroot
mkdir -p "$rr/etc" "$rr/ottd"
cp "$root/etc/passwd" "$root/etc/group" "$rr/etc/"
printf '#!/bin/sh\nmount --bind %s %s/ottd && exec %s/u9fs -a none -u %s %s\n' \
	"$repo" "$rr" "$nine" "$(id -un)" "$rr" >"$w/u9repo"
chmod +x "$w/u9repo"
u9repo="unshare -rm $w/u9repo"
$wrap timeout ${timeout:-7200} qemu-system-x86_64 $accel -m 2G -smp 2 -nographic -no-reboot \
	-kernel "$nine/9pc64" \
	-append "nobootprompt=tcp fs=$fs auth=$fs console=0 b115200 user=glenda p9test=arm5e" \
	-netdev "user,id=net0,guestfwd=tcp:$fs:564-cmd:$u9fs,guestfwd=tcp:$fs:565-cmd:$u9repo" \
	-device e1000,netdev=net0 >"$w/console.log" 2>&1
[ -f "$w/results.txt" ] || fatal "no results; console log in $w/console.log"
cat "$w/results.txt"
grep -q 'DIFFERENT\|FAILED\|no tree' "$w/results.txt" && exit 1
exit 0
