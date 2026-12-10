#!/bin/bash
# prep: check the fork's plan9-$tag (or $p9rev) out into work/src-p9
# usage: bin/prep.sh
. "$(dirname "$0")/ottddefs.sh"

test -d "$ref" || fatal "no $ref: run bin/setupottd.sh"
rev=${p9rev:-plan9-$tag}
# edits in src-p9 are lost: make them on a topic branch of the clone
# and merge it into plan9-$tag.  git keeps its own index of src-p9,
# so it writes only files whose text changed; the rest keep their
# times (a header backdated by hand too), and ninja and ir.py redo
# only what changed
export GIT_DIR=$git/.git GIT_WORK_TREE=$p9 GIT_INDEX_FILE=$p9.index
mkdir -p "$p9" || exit
# a src-p9 without an index (an older prep.sh's): files whose text
# is the same are taken as they are
if ! test -f "$GIT_INDEX_FILE"
then
	git read-tree "$rev" || exit
fi
git update-index -q --refresh || echo 'prep: some files changed in src-p9; checking them out again' >&2
git read-tree --reset -u "$rev" &&
	cp -p "$work/ottdrev" "$p9/.ottdrev" &&
	echo "$p9: $(git rev-parse --short "$rev")"
