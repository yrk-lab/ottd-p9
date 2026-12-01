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
# the files the patches change, as the patches name them; kept in
# $p9.files, so that the next run knows those of this series too
patched=$({ grep -v '^#' "$top/patches/series" 2>/dev/null || true; } | while read -r p; do
	if [ -n "$p" ]; then
		sed -n 's,^+++ src-p9/\([^[:space:]]*\).*,\1,p' "$top/patches/$p"
	fi
done | sort -u)
# of those, now or before: a file as it was keeps its old time, a
# changed one (one a dropped patch put back to stock too) is new, so
# that only a change makes the builds redo anything
if [ -d "$old" ]; then
	{ echo "$patched"; cat "$p9.files" 2>/dev/null || true; } | sort -u | while read -r f; do
		[ -n "$f" ] && [ -e "$p9/$f" ] || continue
		if cmp -s "$p9/$f" "$old/$f"; then
			touch -r "$old/$f" "$p9/$f"
		elif [ -e "$old/$f" ]; then
			touch "$p9/$f"
		fi
	done
	rm -rf "$old"
fi
echo "$patched" >"$p9.files"
echo "$p9: $n patches"
