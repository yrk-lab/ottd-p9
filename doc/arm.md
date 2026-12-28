# The 32-bit ARM port: plan

A record, of the 32-bit ARM port. Since then the translation moved to
clang's own Plan 9 target and the C library to cxx9: the scripts and
files of rt/ named here are in the history (tag v0.3), 386 and ARM are
not built, and translator.md describes what there is now.

Status (2026-12-09): started.  The 386 port (#30, cb24f6d) is
merged and sets the pattern.  Issues: #31 (the
parent), #32 (9front), #33 (9legacy).  The emulation findings behind
the test loop are on #31.

Step 1 (below) is done: arch=arm translates with the old APCS, whose
4-byte alignment of 64-bit values is 5c's; tests_tu t1-t3 and the 15
tests/ pass on goken's 5c (5l -f, VFP) under qemu-arm, a quicker loop
than 5e for translation bugs (translator.md, "arm").

Step 2 is done: run5e.sh boots the harness VM and runs tests.rc, which
builds 9front's libraries for arm, 5e with 5e-tsemacquire.diff and
FreeType into work/armrun (bound over /arm/lib and /arm/bin: the shared
root is not written, apart from termrc.local as by every run), then
builds the phase0 trees with 9front's 5c and 5l and runs them under
5e: t1-t3 and the 15 tests/ give the native build's output.  It
took two fixes, which goken under qemu-arm did not show: a new
thread's first frame (thread9f.c: arm's longjmp jumps, it does not
return; cabi.h's Launchwords) and misaligned loads and stores, which
5e faults on (llvm-cbe -cbe-plan9-strict-align: under-aligned
accesses a byte at a time).  The Pi does unaligned 16- and 32-bit
accesses; narrowing -cbe-plan9-strict-align to that gained nothing
(armalign.md).

Steps 3 and 4 are done.  run5e.sh now runs in a p9vm machine, instance
arm9f (arm9l, 9legacy, is made too), its work in work/armrun/arm9f bound
over /arm/lib and /arm/bin by the instance's namespace: the root is
not written.  FreeType's layout for arm is i386's, and 5c's is the
same (sysroot/layoutir.py reads clang's from the IR: there is no ARM
linker here).  arch=arm tr/translate.sh and tr/buildtu.sh
translate and link the game; 5c switches on 32 bits at most, so
llvm-cbe -cbe-plan9-switch32 narrows its 64-bit switches.  Under
qemu-arm the goken build plays the Phase 1 gate (100000 ticks) to the
native build's saves, byte for byte.  game.rc builds the game with
9front's 5c and 5l in arm9f and plays the gate under 5e (1000 ticks):
the saves are the native build's at 1000 ticks.  5e needed a second
patch, 5e-brk.diff: it reallocated its bss block at each brk, which
ran the game out of memory.

Steps 3 and 4 are done.  run5e.sh now runs in a p9vm machine, instance
arm9f (arm9l, 9legacy, is made too), its work in work/armrun/arm9f bound
over /arm/lib and /arm/bin by the instance's namespace: the root is
not written.  FreeType's layout for arm is i386's, and 5c's is the
same (sysroot/layoutir.py reads clang's from the IR: there is no ARM
linker here).  arch=arm tr/translate.sh and tr/buildtu.sh
translate and link the game; 5c switches on 32 bits at most, so
llvm-cbe -cbe-plan9-switch32 narrows its 64-bit switches.  Under
qemu-arm the goken build plays the Phase 1 gate (100000 ticks) to the
native build's saves, byte for byte.  game.rc builds the game with
9front's 5c and 5l in arm9f and plays the gate under 5e (1000 ticks):
the saves are the native build's at 1000 ticks.  5e needed a second
patch, 5e-brk.diff: it reallocated its bss block at each brk, which
ran the game out of memory.

Step 5 and the 9legacy build are done.  gui.sh runs gui.rc in arm9f:
rio, rc, mount, bind, echo and cat built for arm (5e binds /arm/bin
over /bin), the game in an ARM rio, both under 5e, its input and
screendumps through QEMU's monitor.  The title screen is drawn some
20 minutes after the window is up; newgame.input closes the survey
and opens World Generation.  legacy.rc builds the game with
9legacy's own 5c, 5l and ARM libraries in arm9l (atom9arm.c: no
cas32 or cas64 there), and game.rc sys=9legacy plays it under
9front's 5e, which needed two more patches for 9legacy's libc: its
CP15 barriers (5e-cp15.diff) and its nsec system call
(5e-nsec.diff).  Its saves at 1000 ticks are the native build's too.

## On a Pi

The 9legacy build runs on a Raspberry Pi (Cortex-A53, 1.2 GHz) with
9legacy.  pi.sh runs pi.rc there through drawterm (`-O`, the old cpu
protocol, and `-G`, no graphics; the machine in `$cpu`): the gate's
scenarios headless, their saves compared on the host, normalized, with
the native build's.  With the data read through drawterm from the
host, a run is as slow as the host and the network are (1000 ticks in
390 to 650 s); with `pidata=` it is copied to the Pi first, and the
gate at 100000 ticks, the native build's saves the same, takes 76 s
(world) and 135 s (regression), 65 and 124 s of it user time.
play.rc plays the game on the Pi's own console, or headless.

The arm link is 5l's `-f`, VFP floating point: the configurations link
with `$LDARCH`, which arm's mkarch sets.  Without it 9legacy's 5l makes
FPA floating point, which its kernel emulates: the gate's saves were
the same, but the game's GUI was not right (the first dialog the
window's width with a black body, the main menu's buttons dead), and
it was slower.  9front's 5l makes VFP anyway (`-F` for FPA) and takes
`-f` as nothing.  The VFP build plays on the Pi's console: its menus,
dialogs and a new game work.  At 640x480 the game loop keeps up
(13 to 20 ms a tick against 27); drawing and the video driver's output
(about 40 and 30 ms a frame) are what holds the frame rate down.

## The test loop: 5e

32-bit ARM builds are tested with 9front's 5e, a user-mode ARM
emulator whose system calls go to the host kernel, inside the amd64
9front VM the harness already boots.  Checked under 5e (9front
11952): fork, rfork(RFMEM), libthread procs and channels; libc's
atomics under contention, 64-bit acasv/aincv included; semaphores;
TCP; event libdraw; an ARM rio with mouse and keys injected through
QEMU's monitor.  Floating point is bit-identical to amd64.

About 180x slower than native: keep the tests small.  QEMU's raspi
machines cannot boot 9front's or 9legacy's Pi kernels (#31), so the
final checks are on a Pi, or QEMU -M virt with 9front's arm64 image
for 7c.

One gap: tsemacquire, which rt/thread9f.c calls, is
missing in stock 5e (no such syscall 52).  5e-tsemacquire.diff,
here, passes it to the host as semacquire is.

5e binds /arm/bin over /bin, so anything a test execs must exist
for arm, or the run uses 5e -n.  An emulated rio has redraw
glitches: screenshots are approximate.

9legacy's 5c binaries run under 5e against 9front's kernel, not
9legacy's: the 9legacy paths (atomics, keyboard as characters) still
need a check on 9legacy itself.

## What the port needs

As the 386 port (cb24f6d) did; paths are under phase0/:

1. bin/defs.sh: an arm case.
   - O=5 (5c/5l), out=$top/out/arm.
   - Triple armv7-unknown-linux-gnueabihf: hard-float VFP, which
     5c emits.
   - The same ILP32 and 64-bit off_t/time_t flags as 386:
     -D_FILE_OFFSET_BITS=64 -D_TIME_BITS=64.
   - cbeflags found by trying: ARM has more registers than 386, so
     -cbe-split-i64 may not be needed; -cbe-fptoi-via-i64 is checked
     with tests/fptoi.cpp under 5e.
2. plan9/arm/cabi.h, plan9/arm/glibc.names and plan9/arm/mkarch
   (SHIM, RTARCH), from the 386 ones,
   but the layouts differ: ARM EABI aligns 64-bit types to 8 bytes,
   i386 to 4, so glibc's struct offsets and sizes change (FILE,
   struct sigaction, struct stat, struct tm...).  Repeat the 386
   struct layout check against 5c: do 5c's vlong alignment and
   padding match EABI?
3. char signedness: ARM Linux's char is unsigned; check 5c's and
   pass -fsigned-char or -funsigned-char to match.
4. plan9/shim/arm/: stdint.h, stdarg.h, setjmp.h for 5c, as
   plan9/shim/386 for 8c.
5. plan9/rtarm.c: operator new for ILP32 (_Znwj, as 386), and the
   EABI helpers clang's output calls and 5c's libc lacks: __aeabi_*
   (division, uldivmod, the memcpy variants), __aeabi_read_tp.
6. Exceptions (rt/eh): ARM uses EHABI (__aeabi_unwind_cpp_pr*,
   .ARM.exidx), not .eh_frame.  Check what the translated C needs
   from eh.c once llvm-cbe has lowered it; perhaps nothing
   arch-specific, as on 386.
7. Atomics: 9front's arm libc has the 32- and 64-bit ones (aincl,
   acasl, acasv, aincv); they work under 5e.  9legacy's arm libc:
   check for cas64 (atom9.c uses it); 64-bit loads go through a
   compare and swap on 32-bit targets (atom.c, as 386).
8. The FPU mode at start (p9archinit in cabi.h): on 9legacy 386 each
   forked process starts with FPU traps on and thread9f.c copies
   main's setting; check ARM's VFP control register likewise.
9. pmf.py and mkinvoke.py take pointer width and alignments from the
   IR's datalayout: check them on ARM's (i64 and double aligned to 8).
10. Phase 1: irflags/irtarget for arm in bin/ottddefs.sh; out/arm,
   work/arm/tr, work/arm/ft9.

## The harness

- The ARM userland in the harness root: ~/9front's /arm/lib and
  /arm/bin are empty.  Build them once in the VM with objtype=arm:
  /sys/src/lib*, libcomplete for rio, rc and the commands the tests
  exec.  This writes the shared root: only while no other run uses
  it.
- 5e with 5e-tsemacquire.diff, installed in the harness root
  (objtype=amd64).
- The test scripts: for arch=arm, each test binary runs as
  5e ./t.arm.
- GUI smoke tests: 5e /arm/bin/rio -i script from a session with
  /dev/draw, driven by QEMU's monitor (mouse_move, mouse_button,
  sendkey; mouseport=ps2).

## Order of work, after 386

1. defs.sh's arm case, cabi/shim/rt files; the phase0 unit tests
   (tests_tu t1, t2, tests/, 12) built with goken's 5c, as 386 used
   goken's 8c.  The tests that caught 386 bugs: tests_tu/t3,
   double, fptoi.
2. The 5e loop in the harness (the ARM root, the patched 5e); the
   phase0 tests under 5e.
3. The struct layout check against 5c; FreeType (phase 1).
4. Phase 2: translate the translation units and link.
5. A GUI smoke test under an ARM rio in 5e; then a Pi, or QEMU
   -M virt, for speed and the hardware.
