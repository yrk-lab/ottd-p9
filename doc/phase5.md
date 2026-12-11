# Phase 5: 9legacy (issue #19)

The translated OpenTTD on 9legacy: Plan 9 from Bell Labs, 4th edition, with the 9legacy patches, on amd64.

## The system

9legacy's CD image (http://9legacy.org/download/9legacy.iso.bz2, sha256 fb7e5c9e…, 2026-11-26) has 386, amd64
and arm binaries; its amd64 kernel is 9k's k10: `amd64/9k10f` is a terminal (draw with VESA, mouse, kbd, ether,
sd, and virtio9p). `run9legacy.sh` boots it directly in QEMU (multiboot, `-kernel amd64/9k10f.elf`) as p9vm's instance `ottdl`:
its root the CD image's tree on the host (`work/root`), served by u9fs over TCP, and this repository a host dir
on `/n/ottd` (`../bin/setupvm.sh 9legacy` makes it). The instance's termrc (`work/root/cfg/ottdl/termrc`) starts vmsh's
listener, runs `$script` and reboots, which ends QEMU; with `keep=1` the VM stays, and `vmport=17020
../test/vm/vmsh` is a shell in it. (Until 2026-12-09 the root and the repository came over virtio9p, whose
devices must be modern-only, `disable-legacy=on`, and a termrc.local written by run9legacy.sh ran the script.)

	script=test/vm/build9legacy.rc ./run9legacy.sh
	script=test/vm/build9legacy.rc gui=1 guishots="30 50" ./run9legacy.sh
	script=test/vm/build9legacy.rc gui=1 guitime=70 guishots="20 30 45 58 64" guiinput=../test/gui/newgame9f.input ./run9legacy.sh
	script=test/vm/build9legacy.rc gui=1 guirio=1 guifocus="40 60" guitime=85 guishots="35 52 58 70 78" guiinput=focus-rio.input ./run9legacy.sh

`build.rc` builds FreeType (in its tree, `../work/freetype`; 9front builds in a copy, `freetype9f`: its objects are another
compiler's) and the translated game (`mk SYS=9legacy` in `../work/tu`, objects in `obj.9legacy`) with
9legacy's own 6c, then plays the gate's scenarios, runs the thread test t2 ten times, starts a dedicated server
that run9legacy.sh joins with the stock Linux client, and, with `gui=1`, runs the game on the bare screen and
takes screenshots (`work/out/screen.t.png`). run9legacy.sh compares the saves with the reference build's.

## The differences, as system parts

- Atomics: 9legacy has no atomic(2), only `cas32`, `casl` and `casp`. `../rt/atom.c` (`tcas`,
  `tadd`, the `__atomic_*` calls) is written on a 32-bit and a 64-bit compare and swap: `atom9f.c` (9front's
  atomic(2)), `atom9.c` (9legacy's `cas32`, and `casp`, a pointer's size on amd64).
- The keyboard: no `/dev/kbd`, so no key-up events: `kbdp9p.c`, event(2)'s characters, as with plan9port.
- Sound and music (issue #29): 9front's drivers (`audio9f.c`), as `/dev/audio` is the same; on amd64 there is no
  audio device, and 9legacy has no MIDI player (no `games/dmid`, `games/opl3`, `wadfs` or Doom WAD), so the
  Plan 9 music driver declines at start (`p9music_open`) and both fall back to null: in the game's log, "no Plan 9
  audio device" and "no MIDI player". OpenTTD's extmidi is left out of the Plan 9 builds: it has no player here,
  and its child handling is POSIX's (`kill`, `waitpid`, which on Plan 9 is libc's own, waiting for any child: a
  quit hung on libdraw's event processes).
- Everything else is 9front's: `thread9f.c` (semacquire, tsemacquire, privalloc are there), `sig9f.c`,
  `net9f.c`, `cons9f.c`, `win9f.c`, `plumb9f.c`, `os9f.c`.

`../tr/build.sh` writes `config.9legacy` with those.

## What 4e is like

- No `cut`: the scripts use awk.
- rc takes no `if not` after an `if(...){...}` whose block holds a `{...} >file` group (build.rc's rio part):
  build.rc says `if(! ...)`.
- rc forks again for an environment assignment before a command (`home=$d cmd &`) and for `@{...}`: `$apid` is
  then another rc, and an interrupt sent there misses the program. build.rc finds the server with ps.
- The VESA BIOS's real-mode calls go through `aux/realemu` on amd64, as termrc does for `monitor=vesa`; without
  it `aux/vga` falls back to the generic `vga` type, which k10f does not have. k10's VESA driver keeps a soft
  screen (vgactl's `addr` is 0).

## Checked

- The gate at 100000 ticks: world and regression the same as the reference build's.
- t2: 10 of 10.
- The dedicated server: the stock Linux client joined and stayed, no desync; the server quit on the interrupt and
  left nothing behind.
- The GUI on the bare screen: the title screen and its game (`screens/9legacy-title.png`), the game loop in its
  own thread.
- Input, through QEMU's monitor as for 9front (`guiinput=../test/gui/newgame9f.input`, the same positions): the
  survey dismissed, New Game, Generate, the console with the backquote and "help" typed into it
  (`screens/9legacy-input-timeline.png`: 20, 30, 45, 58, 64 s). The held arrow does not scroll: 4e has no key-up
  events.
- In a rio window (`gui=1 guirio=1 guifocus="40 60" guiinput=focus-rio.input`): the game's cursor while its
  window is current, rio's while another is (win9f.c follows 4e rio's wctl too), the game's again once a click
  makes its window current (`screens/9legacy-rio-focus.png`: 35, 58, 70, 78 s). 4e's rio does not act on
  `current` written to a window's wctl, which 9front's test uses: `focus-rio.input` clicks instead.

## 386 (issue #30)

The same tree has a 386 terminal kernel, `386/9pcf`:
`arch=386 ./run9legacy.sh` boots it (2 GB) as the same instance, with the same
termrc and vmsh. `$objtype` is then 386, and the compilers are
8c and 8l.

	arch=386 script=test/vm/tests.rc ./run9legacy.sh

`tests.rc` builds FreeType with the native compiler, then builds and runs the
runtime with phase 0's tests in the trees the host left, with mk SYS=9legacy:
`../test/unit/tu.sh`'s (tests_tu) and `../test/unit/one.sh`'s (tests/, each
one unit), made on the host with `arch=386` (in `../work/out/386`). Without
arch it does the same for amd64 with 6c.

Checked with 9legacy's own 8c and 8l: tests_tu 3 of 3 and tests/ 15 of 15, the
same output as the native Linux builds'.

The game itself, as build.rc builds and runs it for amd64: build.rc takes
the compilers ($O) and the trees from `$objtype` (`../work/386/tu`,
`../work/out/386`), so the same commands with `arch=386` check 386:

	arch=386 script=test/vm/build9legacy.rc ./run9legacy.sh
	arch=386 script=test/vm/build9legacy.rc gui=1 guitime=70 guishots="20 30 45 58 64" guiinput=../test/gui/newgame9f.input ./run9legacy.sh
	arch=386 script=test/vm/build9legacy.rc gui=1 guirio=1 guifocus="40 60" guitime=85 guishots="35 52 58 70 78" guiinput=focus-rio.input ./run9legacy.sh

- Built in the VM with 9legacy's 8c and 8l (620 commands, about 4 minutes
  with KVM), FreeType too; `8.openttd -h` says OpenTTD 15.3.
- The gate's scenarios, 100000 ticks: world and regression the same as the
  reference's (amd64 Linux's).
- t2, the threads' test: 10 of 10 as expected.
- The dedicated server: the stock Linux client joined, stayed, no desync; the
  server quit on the interrupt and left nothing behind.
- The GUI on the bare screen with the same input as amd64's
  (`screens/9legacy386-input-timeline.png`): the survey dismissed, a new
  game, the console with "help".  It first died of "sys: fp: invalid
  operation" in its game-loop thread: 9legacy's 386 kernel starts a fork's
  FPU afresh, with Plan 9's traps, so every process of the runtime's
  (`thread9f.c`) now takes main's setting.
- In a rio window (`screens/9legacy386-rio-focus.png`: 35, 58, 70, 78 s): the
  game's cursor while its window is current, none of the game's while rc's
  is, the game's again after the click.  rio's own cursor, which amd64's
  shots show over the game at 58 s, is not in the 386 shots.

OpenTTD itself is built for 386 on the host with goken's 8c and 8l
(`arch=386 ./buildtu.sh` in phase 2), and passes phase 1's gate there: world
and regression saves the same as the reference's.  What 386 needed beyond the
build wiring:

- llvm-cbe: i386 passes every struct argument byval; a byval argument is cast
  to its own type where the value's type is another.
- llvm-cbe `-cbe-split-i64`: a variable for each 64-bit value, as 8c runs out
  of registers in deep 64-bit expressions.
- llvm-cbe `-cbe-fptoi-via-i64`: 8c folds `(int)f` used as unsigned into its
  float-to-unsigned conversion, which rounds to nearest and gives 0 for
  negative values (`tests/fptoi.cpp`); through int64_t it truncates.
- The x87 in double precision at start (`cabi.h`'s p9archinit), as Plan 9's
  kernel starts a process and Linux does not (`tests/double.cpp`).
- mkinvoke: a byval wrapper is named by its struct's layout, not only its IR
  name: units give one name to different types (`tests_tu/t3`).
- The inliner at 200 for i686 (`-mllvm -inline-threshold=200`, below its
  default 225: `../bin/ottddefs.sh`): tcp_content.cpp uses
  `TryGetBaseSetFile<SoundsSet>`, which it sees only declared, and at 225
  sound.cpp's implicit instance, the only one, is inlined away (8l:
  undefined).  A flag, not a patch: OpenTTD's patches stay the Plan 9 ones.

## The bundle

`sys=9legacy ../dist/bundle.sh` makes `../work/bundle/openttd-<version>-plan9-amd64.tgz` (9front's is `-9front-amd64`): the binary 9legacy's
compilers built (`obj.9legacy`), the same data and mkfile as 9front's bundle, README.Plan9 naming the system.
`bundletest.rc` (`script=test/vm/bundletest9legacy.rc ./run9legacy.sh`) unpacks it in a fresh home, installs it with
`mk install` and plays 100 ticks with the installed binary: it found its data and saved on exit.

For 386, `sys=9legacy arch=386 ../dist/bundle.sh` makes
`openttd-<version>-plan9-386.tgz` from the 386 build (`8.openttd`, from
`../work/386/tu/obj.9legacy`); the bundle's mkfile installs
`$O.openttd` in `$home/bin/$objtype`, so the same mkfile serves both.
`arch=386 script=test/vm/bundletest9legacy.rc ./run9legacy.sh` checks it as for
amd64: installed, 100 ticks played, saved on exit (and amd64's again, with
the mkfile changed).
