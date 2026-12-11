#!/bin/bash
# setup9front: the 9front amd64 root tree, kernel and u9fs in $nine (default ~/9front)
# usage: [rel=NNNNN] bin/setup9front.sh
. "$(dirname "$0")/defs.sh"

# needs sudo, for apt and to loop-mount the ISO; rel's default is in pins
{
	mkdir -p "$nine" &&
	cd "$nine" &&
	sudo apt-get install -y --no-install-recommends qemu-system-x86 gcc git curl >/dev/null
} || exit
if ! test -f 9front.iso
then
	{
		curl -fL -o 9front.iso.gz "https://9front.org/iso/9front-$rel.amd64.iso.gz" &&
		gunzip -f 9front.iso.gz
	} || exit
fi
if ! test -d root/rc
then
	{
		sudo mkdir -p /mnt/9front &&
		sudo mount -o loop,ro 9front.iso /mnt/9front &&
		mkdir -p root &&
		cp -a /mnt/9front/. root/ &&
		sudo umount /mnt/9front &&
		chmod -R u+w root
	} || exit
fi
cp root/amd64/9pc64 9pc64 || exit
if ! test -x u9fs
then
	u=plan9-src/sys/src/cmd/unix/u9fs
	if ! test -d plan9-src
	then
		git clone -q --depth=1 --filter=blob:none --sparse https://github.com/plan9foundation/plan9 plan9-src || exit
	fi
	{
		git -C plan9-src sparse-checkout set sys/src/cmd/unix/u9fs &&
		make -C "$u" CFLAGS='-g -I. -Wno-implicit-function-declaration -DBit5=2 -DRunemax=0x10FFFF' >/dev/null &&
		cp "$u/u9fs" u9fs
	} || exit
fi

# u9fs looks users up in the served tree's own /etc/passwd and
# /etc/group.  run9front.sh runs it in a user namespace where id 0,
# the only id, stands for the user running it: list that user as 0
u=$(id -un)
g=$(id -gn)
mkdir -p root/etc &&
	touch root/etc/passwd root/etc/group &&
	sed -i "/^$u:/d" root/etc/passwd &&
	sed -i "/^$g:/d" root/etc/group &&
	echo "$u:x:0:0::/:/bin/false" >>root/etc/passwd &&
	echo "$g:x:0:" >>root/etc/group &&
	echo "9front $rel ready in $nine"
