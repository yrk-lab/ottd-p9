#!/bin/bash
# setup: clang/LLVM 17 and libc++, the pinned llvm-cbe fork, the libc++ 17.0.6 sources
# usage: bin/setup.sh
. "$(dirname "$0")/defs.sh"

cbedir=$work/llvm-cbe
# gcc-multilib: i386's glibc headers (arch=386); libc6-dev-armhf-cross
# and qemu-user: 32-bit ARM's, and qemu-arm to run its goken binaries
# (arch=arm)
{
	mkdir -p "$work" &&
	sudo apt-get update -qq &&
	sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
		clang-17 llvm-17 llvm-17-dev libclang-rt-17-dev libc++-17-dev libc++abi-17-dev libunwind-17-dev \
		cmake ninja-build git ca-certificates gcc python3 libzstd-dev zlib1g-dev \
		gcc-multilib libc6-dev-armhf-cross qemu-user
} || exit

# the fork's branch at the pinned commit (../pins); no patches here
if ! test -d "$cbedir"
then
	git init -q "$cbedir" || exit
fi
# CMake 4 rejects llvm-cbe's cmake_minimum_required(3.4.3), which the
# policy flag overrides.  The build directory is wiped so that a cache
# from an earlier failed configure cannot stick
{
	git -C "$cbedir" fetch -q --depth 1 "$cbegit" "$cberev" &&
	git -C "$cbedir" -c advice.detachedHead=false checkout -q -f FETCH_HEAD &&
	rm -rf "$cbedir/build" &&
	cmake -S "$cbedir" -B "$cbedir/build" -G Ninja -Wno-dev \
		-DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
		-DLLVM_DIR=/usr/lib/llvm-17/lib/cmake/llvm \
		-DCMAKE_C_COMPILER=clang-17 \
		-DCMAKE_CXX_COMPILER=clang++-17 \
		>/dev/null &&
	ninja -C "$cbedir/build" llvm-cbe
} || exit

# libc++'s non-header parts are translated too: a sparse clone, about 12 MB
if ! test -d "$work/llvm-src"
then
	git clone --depth 1 --branch "$libcxxtag" --filter=blob:none --sparse \
		https://github.com/llvm/llvm-project.git "$work/llvm-src" ||
		exit
fi
git -C "$work/llvm-src" sparse-checkout set libcxx/src libcxx/include libcxxabi/src libcxxabi/include &&
	echo "setup ok: $cbe"
