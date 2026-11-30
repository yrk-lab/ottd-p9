# ir.mk: the headers of translate.sh's ir step, as an mkfile's HFILES.
#	mk -f ir.mk IR=dir
#	ir.py compiles a unit again when its source is newer than its
#	bitcode, but cannot see the headers it includes.  dir/hfiles.mk,
#	which translate.sh writes, names in HFILES the headers the patch
#	series changes; when one of them is newer than the stamp dir/hfiles,
#	the stamp takes the newest one's time, and ir.py compiles again
#	every unit older than it, as mk does every object that depends on
#	$HFILES.  prep.sh keeps a patched file's time while its text stays
#	the same, so only a change counts.

<$IR/hfiles.mk

$IR/hfiles:	$HFILES
	touch -r "$(ls -t $prereq | head -1)" $target
