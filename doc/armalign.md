# Unaligned accesses on the Pi: a study, not adopted

A record, of a part of the 32-bit ARM port. Since then the translation
moved to clang's own Plan 9 target and the C library to cxx9: the
scripts and files of rt/ named here are in the history (tag v0.3), 386
and ARM are not built, and translator.md describes what there is now.

2026-12-10.  Whether `lower.py --strict-align` (now llvm-cbe's
-cbe-plan9-strict-align), which makes llvm-cbe's
under-aligned loads and stores byte-wise on arm, could be narrowed to
what the hardware faults on.  It was tried (1a07119), measured and
reverted: no speed gain.  What was learnt is kept here.

## What a Pi does

A Cortex-A53 Pi (a Pi 3 by its CPU, 1.2 GHz) with 32-bit 9legacy, a
probe built with its own 5c and 5l -f, each case caught with notify:

| Access (5c instruction) | Offset | Result |
|---|---|---|
| u16 load, store (MOVH) | +1 | right value, no fault |
| u32 load, store (MOVW) | +1, +2, +3 | right value, no fault |
| vlong load (MOVM, an LDM) | +1, +2 | sys: alignment |
| vlong store (two MOVW) | +1, +2 | right value |
| vlong load, store | +4 (word, not 8) | right value |
| double (MOVD, VFP) | +4 | right value |
| double (MOVD, VFP) | +1 | sys: alignment |
| float (MOVF, VFP) | +1, +2 | sys: alignment |

Neither 9legacy's nor 9front's bcm kernel sets SCTLR.A: armv7.s never
uses CpCalign (arm.h defines it), and CpCsbo sets U (bit 22).  Both
trap.c turn an alignment fault into the note `sys: alignment`.

32 MB of word loads: aligned 80 ms, unaligned 82 ms, through the
byte-wise accessor 256 ms.  An unaligned word costs nothing on the
A53; the accessor costs about 3x.

## Where 5e differs

9front's 5e faults on every unaligned LDR, STR, LDRH and STRH (arm.c
evenaddr), where the Pi does them.  So it is stricter than this
hardware: code that passes under 5e runs on the Pi, not always the
other way round.  It likely follows other ARM machines, and is left as
it is.  A patch making it do unaligned single loads and stores (LDM,
STM, LDREX, VFP and loads of the PC still faulting) gave the Pi's table
case for case; it is in 1a07119 if ever wanted.

## The generated C

1427 byte-wise accessor uses in 126 of arm's units: u16 98 loads and
189 stores, u32 416 and 465, u64 72 and 197.  Most are in engine_gui,
libc++'s string and locale, and saveload; none in the blitters, gfx,
the sprite cache or the video driver.

Narrowed to 64-bit below word alignment (`--strict-align=64`, as two
word moves), 269 remained in 42 units, and the binary was 61 KB smaller
(45,816,023 against 45,877,687 bytes).

## Measured

The 1000-tick gate on the Pi with its data on the Pi (pi.rc
`pidata=`), back to back, user/sys/real seconds:

| Run | Build | world | regression |
|---|---|---|---|
| 1 | all byte-wise | 8.72 / 1.49 / 12.22 | 8.12 / 1.22 / 11.44 |
| 2 | 64-bit only | 8.49 / 1.96 / 13.38 | 8.06 / 1.36 / 11.27 |
| 3 | all byte-wise | 8.79 / 1.76 / 13.52 | 8.10 / 1.34 / 11.38 |
| 4 | 64-bit only | 8.70 / 1.92 / 13.48 | 8.05 / 1.32 / 11.38 |

Within 2%, both ways: noise.  The accessors are off the per-tick path
and out of the drawing code.  All saves identical to native.

## Decision

Not adopted: no speed gain; 61 KB and simpler C do not pay for a
second lowering mode and a 5e patch.  `--strict-align` stays as it is.

## Found on the way

The Pi's gate was slow (390 s for 1000 ticks) only because the game
read its data through drawterm's /mnt/term from the host: with the
data on the Pi it takes about 12 s, and 100000 ticks 76 s (world) and
135 s (regression).  pi.rc's `pidata=` copies the data first.

The GUI's frame rate on the Pi (about 24 fps at 640x480) goes to
drawing (about 40 ms a frame) and the video driver's output (about
30 ms), not to alignment: a follow-up.
