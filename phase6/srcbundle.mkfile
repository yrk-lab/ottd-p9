# Build OpenTTD from its generated C, and install it (README.Plan9).
#	mk		build for $objtype (amd64, 386 or arm): FreeType
#			(freetype), then the game (tu, with the system's
#			configuration, the generated C in tu/$objtype),
#			$O.openttd here, next to its data
#	mk install	for yourself: $home/bin/$objtype/openttd, the data
#			in $home/lib/openttd
#	mk BIN=/$objtype/bin install
#			for everyone (as the host owner): the data in
#			/sys/lib/openttd
#	mk uninstall	the same, the other way
#	mk clean	the objects, of every architecture
# SYS is 9front where libc has atomic(2), else 9legacy; mk SYS=... to
# say which.  objtype=386 mk builds for 386 elsewhere too, objtype=arm
# mk for arm (5l's VFP floating point, -f, is arm's mkarch's).

</$objtype/mkfile

SYS=`{grep -s acasl /sys/include/libc.h && echo 9front || echo 9legacy}
BIN=$home/bin/$objtype
DATA=lang ai game media bin baseset

all:V:	$O.openttd

$O.openttd:V:
	test -d tu/$objtype || {echo 'no generated C for '$objtype >[1=2]; exit noarch}
	@{cd freetype && mk}
	mkdir -p tu/obj.$SYS
	@{cd tu && mk 'SYS='$SYS}
	cp tu/obj.$SYS/$O.openttd $O.openttd

install:V:	$O.openttd
	lib=/sys/lib/openttd
	if(~ $BIN $home/bin/$objtype)
		lib=$home/lib/openttd
	mkdir -p $BIN
	cp $O.openttd $BIN/openttd
	for(d in $DATA){
		mkdir -p $lib/$d
		dircp $d $lib/$d
	}

uninstall:V:
	lib=/sys/lib/openttd
	if(~ $BIN $home/bin/$objtype)
		lib=$home/lib/openttd
	rm -f $BIN/openttd
	for(d in $DATA)
		rm -rf $lib/$d

clean:V:
	@{cd freetype && mk nuke}
	rm -rf tu/obj.* [0-9].openttd
