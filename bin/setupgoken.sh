#!/bin/bash
# setupgoken: build goken9cc (Plan 9's compilers on Linux) and its libc, about 10 minutes
# usage: bin/setupgoken.sh
. "$(dirname "$0")/defs.sh"

sudo apt-get install -y --no-install-recommends bison flex gcc git ca-certificates >/dev/null || exit
if ! test -d "$goken"
then
	{
		git init -q "$goken" &&
		git -C "$goken" fetch -q --depth 1 https://github.com/aryx/goken9cc.git "$gokenrev" &&
		git -C "$goken" checkout -q FETCH_HEAD
	} || exit
fi
{
	cd "$goken" &&
	./configure >/dev/null &&
	./scripts/build-mk.sh >/dev/null &&
	./scripts/promote-mk.sh >/dev/null &&
	. ./env.sh
} || exit
export objtype=amd64 cputype=amd64
# 386's libc is for arch=386 builds.  arm's libc is for Linux (arch=arm
# runs binaries under qemu-arm).  Its syscall stubs follow cputype, so that
# must be arm: amd64's would put Plan 9's system calls in it, which Linux
# traps as illegal
{
	mk &&
	mk install &&
	(cd lib_core/libc && mk objtype=amd64 cputype=amd64 install) &&
	(cd lib_core/libc && mk objtype=386 cputype=386 install) &&
	(cd lib_core/libc && mk objtype=arm cputype=arm GOOS=linux install)
} >build.log 2>&1 &&
	echo "goken ready: $goken/ROOT/arch/boot-gcc/bin/6c, $goken/ROOT/arch/amd64/lib/libc.a"
