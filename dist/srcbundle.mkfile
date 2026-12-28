# Build OpenTTD from its generated C, and install it (README.Plan9).
#	mk		build, for amd64: FreeType (freetype), 6c, 6l and
#			ar with #pragma dupok (tools), then the game (tu),
#			6.openttd here, next to its data
#	mk install	for yourself: $home/bin/$objtype/openttd, the data
#			in $home/lib/openttd
#	mk BIN=/$objtype/bin install
#			for everyone (as the host owner): the data in
#			/sys/lib/openttd
#	mk uninstall	the same, the other way
#	mk clean	the objects
# SYS is 9front where libc has atomic(2), else 9legacy; mk SYS=... to
# say which.

objtype=amd64
</$objtype/mkfile

SYS=`{grep -s acasl /sys/include/libc.h && echo 9front || echo 9legacy}
BIN=$home/bin/$objtype
DATA=lang ai game media bin baseset

all:V:	$O.openttd

tools/ar:
	rc cxx9/cbe/dupok/build.rc `{pwd}^/tools

$O.openttd:V:	tools/ar
	rfork n
	r=`{pwd}
	for(i in 6c 6l ar)
		bind $r/tools/$i /bin/$i
	mkdir -p tu/obj
	cd tu/obj
	mk -f ../../plan9/mkfile 'SYS='$SYS 'R='$r 'TU='$r/tu 'X='$r/cxx9 'FT='$r/freetype
	cp $O.openttd $r/$O.openttd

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
	rm -rf tu/obj tools $O.openttd
