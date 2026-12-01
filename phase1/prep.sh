#!/bin/bash
# prep
#	Make src-p9: a fresh copy of src-ref with the patches listed in
#	patches/series applied in order.  Any edits in src-p9 are lost;
#	save them first with mkpatch.sh.
#	Of the files the patches change, now or in the last run (the list
#	is kept in src-p9.files), one whose text is as it was keeps its old
#	time and one whose text changed (one a dropped patch put back to
#	stock too) is new, so that the builds (ninja, ir.py) redo only what
#	a change touches.
set -euo pipefail
. "$(dirname "$0")/common.sh"

# the patches of patches/series, in order
patches()
{
	[ -f "$top/patches/series" ] || return 0
	grep -v -e '^#' -e '^$' "$top/patches/series" || true
}

# the files the patches change, as their +++ lines name them
patched()
{
	patches | while read -r p; do
		sed -n 's,^+++ src-p9/\([^[:space:]]*\).*,\1,p' "$top/patches/$p"
	done | sort -u
}

# a file's time: the old tree's if its text is the same, now if it changed
retime()
{
	if cmp -s "$p9/$1" "$old/$1"; then
		touch -r "$old/$1" "$p9/$1"
	elif [ -e "$old/$1" ]; then
		touch "$p9/$1"
	fi
}

[ -d "$ref" ] || fatal "no $ref: run setup.sh"
old=$p9.old
list=$p9.files
rm -rf "$old"
if [ -d "$p9" ]; then
	mv "$p9" "$old"
fi

cp -a "$ref" "$p9"
patches | while read -r p; do
	patch -s -d "$p9" -p1 <"$top/patches/$p" || fatal "patch $p failed"
done

patched >"$list.new"
if [ -d "$old" ]; then
	touch "$list"
	sort -u "$list.new" "$list" | while read -r f; do
		if [ -e "$p9/$f" ]; then
			retime "$f"
		fi
	done
	rm -rf "$old"
fi
mv "$list.new" "$list"
echo "$p9: $(patches | wc -l) patches"
