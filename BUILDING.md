# Building, testing and bundling by hand

Step-by-step commands for building the translated OpenTTD, rebuilding it after a
change without redoing everything, testing it on 9front and 9legacy, and making
the bundles. The why behind each step is in `doc/plan.md` and the other docs in `doc/`;
this file is only the how.

The toolchain image (image/Dockerfile, doc/image.md) holds what section 1
installs, and its `bin/check.sh` runs sections 2 and 3 and the gates of
section 5; the commands below work the same inside it.

Everything on the Linux side runs in WSL2 (Ubuntu 24.04 or 26.04) or on Linux,
from a checkout of this repository. Paths below are relative to the checkout's
top. Each script's own header comment lists its settings (environment variables
such as `ticks=`, `gui=`, `keep=`).

## The pipeline in one picture

```
bin/setupottd.sh       OpenTTD 15.3, zlib, xz, FreeType, OpenGFX/SFX/MSX
                       -> work/
test/gate/ref.sh       the stock build, the reference
                       -> work/build-ref/openttd
bin/prep.sh            the OpenTTD fork's plan9-<tag>
                       -> work/src-p9/
tr/bitcode.sh          each unit to LLVM bitcode (CMake, bin/p9cmake)
                       -> work/build-p9/
tr/translate.sh        the units listed, zlib and liblzma to bitcode
                       -> work/tr/ir/
tr/buildtu.sh          each unit to C, then goken's 6c on Linux
                       -> work/tu/
test/vm/run9front.sh   boots 9front, mk SYS=9front, runs the tests
                       -> work/tu/obj.9front/6.openttd
test/vm/run9legacy.sh  boots 9legacy, mk SYS=9legacy (with build9legacy.rc)
                       -> work/tu/obj.9legacy/6.openttd
dist/bundle.sh         binary bundle
                       -> work/bundle/openttd-15.3-*-amd64.tgz
dist/srcbundle.sh      source bundle
                       -> work/srcbundle/openttd-15.3-src.tgz
```

Every step after setup leaves a file's time alone when its content did not
change, so the next step redoes only what changed. That is what makes a rebuild
after a small change take minutes instead of the 40 or so a full rebuild takes.
Read "Rebuilding" before editing anything.

## 1. Once per machine

Needs sudo (apt), about 10 GB of disk, and KVM for the VMs (`/dev/kvm` writable;
without KVM QEMU falls back to TCG, which is far slower).  Or none of
this: the toolchain image has it all, and `bin/check.sh` in it runs
sections 2 and 3 and the gates (doc/image.md).

```
# clang/LLVM 17, libc++ 17, llvm-cbe (the fork, pinned), libc++ sources
bin/setup.sh
# goken9cc: Plan 9's 6c/6l hosted on Linux (~10 min)
bin/setupgoken.sh
# plan9port, pinned, in ~/plan9 or $PLAN9 (~10 min)
bin/setupp9p.sh
# 9front 11952 root, kernel and u9fs in ~/9front (rel=... for another)
bin/setup9front.sh
# its VM, p9vm's instance ottdf (again after p9vm changes)
bin/setupvm.sh 9front
```

Also needed, not installed by the scripts (plan9port's `mk` drives the
unit-by-unit build on Linux, and its `9p` is used by `test/vm/vmfs`):

- `socat` (QEMU monitor: GUI input), `rsync`, `bc`, `nc` (`test/vm/vmsh`);
  `xdotool` for the plan9port GUI loop (`test/p9p/run.sh`).
- p9vm (https://github.com/yrk-lab/p9vm) in `~/p9vm` (or `$p9vm`): it boots
  the VMs, as its instances `ottdf` (9front, root `~/9front/root`) and
  `ottdl` (9legacy, root `work/9legacy/root`, see 5.2), which
  `bin/setupvm.sh 9front` and `9legacy` make (again after p9vm
  changes: it removes the old one first).  `git clone https://github.com/yrk-lab/p9vm ~/p9vm`.

## 2. Once per OpenTTD release

```
# sources and data into work/; tag=15.3 is the pins file's
bin/setupottd.sh
# the stock build: work/build-ref/openttd
test/gate/ref.sh
# the reference saves, work/gate/ref/{world,regression}.sav
test/gate/gate.sh run work/build-ref/openttd ref
```

The reference saves are what every other build is compared with (`gate.sh cmp
ref <name>`). They are played for 100000 ticks; any test run must use the same
number of ticks or its saves will differ.

Do not run `setupottd.sh` again without a reason: it exports `src-ref` afresh, and
although file times come from the release's commit, there is nothing to gain.

## 3. First full build (Linux side, about 40 minutes with the 9front compile)

```
# work/src-p9: the fork's plan9-15.3 branch
bin/prep.sh
# every unit to bitcode with the bitcode toolchain: work/build-p9
# (also the data dirs and compile_commands.json)
tr/bitcode.sh
# the units listed in work/tr/ir (plus zlib and liblzma)
tr/translate.sh
# every unit to C in work/tu, and the goken build
# work/tu/obj.goken/6.openttd
tr/buildtu.sh
```

Quick check on Linux, no VM (goken's 6c, Linux ELF; a few minutes):

```
test/gate/gate.sh run work/tu/obj.goken/6.openttd goken
# world: same, regression: same
test/gate/gate.sh cmp ref goken
```

`sys="goken linux" tr/buildtu.sh` also builds `obj.linux/o.openttd` (gcc and
glibc), which `test/p9p/run.sh` runs in a plan9port window for the video
driver's fast loop.

## 4. Rebuilding after a change

The rule: change files only through the scripts, and never touch every source
"to be safe". A full rebuild is about 40 minutes; an incremental one is the
changed units plus the link (on 9front a one-file change is about 7 minutes from
boot to results).

What to run for each kind of change, and what it rebuilds:

- A `.cpp` changed on the fork's plan9 branch (commit on its topic branch,
  merge into plan9-<tag> in `work/openttd`): run `bin/prep.sh`,
  `tr/bitcode.sh`, `tr/translate.sh`, `tr/buildtu.sh`, then the
  VM. Rebuilds that unit.
- A header on the plan9 branch: the same. Rebuilds the units that include
  it (every unit for `stdafx.h` and what it includes).
- The hand-written runtime (`rt/*.c`, `rt/eh/*.c`): only the VM
  (`test/vm/run9front.sh`, `test/vm/run9legacy.sh`); `tr/buildtu.sh` first for
  the goken build. Rebuilds that object, and the link.
- A runtime header (`rt/*.h`, `rt/eh/*.h`): the same. Rebuilds the
  runtime objects and the link.
- The translator (`tr/*`, llvm-cbe):
  `tr/buildtu.sh`, then the VM. Every unit is translated again, but only C
  files whose text changed are written, so only those are compiled again.
- Nothing: anything you run finds everything up to date (ninja, mk).

How it stays incremental:

- `prep.sh` checks the branch out into `src-p9` with an index of its own, so
  git writes only the files whose text changed; the rest keep their times.
- `bitcode.sh` builds with ninja, whose dependency records recompile a
  unit when its source or any header it includes changed, or its command.
  `tr/bcc`, the compiler of the toolchain (`tr/plan9.cmake`), writes
  bitcode where CMake expects an object.
- `buildtu.sh` (`trans.mk`) translates the units whose bitcode changed and
  writes a unit's `.c` only if its text changed; `mk` compiles only `.c` files
  newer than their objects. Each system has its own object directory
  (`obj.goken`, `obj.linux`, `obj.9front`, `obj.9legacy`), so building one never
  dirties another.

Things that cause a full rebuild, and so should be avoided unless meant: `touch`
on sources or headers included everywhere (`stdafx.h`), deleting
`work/build-p9` or `work/tu`, and a change to the translator's flags
(`tr/bcc`, `bin/p9cmake`, `bin/defs.sh`).

## 5. Testing

The gate: both scenarios (`world`, a new game from a fixed seed; `regression`,
upstream's test save) are played for 100000 ticks with the null video driver and
saved on exit; the saves, normalized, must be byte-identical to the reference
build's. The VM scripts compare them for you and print `world: same` /
`regression: same`.

Only one VM runs at a time: the 9front and 9legacy VMs use the same host ports
(17019 for vmsh, 13979 for the game). Check that none is running (`pgrep -af
qemu`) before starting one.

### 5.1 9front

```
test/vm/run9front.sh
```

It translates the socket tests, boots 9front 11952 diskless under QEMU/KVM with
this repository mounted on `/n/ottd`, and runs `test/vm/build9front.rc` there,
which:

- builds FreeType (in a copy, `work/freetype9f`) and checks its struct
  layout against the translation's (`freetype: layout same`);
- runs `mk SYS=9front` in `work/tu` (objects in `obj.9front`; first time
  about 10 minutes to compile and 6 to link with two jobs, afterwards only what
  changed);
- runs the socket tests, `openttd -h`, the gate, a dedicated server that the
  stock Linux build joins as a client, and checks that the game quits on an
  interrupt and leaves nothing behind.

Results: printed at the end, and in `work/9f/results.txt`; the console in
p9vm's `work/ottdf/console`. The default is `ticks=100000`; don't lower it for a
gate run (the saves would not match the reference).

Useful settings (more in the script's header):

```
# the VM stays up afterwards: test/vm/vmsh is rc in it, test/vm/vmfs its
# namespace
keep=1 test/vm/run9front.sh
# ...and this ends it
test/vm/vmsh 'echo reboot >/dev/reboot'
# just the socket tests (under 2 minutes)
only=net test/vm/run9front.sh
# the game on the screen, screenshots in work/9front-screen.*.png
ticks=100 gui=1 guishots="20 40" test/vm/run9front.sh
```

The GUI tests with scripted input (`guiinput=test/gui/*.input`) are listed in
`doc/drivers.md`; use `ticks=100` with them, as there, since they are not gate
runs.

### 5.2 9legacy

Once: the root tree. `run9legacy.sh` expects 9legacy's CD image unpacked in
`work/9legacy/root`, with the amd64 terminal kernel at
`work/9legacy/root/amd64/9k10f.elf`. p9vm's setup makes it, loop-mounting the
image (sudo), which keeps the files' modes; u9fs serves them to the VM:

```
w=work/9legacy
mkdir -p $w/dl
curl -fL -o $w/dl/9legacy.iso.bz2 http://9legacy.org/download/9legacy.iso.bz2
# the image is rebuilt now and then: 72b46258... as fetched on
# 2026-12-10, fb7e5c9e... on 2026-11-26; both pass the gates
sha256sum $w/dl/9legacy.iso.bz2
bunzip2 -k $w/dl/9legacy.iso.bz2 && mv $w/dl/9legacy.iso $w/
# the whole tree, about 800 MB
root=$PWD/$w/root iso=$PWD/$w/9legacy.iso ~/p9vm/bin/setup 9legacy
bin/setupvm.sh 9legacy
```

A tree unpacked by 7z has no exec modes, which u9fs needs: make it again
as above.

Then:

```
script=test/vm/build9legacy.rc timeout=7200 test/vm/run9legacy.sh
```

`script` is a path in the repository; without it the VM only runs `test/vm/probe.rc`
(what the system has). `timeout` is how long QEMU may run, in seconds: its
default, 600, is enough for an incremental build but not for the first (`mk
SYS=9legacy` of every unit), so give more the first time.

`build9legacy.rc` builds FreeType (in its own tree, `work/freetype`) and the
game with 9legacy's 6c (`obj.9legacy`), plays the gate's scenarios (`ticks`,
default 100000), runs the thread test t2 ten times and a dedicated server that
the stock client joins; `run9legacy.sh` then compares the saves with the
reference. Output in `work/9legacy/out.txt` and printed; the console in
p9vm's `work/ottdl/console`. `keep=1` keeps the VM up for
`vmport=17020 test/vm/vmsh`. GUI runs as in `doc/9legacy.md` (`gui=1 ...`).

### 5.3 Smaller tests

```
# the C++ feature tests, each one unit, through goken's 6c
test/unit/one.sh
# goken's CompCert benchmarks (ISO C) the same way
test/unit/compcert.sh
# the unit-by-unit tests (t2: threads) on goken and Linux
test/unit/tu.sh
# the socket tests with plan9port
test/unit/net.sh
```

### 5.4 The second front end, EDG (cxx=edg)

The default pipeline translates C++ through clang and llvm-cbe (`cxx=cbe`). The
second one has EDG's C++ front end, cpfe, write C directly (`edg/`). It
uses the same OpenTTD source, the same Plan 9 glue (`rt/`) and the same tests
on 9front. It is amd64 and 9front only, and slower to run (see below), so
`cbe` stays the default; `cxx=edg` is a cross-check of the translation.

```
# once per machine, after bin/setup.sh: edg9 and EDG (with edg9's
# patches, yrk-lab/edgcpp) at the pins' revisions, cpfe, libc++'s headers
bin/setupedg.sh
# after tr/bitcode.sh (its compile_commands.json lists the units):
# every unit to C in work/edg/out/amd64, about 8 minutes on 16 processors
edg/build.sh
# build on 9front (objects in work/edg/obj.9front) and run the tests,
# the gate included; the socket tests are the cbe runtime's and skipped
cxx=edg test/vm/run9front.sh
```

`edg/build.sh` runs `edg/translate.py` for the game, EDG's runtime (`-rt`),
libc++ (`-lib`) and zlib and liblzma (`-c`), then `edg/prelink.py`, which
gives each template instance that some unit uses and no unit defines to one
unit that instantiates it (6l has no COMDAT), then `edg/stage.py`.
`edg/gkcheck.py` compiles the C with goken's 6c on Linux, a quick check before
the VM. cpfe runs with its inliner, except for `src/main_gui.cpp` and
`src/toolbar_gui.cpp` (`NOINLINE` in `edg/translate.py`): inlined, their
hotkey lists' initializers are one expression of more than the 500 comma
operands 6c takes ("comma list overflow"). At the gate's 100000 ticks the EDG
build took 9.0 s for the world scenario and 11.4 s for regression, against
8.2 s and 9.6 s for cbe's; without the inliner, 10.5 s and 13.6 s (one
boot, the three builds interleaved, medians of three). Its `6.openttd` is
335 MB (345 MB without the inliner), cbe's 50 MB.

### 5.5 cxx=edg on 9front itself

With a cpfe built for Plan 9 (edg9's `doc/native.md`), the translation runs
on 9front too, and no Linux machine is needed after the first build. What
stays from Linux is what clang makes: `work/build-p9/generated` and
`work/build-p9/lang` (copy them over), and the list of the game's units,
kept in the repository as `edg/plan9/units.game`. It needs:

- cpfe in `$home/bin/$objtype`, and the 6c, 6l and ar that know DUPOK
  (edg9's `doc/system.md`);
- edg9 at c95584f, as it builds `mk 'dupok=1'` (newer than the pins'
  edg9rev, which is for the prelinked Linux build; later ones have their
  C headers and runtime in cxx9, which this build does not use yet), EDG
  with edg9's patches, libc++ 17's headers as edg9's `libcxx/mkfile`
  installs them, and an llvm-project tree at llvmorg-17.0.6 for libc++'s
  sources;
- in `work/`: `src-p9` (the fork at the pins' revision), `zlib` and `xz`
  (their pinned releases), as `bin/setupottd.sh` lays them out; `hget` of
  GitHub's tar.gz archives does;
- FreeType built natively by its own mkfile (`builds/plan9`).
  `edg/plan9/ft9.rc`, which `translate.mk` runs, makes `work/ft9` from
  its headers as `sysroot/ft9.sh` does on Linux: cpfe's long is 64 bits,
  6c's 32, and the game's calls into FreeType must agree with the library.

```
# in the repository's root; paths where they differ from work/'s
mk -k -f edg/plan9/translate.mk 'E9='$home/src/edg9 'EDG='$home/src/edg \
	'LIBCXX='$home/lib/libcxx17 'LLVM='$home/src/llvm-project \
	'FT='$home/src/freetype-2.15.0
# then the same build as above, from the translated C
r=`{pwd}
mkdir -p work/edg/obj.9front
cd work/edg/obj.9front
mk -f $r/edg/plan9/mkfile 'R='$r 'E9='$home/src/edg9 \
	'FT='$home/src/freetype-2.15.0
# as $home/bin/$objtype/openttd; its data (lang and baseset, as a
# bundle has them) in $home/lib/openttd
mk -f $r/edg/plan9/mkfile 'R='$r 'E9='$home/src/edg9 \
	'FT='$home/src/freetype-2.15.0 install
```

`mk install` puts the game in the user's home unless BIN names another
directory; `'BIN=/'$objtype/bin/games` installs it for every user, with
the data in /sys/lib/openttd.

(rc reads `=` in an argument as an assignment: hence the quotes.)

Here each unit puts out the template instances it uses under
`#pragma dupok` (`--kencc_dupok --instantiate used`) and 6l keeps one copy,
so `edg/prelink.py` is not needed. For the same reason libc++'s
`functional.cpp` is left out: it is only bad_function_call's destructor,
which each unit that uses the class defines as well. `edg/plan9/cpfe.rc`
writes a unit's C only once it is whole, so a stopped `mk` can be started
again and goes on where it was.

On a 2011 laptop (2 cores, 4 threads), one cpfe at a time, paused
whenever a core reached 80 C, the translation took about 100 minutes and
the build with 6c and 6l about 5; `6.openttd` is 140 MB. The gate's world
scenario (seed 1234567, 2000 ticks, as `test/arm/game.rc` plays it) left
a save that `test/gate/savenorm.py` makes identical to the cbe build's.

## 6. Bundles

All three are made on Linux from what the VMs built; the version in the names is
the release's (`work/ottdrev`). A bundle records this repository's
commit, with "(with uncommitted changes)" if the tree is dirty: commit first.

### 6.1 Binary, 9front

```
# if obj.9front/6.openttd is not current
test/vm/run9front.sh
# work/bundle/openttd-15.3-9front-amd64.tgz
dist/bundle.sh
```

Check it on 9front (unpacked in a fresh home, run in place and installed with
`mk install`):

```
keep=1 test/vm/run9front.sh
# logs and screenshots in work/bundle/bundle-*
test/vm/vmsh 'rc /n/ottd/test/vm/bundletest.rc'
test/vm/vmsh 'echo reboot >/dev/reboot'
```

### 6.2 Binary, 9legacy

```
# if obj.9legacy/6.openttd is not current
script=test/vm/build9legacy.rc test/vm/run9legacy.sh
# work/bundle/openttd-15.3-plan9-amd64.tgz
sys=9legacy dist/bundle.sh
script=test/vm/bundletest9legacy.rc test/vm/run9legacy.sh
```

`bundletest9legacy.rc` unpacks it in a fresh home, installs it with `mk install` and
plays 100 ticks with the installed binary.

### 6.3 Source

```
# the generated C must be current
tr/buildtu.sh
# work/srcbundle/openttd-15.3-src.tgz
dist/srcbundle.sh
```

The bundle is the generated C (`tu/`), the hand-written runtime, FreeType's
source, the data and a plain `mkfile`: on Plan 9, `mk` builds it and `mk
install` installs it (`README.Plan9` in the bundle).

Check it: the test unpacks it in the VM, runs `mk` (a build from nothing: about
42 minutes on 9front), plays the gate's scenarios and installs it.

```
script=test/vm/srctest.rc test/vm/run9front.sh
script=test/vm/srctest.rc timeout=7200 test/vm/run9legacy.sh

# the saves against the reference (sys: 9front or 9legacy)
sys=9front
mkdir -p work/gate/src$sys
for s in world regression; do
	python3 test/gate/savenorm.py work/srcbundle/t.$sys/out/$s.sav work/gate/src$sys/$s.sav
done
test/gate/gate.sh cmp ref src$sys
```

## 7. When something goes wrong

- A script stops with `no ...: run X.sh`: run X first (the order in section 3).
- `work/build-p9.log`, `work/build-ref.log`: the bitcode and the
  reference builds' logs.
- In the VMs: `work/9f/mk.log` and `ft.log` (9front),
  `work/9legacy/out/mk.log` and `ft.log` (9legacy); the build scripts print the
  last lines of a failed `mk`.
- A gate `DIFFERENT` at a few offsets after a short run: check `ticks` (the
  reference is 100000).
- A GUI run that faults leaves the stack in `work/9f/gui/stack`.
- To look inside a running 9front VM: `test/vm/vmsh ps`, `test/vm/vmfs read
  /dev/kmesg`, the QEMU monitor at p9vm's `work/ottdf/mon` (`screendump x.ppm`).
