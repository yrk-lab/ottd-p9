#!/bin/bash
# setup
#	Fetch the OpenTTD release, zlib and xz (translated with it),
#	FreeType (built natively on 9front: ../phase3/README.md), the
#	OpenGFX, OpenSFX and OpenMSX base sets, and make the stock source
#	tree src-ref.  Both src-ref and the Plan 9 src-p9 (prep.sh) are
#	exported without .git and share one .ottdrev, so the two builds
#	carry the same version string and their saves can be compared
#	byte for byte.
set -euo pipefail
. "$(dirname "$0")/common.sh"

mkdir -p "$work"
sudo apt-get install -y --no-install-recommends \
	cmake ninja-build gcc g++ zlib1g-dev liblzma-dev curl unzip >/dev/null

# the fork: the release tag, and plan9-$tag for prep.sh.  A
# partial clone: all history, blobs fetched as needed
if [ ! -d "$git" ]; then
	git -c advice.detachedHead=false clone -q --filter=blob:none --branch "$tag" "$ottdgit" "$git"
fi
git -C "$git" remote set-url origin "$ottdgit"
git -C "$git" fetch -q origin "+refs/heads/plan9-*:refs/remotes/origin/plan9-*"
git -C "$git" rev-parse -q --verify "plan9-$tag" >/dev/null ||
	git -C "$git" branch -q "plan9-$tag" "origin/plan9-$tag"

# version line as FindVersion.cmake would write it for the clean tag
hash=$(git -C "$git" rev-parse "$tag^{commit}")
date=$(git -C "$git" log -1 --format=%cd --date=format:%Y%m%d "$tag")
printf '%s\t%s\t0\t%s\t1\t1\n' "$tag" "$date" "$hash" >"$work/ottdrev"

rm -rf "$ref"
mkdir -p "$ref"
git -C "$git" archive "$tag" | tar -x -C "$ref"
cp "$work/ottdrev" "$ref/.ottdrev"

if [ ! -d "$zlib" ]; then
	git -c advice.detachedHead=false clone -q --depth 1 --branch "$zlibtag" https://github.com/madler/zlib.git "$zlib"
fi

if [ ! -d "$xz" ]; then
	git -c advice.detachedHead=false clone -q --depth 1 --branch "$xztag" https://github.com/tukaani-project/xz.git "$xz"
fi

if [ ! -d "$freetype" ]; then
	git -c advice.detachedHead=false clone -q --depth 1 --branch "$fttag" https://github.com/freetype/freetype.git "$freetype"
fi

# the free sound and music sets, as OpenGFX: name-version-all.zip
# holding name-version.tar
for set in opensfx:$opensfx openmsx:$openmsx; do
	n=${set%%:*} v=${set#*:}
	[ -d "$data/openttd/baseset/$n" ] && continue
	mkdir -p "$data/openttd/baseset"
	curl -fsSL -o "$work/$n.zip" "https://cdn.openttd.org/$n-releases/$v/$n-$v-all.zip"
	unzip -q -o "$work/$n.zip" -d "$work/$n"
	tar -x -C "$data/openttd/baseset" -f "$work/$n/$n-$v.tar"
	mv "$data/openttd/baseset/$n-$v" "$data/openttd/baseset/$n"
done

if [ ! -d "$data/openttd/baseset/opengfx" ]; then
	mkdir -p "$data/openttd/baseset"
	curl -fsSL -o "$work/opengfx.zip" "https://cdn.openttd.org/opengfx-releases/$opengfx/opengfx-$opengfx-all.zip"
	unzip -q -o "$work/opengfx.zip" -d "$work/opengfx"
	tar -x -C "$data/openttd/baseset" -f "$work"/opengfx/opengfx-$opengfx.tar
	mv "$data/openttd/baseset/opengfx-$opengfx" "$data/openttd/baseset/opengfx"
fi

echo "setup ok: $ref, $data/openttd/baseset/opengfx"
