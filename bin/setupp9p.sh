#!/bin/bash
# setupp9p: build plan9port, pinned, in $PLAN9 (default ~/plan9), about 10 minutes
# usage: bin/setupp9p.sh
. "$(dirname "$0")/defs.sh"

# X11's headers for devdraw (test/p9p/run.sh's window), and a display
# without one (xvfb), xdotool and bc for run.sh's input and timing
PLAN9=${PLAN9:-${HOME?}/plan9}
sudo apt-get install -y --no-install-recommends \
	gcc libc6-dev libx11-dev libxt-dev libxext-dev libfontconfig1-dev perl \
	xvfb xauth xdotool bc >/dev/null || exit
if ! test -d "$PLAN9"
then
	git init -q "$PLAN9" || exit
fi
{
	git -C "$PLAN9" fetch -q --depth 1 "$p9pgit" "$p9prev" &&
	git -C "$PLAN9" -c advice.detachedHead=false checkout -q -f FETCH_HEAD &&
	cd "$PLAN9" &&
	./INSTALL -r "$PLAN9" >install.log 2>&1
} || fatal "plan9port failed: $PLAN9/install.log"
echo "plan9port ready: $PLAN9/bin/mk"
