#!/bin/bash
# setupedg: cpfe, edg9 and libc++ 17 for cxx=edg, about 5 minutes
# usage: bin/setupedg.sh

# After bin/setup.sh (cxx9): edg9 into work/edg9, EDG (yrk-lab/edgcpp)
# into work/edg with edg9's configuration and patches applied, and the
# sources of libc++ 17 for EDG (the llvm-project fork's branch
# plan9-libcxx17) into work/llvm17, at the pins' revisions; cpfe built
# as edg9's edg/mkfile does, into work/edg/build/plan9/bin/cpfe.
. "$(dirname "$0")/defs.sh"
sudo apt-get install -y --no-install-recommends \
	cmake ninja-build g++ git ca-certificates 9base >/dev/null || exit

# pin url rev dir [path...]: a checkout of url at rev (of only those
# paths), fetched only if not there
pin()
{
	local url=$1 rev=$2 dir=$3
	shift 3
	if ! test -d "$dir/.git"
	then
		git init -q "$dir" || return
	fi
	if test $# -gt 0
	then
		git -C "$dir" sparse-checkout set "$@" || return
	fi
	if ! git -C "$dir" cat-file -e "$rev^{commit}" 2>/dev/null
	then
		git -C "$dir" fetch -q --depth 1 --filter=blob:none "$url" "$rev" || return
		git -C "$dir" config remote.origin.url "$url"
		git -C "$dir" config remote.origin.promisor true
	fi
	git -C "$dir" checkout -q -f "$rev"
}
pin "$edg9git" "$edg9rev" "$work/edg9" || exit
pin "$edgcppgit" "$edgcpprev" "$work/edg" || exit
pin "$llvmgit" "$libcxx17rev" "$work/llvm17" libcxx/include libcxx/src || exit

e=$work/edg
cp -r "$work/edg9/edg/macro-conf/." "$e/cmake/macro-conf/" || exit
for p in "$work"/edg9/edg/patch/*.diff
do
	git -C "$e" apply "$p" || fatal "$p does not apply"
done
{
	cd "$e" &&
	cmake --preset linux-gcc-release -B build/plan9 \
		-DEDG_MACRO_CONF=plan9 -DEDG_CPP_RT_LIBS=linux_x86_64 &&
	ninja -C build/plan9 cpfe
} >"$e/build.log" 2>&1 || fatal "cpfe build failed: $e/build.log"
echo "edg ready: $e/build/plan9/bin/cpfe, $work/llvm17"
