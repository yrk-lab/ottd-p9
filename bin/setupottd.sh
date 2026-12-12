#!/bin/bash
# setupottd: fetch OpenTTD, its libraries and base sets; make src-ref
# usage: [p9rev=commit] bin/setupottd.sh

# It fetches the OpenTTD release, zlib and xz (translated with it),
# FreeType (built natively on 9front: doc/drivers.md), the OpenGFX,
# OpenSFX and OpenMSX base sets, and makes the stock source tree
# src-ref.  Both src-ref and the Plan 9 src-p9 (prep.sh) are exported
# without .git and share one .ottdrev, so the two builds carry the same
# version string and their saves can be compared byte for byte.
. "$(dirname "$0")/ottddefs.sh"

{
	mkdir -p "$work" &&
	sudo apt-get install -y --no-install-recommends \
		cmake ninja-build gcc g++ zlib1g-dev liblzma-dev curl unzip >/dev/null
} || exit

# the fork: the release tag, and plan9-$tag for prep.sh.  A
# partial clone: all history, blobs fetched as needed
if ! test -d "$git"
then
	git -c advice.detachedHead=false clone -q --filter=blob:none \
		--branch "$tag" "$ottdgit" "$git" || exit
fi
{
	git -C "$git" remote set-url origin "$ottdgit" &&
	git -C "$git" fetch -q origin '+refs/heads/plan9-*:refs/remotes/origin/plan9-*'
} || exit
if ! git -C "$git" rev-parse -q --verify "plan9-$tag" >/dev/null
then
	git -C "$git" branch -q "plan9-$tag" "origin/plan9-$tag" || exit
fi
# p9rev (prep.sh's revision instead of plan9-$tag): a commit the
# branches may not hold yet, as a pull request's in the fork's CI
if test -n "${p9rev-}" && ! git -C "$git" rev-parse -q --verify "$p9rev^{commit}" >/dev/null
then
	git -C "$git" fetch -q origin "$p9rev" || exit
fi

# the version line as FindVersion.cmake would write it for the clean tag
{
	hash=$(git -C "$git" rev-parse "$tag^{commit}") &&
	date=$(git -C "$git" log -1 --format=%cd --date=format:%Y%m%d "$tag") &&
	printf '%s\t%s\t0\t%s\t1\t1\n' "$tag" "$date" "$hash" >"$work/ottdrev" &&
	rm -rf "$ref" &&
	mkdir -p "$ref" &&
	git -C "$git" archive "$tag" | tar -x -C "$ref" &&
	cp "$work/ottdrev" "$ref/.ottdrev"
} || exit

# a shallow clone of tag $2 of $3 into $1, if there is none
shallow()
{
	test -d "$1" ||
		git -c advice.detachedHead=false clone -q --depth 1 --branch "$2" "$3" "$1"
}
{
	shallow "$zlib" "$zlibtag" https://github.com/madler/zlib.git &&
	shallow "$xz" "$xztag" https://github.com/tukaani-project/xz.git &&
	shallow "$freetype" "$fttag" https://github.com/freetype/freetype.git
} || exit

# the base sets: name-version-all.zip holding name-version.tar
b=$data/openttd/baseset
for set in opengfx:$opengfx opensfx:$opensfx openmsx:$openmsx
do
	n=${set%%:*}
	v=${set#*:}
	test -d "$b/$n" && continue
	url=https://cdn.openttd.org/$n-releases/$v/$n-$v-all.zip
	{
		mkdir -p "$b" &&
		curl -fsSL -o "$work/$n.zip" "$url" &&
		unzip -q -o "$work/$n.zip" -d "$work/$n" &&
		tar -x -C "$b" -f "$work/$n/$n-$v.tar" &&
		mv "$b/$n-$v" "$b/$n"
	} || exit
done

echo "setup ok: $ref, $b/opengfx"
