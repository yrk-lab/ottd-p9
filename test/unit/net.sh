#!/bin/bash
# net: the socket tests natively and through net.c on plan9port: the same output means net.c behaves as Linux
# usage: test/unit/net.sh [test.c...]
. "$(dirname "$0")/../../bin/defs.sh"

# Each test is built with gcc, and again with its socket calls renamed
# c_<name>, as rt/shim/rename.h renames them, and linked with net.c and
# netp9p.c by 9c and 9l.  9front runs the same tests translated, with
# net9f.c (test/vm/run9front.sh)
export PLAN9=${PLAN9:-${HOME?}/plan9}
test -x "$PLAN9/bin/9c" || fatal "no plan9port in $PLAN9"
rt=$repo/rt
d=$out/net
mkdir -p "$d" || exit
names='socket bind listen accept connect send sendto recv recvfrom setsockopt getsockopt
getsockname getpeername getaddrinfo freeaddrinfo getnameinfo gai_strerror getifaddrs freeifaddrs
select ioctl close'
for n in $names
do
	echo "#define $n c_$n"
done >"$d/rename.h"
{
	"$PLAN9/bin/9c" -I"$rt/$arch" -o "$d/net.o" "$rt/net.c" &&
	"$PLAN9/bin/9c" -o "$d/netp9p.o" "$rt/netp9p.c"
} || fatal '9c failed'

pass=0
n=0
test $# -gt 0 || set -- "$repo"/test/unit/net/*.c
for f
do
	name=$(basename "${f%.c}")
	n=$((n+1))
	if ! {
		gcc -O1 -U_FORTIFY_SOURCE -o "$d/$name.native" "$f" &&
		gcc -O1 -U_FORTIFY_SOURCE -include "$d/rename.h" -c -o "$d/$name.o" "$f" &&
		"$PLAN9/bin/9l" -o "$d/$name.p9p" "$d/$name.o" "$d/net.o" "$d/netp9p.o" -lip -lpthread
	}
	then
		echo "$name: BUILD FAILED"
		continue
	fi
	timeout 60 "$d/$name.native" >"$d/$name.expected" 2>&1
	timeout 60 "$d/$name.p9p" >"$d/$name.out" 2>&1
	if cmp -s "$d/$name.expected" "$d/$name.out"
	then
		echo "$name: PASS"
		pass=$((pass+1))
	else
		echo "$name: DIFFERENT"
		diff "$d/$name.expected" "$d/$name.out" | sed 20q
	fi
done
echo "net tests: $pass/$n"
[ $pass -eq $n ]
