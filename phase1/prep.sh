#!/bin/bash
# prep
#	Make src-p9: a fresh copy of src-ref with the patches listed in
#	patches/series applied in order.  Any edits in src-p9 are lost;
#	save them first with mkpatch.sh.  A patched file whose text is as
#	it was keeps its old time, so that the builds (ninja, ir.py with
#	ir.mk's HFILES) redo only what a change touches.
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
# the times: a patched file as it was keeps its old one; any file whose
# text changed, one a patch no longer changes too, is new now
if [ -d "$old" ]; then
	patched | while read -r f; do
		if cmp -s "$p9/$f" "$old/$f"; then
			touch -r "$old/$f" "$p9/$f"
		fi
	done
	{ diff -rq "$old" "$p9" || true; } | sed -n "s,^Files $old/.* and $p9/\(.*\) differ\$,\1,p" | while read -r f; do
		touch "$p9/$f"
	done
	rm -rf "$old"
fi
echo "$p9: $n patches"
