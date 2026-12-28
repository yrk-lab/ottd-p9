# defs: the builds' settings, shared by the scripts
# usage: . bin/defs.sh

# These may be set in the environment:
#	work	clones, builds and game data
#	out	gate runs
#	cxx	the C++ compiler: cbe (default: clang, then llvm-cbe;
#		tr/) or edg (EDG's cpfe, C++ to C directly; edg/)
#	clang	the directory of the fork's clang
#	llvm	the directory of its opt and of llvm-cbe
#	root	9front's tree, with cxx9's and libc++'s headers: the
#		compiler's sysroot
#	cxx9	the C library under libc++ (yrk-lab/cxx9)
#	nine	9front's root for the VMs (bin/setupvm.sh)
#	and the versions in pins

# repo: this checkout, or (from the environment) another one whose
# tree and work the scripts then use
repo=${repo:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}

# messages for the scripts that source this: warn goes on, fatal stops
warn()
{
	echo "$(basename "$0"): $*" >&2
}
fatal()
{
	warn "$@"
	exit 1
}

. "$repo/pins"
work=${work:-$repo/work}
out=${out:-$work/gate}
cxx=${cxx:-cbe}
nine=${nine:-${HOME?}/9front}

llvmsrc=${llvmsrc:-$work/llvm-project}	# the fork's sources
clang=${clang:-$work/llvm/bin}
llvm=${llvm:-$clang}
cxx9=${cxx9:-$work/cxx9}
root=${root:-$work/root}
libcxx=$work/build-libcxx	# libc++'s configuration and headers
inc=$root/sys/include/clang/kencc-c++	# v1: libc++, c: cxx9
target="--target=x86_64-unknown-plan9-kencc --sysroot=$root"
export clang			# for tr/bcc

git=$work/openttd		# clone of the fork
ref=$work/src-ref		# stock source, no .git
p9=$work/src-p9			# the fork's plan9-$tag (prep.sh)
bc=$work/build-p9		# the bitcode build (tr/bitcode.sh)
data=$work/data			# XDG_DATA_HOME for test runs: baseset

zlib=$work/zlib			# translated with the game
xz=$work/xz
freetype=$work/freetype		# built by its own mkfile on Plan 9
