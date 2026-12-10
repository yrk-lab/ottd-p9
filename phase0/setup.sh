#!/bin/bash
# setup
#	Phase 0 setup: clang/LLVM 17 and libc++, the pinned llvm-cbe
#	fork, and the libc++ 17.0.6 sources.  Needs sudo for apt.
set -euo pipefail
. "$(dirname "$0")/common.sh"

mkdir -p "$work"
sudo apt-get update -qq
sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
	clang-17 llvm-17 llvm-17-dev libclang-rt-17-dev libc++-17-dev libc++abi-17-dev libunwind-17-dev \
	cmake ninja-build git ca-certificates gcc python3 libzstd-dev zlib1g-dev

# the fork's branch at the pinned commit (../pins); no patches here
[ -d "$work/llvm-cbe" ] || git init -q "$work/llvm-cbe"
git -C "$work/llvm-cbe" fetch -q --depth 1 "$cbegit" "$cberev"
git -C "$work/llvm-cbe" -c advice.detachedHead=false checkout -q -f FETCH_HEAD

# CMake 4 rejects llvm-cbe's cmake_minimum_required(3.4.3); the
# policy flag overrides that.  The build directory is wiped so that
# a cache from an earlier failed configure cannot stick.
rm -rf "$work/llvm-cbe/build"
cmake -S "$work/llvm-cbe" -B "$work/llvm-cbe/build" -G Ninja -Wno-dev \
	-DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
	-DLLVM_DIR=/usr/lib/llvm-17/lib/cmake/llvm \
	-DCMAKE_C_COMPILER=clang-17 -DCMAKE_CXX_COMPILER=clang++-17 >/dev/null
ninja -C "$work/llvm-cbe/build" llvm-cbe

# libc++ sources: the non-header parts are translated too.
# Sparse clone, about 12 MB.
if [ ! -d "$work/llvm-src" ]; then
	git clone --depth 1 --branch $libcxxtag --filter=blob:none --sparse \
		https://github.com/llvm/llvm-project.git "$work/llvm-src"
fi
git -C "$work/llvm-src" sparse-checkout set libcxx/src libcxx/include libcxxabi/src libcxxabi/include

echo "setup ok: $cbe"
