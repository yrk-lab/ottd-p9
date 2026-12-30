# vmdefs: the p9vm instance and its checks, shared by run9front.sh and run9legacy.sh
# usage: . test/vm/vmdefs.sh

# The VM is an instance of p9vm ($p9vm, default ~/p9vm:
# github.com/yrk-lab/p9vm), made by bin/setupvm.sh: this repository
# ($repo) is its host dir ottd, on /n/ottd.
p9vm=${p9vm:-${HOME?}/p9vm}

# vm sys name root: instance name of root ($root, exported for p9vm).
# Its host dir, the checkout running it ($repo), and its system are
# named on run's command line (vols=, sys=): vmrun.  vmout is its p9vm
# output directory: the console, the QEMU monitor.
vm()
{
	export root=$3
	vmsys=$1
	vmname=$2
	vmout=$p9vm/work/$2
	test -f "$root/cfg/$2/vm" || fatal "no VM $2: run bin/setupvm.sh $1"
}

# vmrun script [var=value...]: p9vm's run of the instance vm named
vmrun()
{
	sys=$vmsys vols="ottd=$repo" "$p9vm/bin/run" "$vmname" "$@"
}

# freetype sys: FreeType's sources for plan9/mkfile, in a copy a system:
# their objects are its compiler's
freetype()
{
	local d=$repo/work/freetype.$1
	test -f "$d/mkfile" || {
		mkdir -p "$d" &&
		tar -c -C "$repo/work/freetype" --exclude .git . | tar -x -C "$d"
	}
}

# the variables on the boot line, for build.rc: each of the names set
# here, a list's spaces as commas (build.rc splits them)
vars()
{
	local v
	for v
	do
		if test -n "${!v-}"
		then
			echo "$v=${!v// /,}"
		fi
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
	while [ $dx -ne 0 ] || [ $dy -ne 0 ]
	do
		sx=$((dx > 10 ? 10 : (dx < -10 ? -10 : dx)))
		sy=$((dy > 10 ? 10 : (dy < -10 ? -10 : dy)))
		mon mouse_move $sx $sy
		dx=$((dx - sx))
		dy=$((dy - sy))
	done
}

# play ready: the script $guiinput, "seconds command" lines timed from
# when file ready is there (the draw shim's window is up): "at x y"
# moves the mouse to x y (PS/2 is relative: to the corner first, then
# in small steps), "click" clicks, anything else goes to the monitor
# (sendkey right 2000)
play()
{
	local start now t cmd
	while kill -0 $qemu 2>/dev/null && ! test -f "$1"
	do
		sleep 1
	done
	start=$(date +%s.%N)
	while read -r t cmd
	do
		case $t in
		''|'#'*)
			continue
			;;
		esac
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
	local c=$3 w=$repo/work
	client=
	while kill -0 $qemu 2>/dev/null && ! test -f "$1/ready"
	do
		sleep 5
	done
	test -f "$1/ready" || return
	{
		rm -rf "$c" &&
		mkdir -p "$c/data/openttd" "$c/config" &&
		ln -s "$w/data/openttd/baseset" "$c/data/openttd/baseset" &&
		printf '[misc]\nsavegame_format = none\nprefer_sprite_font = true\n[gui]\nautosave = off\n[network]\nclient_name = host\n' \
			>"$c/openttd.cfg"
	} || return
	XDG_DATA_HOME=$c/data \
	XDG_CONFIG_HOME=$c/config \
		timeout ${clienttime:-60} "$w/build-ref/openttd" \
		-n 127.0.0.1:$2 \
		-x \
		-c "$c/openttd.cfg" \
		-v null:ticks=1000000000 \
		-s null \
		-m null \
		-d net=${netdebug:-3} \
		>"$c/log" 2>&1
	client=$c/log
	touch "$1/done"
}

# ded log: the dedicated server's verdict, from its log and the client's
ded()
{
	local srv=$1
	if test -n "$client" &&
	  grep -q 'has joined the game' "$srv" &&
	  grep -q 'has started a new company' "$srv" &&
	  ! grep -qi 'desync' "$srv" "$client" &&
	  ! grep -q 'is dropped\|made an error' "$srv"
	then
		echo 'client joined, stayed, no desync: PASS'
		return
	fi
	echo 'dedicated server: FAILED'
	if test -f "$srv"
	then
		tail -10 "$srv"
	fi
	if test -n "$client"
	then
		tail -10 "$client"
	fi
	return 1
}

# stops results: build.rc's stop: each program quit on the interrupt and
# left no process behind (issue #21)
stops()
{
	if grep -E 'killed by the interrupt|left behind|did not quit' "$1"
	then
		return 1
	fi
	if ! grep -q 'quit on interrupt' "$1"
	then
		echo 'no program was stopped: FAILED'
		return 1
	fi
	echo 'quit on interrupt, nothing left behind: PASS'
}

# fonts results: fttest.rc's verdict, that FreeType loads the game's fonts
fonts()
{
	if grep -q '^fonts: PASS$' "$1"
	then
		echo 'fonts load: PASS'
		return
	fi
	echo 'fonts load: FAILED'
	return 1
}

# gate saves sys: the gate's saves in saves, normalized, against the
# reference build's (../gate/gate.sh); its output is work/gate/sys.
gate()
{
	local o=$repo/work/gate/$2 s
	{
		rm -rf "${o:?}" &&
		mkdir -p "$o"
	} || return
	for s in world regression
	do
		if test -f "$1/$s.sav"
		then
			python3 "$repo/test/gate/savenorm.py" "$1/$s.sav" "$o/$s.sav" || return
		fi
	done
	out=$repo/work/gate "$repo/test/gate/gate.sh" cmp ref $2
}
