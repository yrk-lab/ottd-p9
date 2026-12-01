#!/bin/bash
# prep
#	Make src-p9: a fresh copy of src-ref with the patches listed in
#	patches/series applied in order.  Any edits in src-p9 are lost;
#	save them first with mkpatch.sh.  A file whose text is as it was
#	keeps its old time, so that the builds (ninja, ir.py) redo only
#	what a change touches.
set -euo pipefail
. "$(dirname "$0")/common.sh"

[ -d "$ref" ] || fatal "no $ref: run setup.sh"
old=$p9.old
rm -rf "$old"
[ -d "$p9" ] && mv "$p9" "$old"
cp -a "$ref" "$p9"
n=0
if [ -f "$top/patches/series" ]; then
	while read -r p; do
		case $p in
		''|'#'*)	continue ;;
		esac
		patch -s -d "$p9" -p1 <"$top/patches/$p" || fatal "patch $p failed"
		n=$((n+1))
	done <"$top/patches/series"
fi
# a file as it was keeps its old time, a changed one is new: only a
# change makes the builds redo anything
if [ -d "$old" ]; then
	(cd "$p9" && find . -type f) | while read -r f; do
		if cmp -s "$p9/$f" "$old/$f"; then
			touch -r "$old/$f" "$p9/$f"
		elif [ -e "$old/$f" ]; then
			touch "$p9/$f"
		fi
	done
	rm -rf "$old"
fi
echo "$p9: $n patches"
