# 9legacy

The translated OpenTTD on 9legacy, Plan 9 from Bell Labs, 4th edition,
with the 9legacy patches, on amd64.  (386 worked with the version before
the move to cxx9, tag v0.3; it has no target in the compiler now.)

## The system

9legacy's CD image (http://9legacy.org/download/9legacy.iso.bz2) has an
amd64 terminal kernel, 9k's k10: amd64/9k10f (draw with VESA, mouse,
kbd, ether, sd).  test/vm/run9legacy.sh boots it directly in QEMU as
p9vm's instance ottdl (bin/setupvm.sh 9legacy makes it), its root the CD
image's tree and this repository on /n/ottd, runs $script there and
reboots, which ends QEMU.  With keep=1 the VM stays, and
vmport=17020 test/vm/vmsh is a shell in it.

	export script=test/vm/build9legacy.rc timeout=7200
	test/vm/run9legacy.sh
	gui=1 guishots="30 50" test/vm/run9legacy.sh
	gui=1 guitime=70 guishots="20 30 45 58 64" \
		guiinput=test/gui/newgame9f.input test/vm/run9legacy.sh
	gui=1 guirio=1 guifocus="40 60" guitime=85 \
		guishots="35 52 58 70 78" \
		guiinput=test/gui/focus-rio.input test/vm/run9legacy.sh

build9legacy.rc makes 6c, 6l and ar with #pragma dupok, builds the game
(objects in work/tu/obj.9legacy), plays the gate's scenarios and starts
a dedicated server that the stock Linux client joins; with gui=1 it runs
the game on the bare screen and takes screenshots.  run9legacy.sh
compares the saves with the reference build's.

## The differences, as files that plan9/mkfile picks

- Atomics: 9legacy has no atomic(2), only cas32 and casp: cxx9's
  edg/cas9legacy.c.
- The clock and file times: cxx9's rt/tm9legacy.c.
- The start of a program: 9legacy's _main calls main itself, so cxx9's
  clang/main9legacy.s takes its place to run the static constructors.
- The keyboard: no /dev/kbd, so no key-up events: rt/kbdevent.c,
  event(2)'s characters.
- Sound and music: 9front's driver, as /dev/audio is the same; on amd64
  there is no audio device, and no MIDI player, so both fall back to
  null.

## What 4e is like

- No cut: the scripts use awk.
- rc takes no "if not" after an if(...){...} whose block holds a
  {...} >file group.
- rc forks again for an assignment before a command (home=$d cmd &) and
  for @{...}: $apid is then another rc, and an interrupt sent there
  misses the program.  The build script finds the server with ps.
- A file in /env holds 16K: mk recipes for all the game's objects must
  not use $prereq.
- The VESA BIOS's real-mode calls go through aux/realemu on amd64, as
  termrc does for monitor=vesa.
- 4e's rio does not act on "current" written to a window's wctl:
  focus-rio.input clicks instead.

## The bundle

sys=9legacy dist/bundle.sh makes
work/bundle/openttd-<version>-plan9-amd64.tgz (9front's is
-9front-amd64).  script=test/vm/bundletest9legacy.rc
test/vm/run9legacy.sh unpacks it in a fresh home, installs it with
mk install and plays 100 ticks with the installed binary.
