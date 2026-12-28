#!/bin/bash
# setup: clang, opt and llvm-cbe from the forks, cxx9, libc++'s headers
# usage: [NPROC=n] bin/setup.sh

# The llvm-project fork (clang for Plan 9, libc++), llvm-cbe and cxx9
# at the pins' revisions, into work/.  clang, opt and llvm-cbe are built
# together, about an hour on four processors and 8 GB of disk; a tree
# built before is only brought up to date.  With clang= and llvm= in the
# environment (bin/defs.sh) those directories' are used instead.  The
# root is the compiler's sysroot: headers only, the C library's (cxx9)
# and libc++'s, which its own CMake build configures.
. "$(dirname "$0")/defs.sh"

{
	mkdir -p "$work" &&
	sudo apt-get update -qq &&
	sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
		clang lld cmake ninja-build git ca-certificates gcc python3
} || exit

# checkout dir url rev [path...]: url at rev in dir, only the paths
checkout()
{
	local d=$1 url=$2 rev=$3
	shift 3
	test -d "$d/.git" || git init -q "$d" || return
	if [ $# -gt 0 ]
	then
		git -C "$d" sparse-checkout set "$@" || return
	fi
	if ! git -C "$d" cat-file -e "$rev^{commit}" 2>/dev/null
	then
		git -C "$d" remote add origin "$url" 2>/dev/null
		git -C "$d" fetch -q --depth 1 --filter=blob:none origin "$rev" || return
	fi
	git -C "$d" -c advice.detachedHead=false checkout -q "$rev"
}

{
	checkout "$llvmsrc" "$llvmgit" "$llvmrev" clang cmake compiler-rt/lib/builtins \
		libc libcxx libcxxabi libunwind llvm plan9 runtimes third-party &&
	checkout "$cxx9" "$cxx9git" "$cxx9rev"
} || fatal 'no sources'

if ! test -x "$clang/clang" || ! test -x "$llvm/llvm-cbe"
then
	b=$work/llvm
	{
		checkout "$work/llvm-cbe" "$cbegit" "$cberev" &&
		cmake -S "$llvmsrc/llvm" -B "$b" -G Ninja -Wno-dev \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_C_COMPILER=clang \
			-DCMAKE_CXX_COMPILER=clang++ \
			-DLLVM_USE_LINKER=lld \
			-DLLVM_ENABLE_PROJECTS=clang \
			-DLLVM_EXTERNAL_PROJECTS=llvm-cbe \
			-DLLVM_EXTERNAL_LLVM_CBE_SOURCE_DIR="$work/llvm-cbe" \
			-DLLVM_TARGETS_TO_BUILD='X86;WebAssembly' \
			-DLLVM_INCLUDE_TESTS=OFF \
			-DLLVM_INCLUDE_EXAMPLES=OFF \
			-DLLVM_INCLUDE_BENCHMARKS=OFF \
			-DLLVM_ENABLE_ZLIB=OFF \
			-DLLVM_ENABLE_ZSTD=OFF \
			-DLLVM_ENABLE_LIBXML2=OFF \
			-DLLVM_APPEND_VC_REV=OFF \
			-DCLANG_ENABLE_STATIC_ANALYZER=OFF \
			>"$b.log" &&
		ninja -C "$b" ${NPROC:+-j "$NPROC"} clang opt llvm-ar llvm-ranlib llvm-nm llvm-cbe
	} || fatal "LLVM failed; $b.log"
fi

# libc++'s configuration and headers, for tr/translate.sh.  CMake's
# checks make objects, which need elf2obj
test -x "$clang/elf2obj" ||
	cc -O2 -w -o "$clang/elf2obj" "$llvmsrc/plan9/elf2obj/elf2obj.c" ||
	exit
{
	mkdir -p "$root" &&
	cxx9=$cxx9 configure=only "$llvmsrc/plan9/build-kencc-cxx.sh" "$root" "$clang" "$libcxx" &&
	cmake -DCMAKE_EXPORT_COMPILE_COMMANDS=ON "$libcxx" &&
	ninja -C "$libcxx" install-cxx-headers install-cxxabi-headers
} >"$libcxx.log" 2>&1 || fatal "libc++ failed; $libcxx.log"
echo "setup ok: $clang, $root"
