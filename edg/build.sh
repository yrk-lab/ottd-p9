#!/bin/bash
# build: translate OpenTTD with EDG's cpfe for the Plan 9 build (cxx=edg)
# usage: edg/build.sh

# After bin/setupedg.sh and tr/bitcode.sh (which makes OpenTTD's
# generated sources): plan9/translate.mk, run by Ubuntu's 9base (mk,
# rc), translates the game, EDG's runtime, libc++, zlib and liblzma to
# C, into work/edg/out/amd64.  test/vm/run9front.sh with cxx=edg
# compiles and tests it on 9front.  Only a unit whose C is missing or
# older than its source is translated: mk does not see the headers, so
# remove work/edg/out after a change of those.  $NPROC jobs at a time.
. "$(dirname "$0")/../bin/defs.sh"
cpfe=$work/edg/build/plan9/bin/cpfe
test -x "$cpfe" || fatal 'no cpfe: run bin/setupedg.sh'
test -d "$work/build-p9/generated" || fatal 'no work/build-p9: run tr/bitcode.sh'
export NPROC=${NPROC:-$(nproc)}
export PLAN9=${PLAN9:-/usr/lib/plan9}
PATH=$PLAN9/bin:$PATH
cd "$repo" || exit
mk -k -f edg/plan9/translate.mk "W=$work" "CXX9=$cxx9" "CPFE=$cpfe" "NINE=$nine/root"
