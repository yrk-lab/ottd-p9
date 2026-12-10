#!/bin/bash
# prep
#	Make src-p9: the OpenTTD fork's plan9-$tag branch (or the
#	revision $p9rev names) in the clone, checked out without .git
#	and with src-ref's .ottdrev.  Any edits in src-p9 are lost: make
#	them in the clone, on a topic branch (plan9-video, ...), and merge
#	that into plan9-$tag.
#	git keeps its own index of src-p9 (src-p9.index), so it writes
#	only the files whose text changed and the rest keep their times
#	(a header backdated by hand too): the builds (ninja, ir.py) redo
#	only what a change touches.
set -euo pipefail
. "$(dirname "$0")/common.sh"

[ -d "$ref" ] || fatal "no $ref: run setup.sh"
rev=${p9rev:-plan9-$tag}
export GIT_DIR=$git/.git GIT_WORK_TREE=$p9 GIT_INDEX_FILE=$p9.index
mkdir -p "$p9"
# a src-p9 without an index (made by an older prep.sh): its files
# are taken as they are where their text is the same
[ -f "$GIT_INDEX_FILE" ] || git read-tree "$rev"
git update-index -q --refresh || true
git read-tree --reset -u "$rev"
cp -p "$work/ottdrev" "$p9/.ottdrev"
echo "$p9: $(git rev-parse --short "$rev")"
