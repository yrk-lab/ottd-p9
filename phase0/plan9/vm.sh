# Shared by ../../phase2/run9front.sh and ../../phase5/run9legacy.sh;
# sourced, not run.  The VM is an instance of p9vm ($p9vm, default
# ~/p9vm: github.com/yrk-lab/p9vm), made by setup_vm.sh: this
# repository ($repo) is its host dir ottd, on /n/ottd.

p9vm=${p9vm:-$HOME/p9vm}

# vm sys name root: instance name of root ($root, exported for p9vm),
# its host dir the checkout running it ($repo).  vmout is its p9vm
# output directory: the console, the QEMU monitor.
vm()
{
	export root=$3
	vmout=$p9vm/work/$2
	[ -f "$root/cfg/$2/vm" ] || { echo "no VM $2: run phase0/plan9/setup_vm.sh $1" >&2; exit 1; }
	sed -i "s|^host=.*|host='ottd=$repo'|" "$root/cfg/$2/vm"
}

# the variables on the boot line, for build.rc: each of the names set
# here, a list's spaces as commas (build.rc splits them)
vars()
{
	local v
	for v; do
		[ -n "${!v:-}" ] && echo "$v=${!v// /,}"
	done
}

# the QEMU monitor: mon command...
mon()
{
	echo "$*" | socat - "UNIX-CONNECT:$vmout/mon" >/dev/null 2>&1
}

# the mouse, relative, by steps of at most 10: move dx dy
move()
{
	local dx=$1 dy=$2 sx sy
	while [ $dx -ne 0 ] || [ $dy -ne 0 ]; do
		sx=$(( dx > 10 ? 10 : (dx < -10 ? -10 : dx) ))
		sy=$(( dy > 10 ? 10 : (dy < -10 ? -10 : dy) ))
		mon mouse_move $sx $sy
		dx=$((dx - sx))
		dy=$((dy - sy))
	done
}

# play input ready: the script $guiinput, "seconds command" lines timed
# from when file ready is there (the draw shim's window is up): "at x
# y" moves the mouse to x y (PS/2 is relative: to the corner first,
# then in small steps), "click" clicks, anything else goes to the
# monitor (sendkey right 2000)
play()
{
	local start now t cmd
	while kill -0 $qemu 2>/dev/null && [ ! -f "$1" ]; do
		sleep 1
	done
	start=$(date +%s.%N)
	while read -r t cmd; do
		case $t in ''|'#'*) continue ;; esac
		now=$(date +%s.%N)
		sleep "$(echo "$start + $t - $now" | bc | sed 's/^-.*/0/')"
		echo "$t: $cmd"
		set -- $cmd
		case $1 in
		at)
			move -2000 -2000
			move $2 $3
			;;
		click)
			mon mouse_button 1
			sleep 0.2
			mon mouse_button 0
			;;
		*)
			mon "$cmd"
			;;
		esac
	done <"$guiinput"
}

# join ded port dir: once the dedicated server says it is up (ded/ready),
# the stock Linux build joins it on host port port for $clienttime
# seconds (default 60), in dir; then ded/done.  client is its log.
join()
{
	client=
	while kill -0 $qemu 2>/dev/null && [ ! -f "$1/ready" ]; do
		sleep 5
	done
	[ -f "$1/ready" ] || return
	local c=$3 p1=$repo/phase1/work
	rm -rf "$c"
	mkdir -p "$c/data/openttd" "$c/config"
	ln -s "$p1/data/openttd/baseset" "$c/data/openttd/baseset"
	printf '[misc]\nsavegame_format = none\nprefer_sprite_font = true\n[gui]\nautosave = off\n[network]\nclient_name = host\n' \
		>"$c/openttd.cfg"
	XDG_DATA_HOME=$c/data XDG_CONFIG_HOME=$c/config timeout ${clienttime:-60} \
		"$p1/build-ref/openttd" -n 127.0.0.1:$2 -x -c "$c/openttd.cfg" \
		-v null:ticks=1000000000 -s null -m null -d net=${netdebug:-3} >"$c/log" 2>&1
	client=$c/log
	touch "$1/done"
}

# ded: the dedicated server's verdict, from its log and the client's
ded()
{
	local srv=$1
	if [ -n "$client" ] && grep -q 'has joined the game' "$srv" && grep -q 'has started a new company' "$srv" &&
		! grep -qi 'desync' "$srv" "$client" && ! grep -q 'is dropped\|made an error' "$srv"; then
		echo "client joined, stayed, no desync: PASS"
	else
		echo "dedicated server: FAILED"
		[ -f "$srv" ] && tail -10 "$srv"
		[ -n "$client" ] && tail -10 "$client"
		return 1
	fi
}

# stops results: build.rc's stop: each program quit on the interrupt and
# left no process behind (issue #21)
stops()
{
	if grep -E 'killed by the interrupt|left behind|did not quit' "$1"; then
		return 1
	fi
	echo "quit on interrupt, nothing left behind: PASS"
}

# gate saves sys: the gate's saves in saves, normalized, against the
# reference build's (../../phase1/gate.sh): its output is
# phase1/out/sys
gate()
{
	local o=$repo/phase1/out/$2 s
	rm -rf "${o:?}"
	mkdir -p "$o"
	for s in world regression; do
		[ -f "$1/$s.sav" ] &&
			python3 "$repo/phase1/savenorm.py" "$1/$s.sav" "$o/$s.sav"
	done
	# the reference is the native amd64 build's for either arch
	arch=amd64 out=$repo/phase1/out "$repo/phase1/gate.sh" cmp ref $2
}
