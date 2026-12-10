# Install OpenTTD (README.Plan9).
#	mk install	for yourself: $home/bin/$objtype/openttd, the data
#			in $home/lib/openttd
#	mk BIN=/$objtype/bin install
#			for everyone (as the host owner): the data in
#			/sys/lib/openttd
#	mk uninstall	the same, the other way
# The game finds its data in either place; its own files (configuration,
# saves) are always in $home/lib/openttd.  The binary is $O.openttd
# (6.openttd for amd64, 8.openttd for 386, 5.openttd for arm), as
# $objtype names it.

</$objtype/mkfile

BIN=$home/bin/$objtype
DATA=lang ai game media bin baseset

install:V:
	if(~ $BIN $home/bin/$objtype)
		lib=$home/lib/openttd
	if not
		lib=/sys/lib/openttd
	mkdir -p $BIN
	cp $O.openttd $BIN/openttd
	for(d in $DATA){
		mkdir -p $lib/$d
		dircp $d $lib/$d
	}

uninstall:V:
	if(~ $BIN $home/bin/$objtype)
		lib=$home/lib/openttd
	if not
		lib=/sys/lib/openttd
	rm -f $BIN/openttd
	for(d in $DATA)
		rm -rf $lib/$d
