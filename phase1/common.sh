# Phase 1 settings shared by the scripts; sourced, not run.
# These may be set in the environment:
#	work	OpenTTD clone, source trees, builds, game data
#	out	gate runs
#	tag	OpenTTD release

top=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
work=${work:-$top/work}
out=${out:-$top/out}
tag=${tag:-15.3}

git=$work/openttd		# clone of the release tag
ref=$work/src-ref		# stock source, no .git
p9=$work/src-p9			# with patches/series applied
data=$work/data			# XDG_DATA_HOME for test runs: baseset

opengfx=7.1
opensfx=1.0.3			# the free sound set (Phase 3, sound)
openmsx=0.4.2			# the free music set (MIDI)
zlibtag=v1.3.1			# the system's version, so native and translated builds agree
zlib=$work/zlib			# its sources, translated with the program
xztag=v5.8.3			# liblzma: the system's version too
xz=$work/xz			# its sources, translated with the program
fttag=VER-2-15-0		# FreeType: the first release with a Plan 9 port (its mkfile)
freetype=$work/freetype		# built natively on 9front; its headers in 6c's model for the translation

PATH=/usr/lib/llvm-17/bin:$PATH

# the files the patches in patches/series change, relative to the source root
patched()
{
	[ -f "$top/patches/series" ] || return 0
	grep -v '^#' "$top/patches/series" | while read -r p; do
		[ -n "$p" ] && sed -n 's,^+++ src-p9/\([^[:space:]]*\).*,\1,p' "$top/patches/$p"
	done | sort -u
}

fatal()
{
	echo "$(basename "$0"): $*" >&2
	exit 1
}
