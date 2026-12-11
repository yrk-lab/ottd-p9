#!/bin/bash
# setupedg: cpfe, edg9 and the libc++ headers for fe=edg, about 5 minutes
# usage: bin/setupedg.sh

# edg9 into work/edg9 and EDG (yrk-lab/edgcpp, edg9's patches applied)
# into work/edgcpp, at the pins' revisions; cpfe built by edg9's
# edg/mkfile into work/edgcpp/build/plan9/bin/cpfe; libc++'s headers
# (bin/setup.sh's work/llvm-src) into work/edg-libcxx with edg9's patch
# (its libcxx/mkfile's conf) and ours, edg/libcxx.diff.  Needs
# plan9port (mk, rc), cmake, ninja and g++.
. "$(dirname "$0")/defs.sh"
export PLAN9=${PLAN9:-${HOME?}/plan9}
mk=$PLAN9/bin/mk
test -x "$mk" || fatal "no plan9port in $PLAN9"
test -d "$work/llvm-src/libcxx/include" || fatal 'no work/llvm-src: run bin/setup.sh'
sudo apt-get install -y --no-install-recommends cmake ninja-build g++ git ca-certificates >/dev/null || exit

# pin url rev dir: a checkout of url at rev, fetched only if not there
pin()
{
	if ! test -d "$3/.git"
	then
		git init -q "$3" || return
	fi
	if ! git -C "$3" cat-file -e "$2^{commit}" 2>/dev/null
	then
		git -C "$3" fetch -q --depth 1 "$1" "$2" || return
	fi
	git -C "$3" checkout -q "$2"
}
pin "$edg9git" "$edg9rev" "$work/edg9" || exit
pin "$edgcppgit" "$edgcpprev" "$work/edgcpp" || exit

# cpfe: edg9's patches are in edgcpp already, which conf sees
{
	cd "$work/edg9/edg" &&
	"$mk" "EDG=$work/edgcpp" "EDGREV=$edgcpprev" "B=$work/edgcpp/build/plan9" >"$work/edgcpp/build.log" 2>&1
} || fatal "cpfe build failed: $work/edgcpp/build.log"

# libc++'s headers
{
	cd "$work/edg9/libcxx" &&
	"$mk" conf "LIBCXX=$work/edg-libcxx" "LLVM=$work/llvm-src" >/dev/null &&
	git -C "$work/edg-libcxx" apply "$repo/edg/libcxx.diff"
} || fatal 'libc++ headers failed'
echo "edg ready: $work/edgcpp/build/plan9/bin/cpfe, $work/edg-libcxx"
