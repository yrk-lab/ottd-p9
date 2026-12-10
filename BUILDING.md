# Building, testing and bundling by hand

Step-by-step commands for building the translated OpenTTD, rebuilding it after a
change without redoing everything, testing it on 9front and 9legacy, and making
the bundles. The why behind each step is in `PLAN.md` and the phase READMEs;
this file is only the how.

Everything on the Linux side runs in WSL2 (Ubuntu 24.04 or 26.04) or on Linux,
from a checkout of this repository. Paths below are relative to the checkout's
top. Each script's own header comment lists its settings (environment variables
such as `ticks=`, `gui=`, `keep=`).

## The pipeline in one picture

```
phase1/setup.sh        OpenTTD 15.3, zlib, xz, FreeType, OpenGFX/SFX/MSX
                       -> phase1/work/
phase1/build_ref.sh    the stock build, the reference
                       -> phase1/work/build-ref/openttd
phase1/prep.sh         the OpenTTD fork's plan9-<tag>
                       -> phase1/work/src-p9/
phase1/build_p9.sh     clang 17 + libc++ native build, compile_commands
                       -> phase1/work/build-p9/
phase1/translate.sh ir each unit to LLVM bitcode
                       -> phase1/work/tr/ir/
phase2/buildtu.sh      each unit to C, then goken's 6c on Linux
                       -> phase2/work/tu/
phase2/run9front.sh    boots 9front, mk SYS=9front, runs the tests
                       -> phase2/work/tu/obj.9front/6.openttd
phase5/run9legacy.sh   boots 9legacy, mk SYS=9legacy (with build.rc)
                       -> phase2/work/tu/obj.9legacy/6.openttd
phase3/bundle.sh       binary bundle
                       -> phase3/work/openttd-15.3-*-amd64.tgz
phase6/srcbundle.sh    source bundle
                       -> phase6/work/openttd-15.3-src.tgz
```

Every step after setup leaves a file's time alone when its content did not
change, so the next step redoes only what changed. That is what makes a rebuild
after a small change take minutes instead of the 40 or so a full rebuild takes.
Read "Rebuilding" before editing anything.

## 1. Once per machine

Needs sudo (apt), about 10 GB of disk, and KVM for the VMs (`/dev/kvm` writable;
without KVM QEMU falls back to TCG, which is far slower).

```
# clang/LLVM 17, libc++ 17, llvm-cbe (pinned, patched), libc++ sources
phase0/setup.sh
# goken9cc: Plan 9's 6c/6l hosted on Linux (~10 min)
phase0/plan9/setup_goken.sh
# 9front 11952 root, kernel and u9fs in ~/9front (rel=... for another)
phase0/plan9/setup_9front.sh
# its VM, p9vm's instance ottdf (again after p9vm changes)
phase0/plan9/setup_vm.sh 9front
```

Also needed, not installed by the scripts:

- plan9port in `~/plan9` (or `$PLAN9`): its `mk` drives the unit-by-unit build
  on Linux, and its `9p` is used by `phase2/vmfs`.
- `socat` (QEMU monitor: GUI input), `rsync`, `bc`, `nc` (`phase2/vmsh`);
  `xdotool` for the plan9port GUI loop (`phase3/run_p9p.sh`).
- p9vm (https://github.com/yrk-lab/p9vm) in `~/p9vm` (or `$p9vm`): it boots
  the VMs, as its instances `ottdf` (9front, root `~/9front/root`) and
  `ottdl` (9legacy, root `phase5/work/root`, see 5.2), which
  `phase0/plan9/setup_vm.sh 9front` and `9legacy` make (again after p9vm
  changes: it removes the old one first).  `git clone https://github.com/yrk-lab/p9vm ~/p9vm`.

## 2. Once per OpenTTD release

```
cd phase1
# sources and data into work/; tag=15.3 is common.sh's default
./setup.sh
# the stock build: work/build-ref/openttd
./build_ref.sh
# the reference saves, out/ref/{world,regression}.sav
./gate.sh run work/build-ref/openttd ref
```

The reference saves are what every other build is compared with (`gate.sh cmp
ref <name>`). They are played for 100000 ticks; any test run must use the same
number of ticks or its saves will differ.

Do not run `setup.sh` again without a reason: it exports `src-ref` afresh, and
although file times come from the release's commit, there is nothing to gain.

## 3. First full build (Linux side, about 40 minutes with the 9front compile)

```
cd phase1
# work/src-p9: the fork's plan9-15.3 branch
./prep.sh
# native clang 17 + libc++ build: work/build-p9
# (also the data dirs and compile_commands.json)
./build_p9.sh
# every unit to bitcode: work/tr/ir (plus zlib and liblzma)
./translate.sh ir
cd ../phase2
# every unit to C in work/tu, and the goken build
# work/tu/obj.goken/6.openttd
./buildtu.sh
```

Quick check on Linux, no VM (goken's 6c, Linux ELF; a few minutes):

```
cd phase1
./gate.sh run ../phase2/work/tu/obj.goken/6.openttd goken
# world: same, regression: same
./gate.sh cmp ref goken
```

`sys="goken linux" phase2/buildtu.sh` also builds `obj.linux/o.openttd` (gcc and
glibc), which `phase3/run_p9p.sh` runs in a plan9port window for the video
driver's fast loop.

## 4. Rebuilding after a change

The rule: change files only through the scripts, and never touch every source
"to be safe". A full rebuild is about 40 minutes; an incremental one is the
changed units plus the link (on 9front a one-file change is about 7 minutes from
boot to results).

What to run for each kind of change, and what it rebuilds:

- A `.cpp` changed on the fork's plan9 branch (commit on its topic branch,
  merge into plan9-<tag> in `phase1/work/openttd`): run `phase1/prep.sh`,
  `phase1/build_p9.sh`, `phase1/translate.sh ir`, `phase2/buildtu.sh`, then the
  VM. Rebuilds that unit.
- A header on the plan9 branch: the same, but see "A header, narrowed to its includers"
  below. Rebuilds every unit unless you narrow it.
- The hand-written runtime (`phase0/plan9/*.c`, `phase0/eh/*.c`): only the VM
  (`phase2/run9front.sh`, `phase5/run9legacy.sh`); `phase2/buildtu.sh` first for
  the goken build. Rebuilds that object, and the link.
- A runtime header (`phase0/plan9/*.h`, `phase0/eh/*.h`): the same. Rebuilds the
  runtime objects and the link.
- The translator (`phase0/plan9/lower.py`, `phase0/tu/*`, llvm-cbe):
  `phase2/buildtu.sh`, then the VM. Every unit is translated again, but only C
  files whose text changed are written, so only those are compiled again.
- Nothing: anything you run finds everything up to date (mk, ir.py).

How it stays incremental:

- `prep.sh` checks the branch out into `src-p9` with an index of its own, so
  git writes only the files whose text changed; the rest keep their times.
- `translate.sh ir` (`ir.py`) recompiles a unit when its source is newer than
  its bitcode, when its compile command changed, or when any of the program's
  headers (`build-p9/hfiles`, CMake's list) is newer: it does not know which
  units include which header, so it does them all, as an mkfile's `HFILES`.
- `buildtu.sh` (`trans.mk`) translates the units whose bitcode changed and
  writes a unit's `.c` only if its text changed; `mk` compiles only `.c` files
  newer than their objects. Each system has its own object directory
  (`obj.goken`, `obj.linux`, `obj.9front`, `obj.9legacy`), so building one never
  dirties another.

Things that cause a full rebuild, and so should be avoided unless meant: `touch`
on sources or headers, deleting `phase1/work/tr`, `phase1/work/build-p9` or
`phase2/work/tu`, an edit of a header in a patch, and a change to `ir.py`'s
flags.

### A header, narrowed to its includers

`ir.py` redoes every unit when a header changes (over 500 units: the full ~40
minutes). When the header is included by only some units, this does only those.
It relies on ninja's dependency records from `build_p9.sh`, so run it right
after `build_p9.sh`. If the header is part of the precompiled header (`stdafx.h`
or anything it includes), every unit includes it: skip this and let `ir.py` do
them all.

```
cd phase1
./prep.sh && ./build_p9.sh
# the header, as it is under work/src-p9
h=src/console_func.h

# 1. the units that include it, from ninja's records (object -> source)
ninja -C work/build-p9 -t deps | awk -v h="/$h" '
	/^[^ ].*: #deps/ { o = $1; sub(/:$/, "", o) }
	/^    / && o !~ /openttd_test/ && length($1) >= length(h) &&
	    index($1, h) == length($1) - length(h) + 1 { print o }' |
	sed -n 's,.*\.dir/src/\(.*\)\.o$,\1,p' | sort -u >/tmp/units
wc -l </tmp/units

# 2. drop their bitcode, so ir.py compiles them again
sed 's,^,work/tr/ir/,; s,$,.bc,' /tmp/units | xargs rm -f

# 3. give the header a time older than all the bitcode,
#    so ir.py does not take it for new
t=$(find work/tr/ir -name '*.bc' -printf '%T@\n' | sort -n | sed 1q)
touch -d "@$(echo "$t - 1" | bc)" "work/src-p9/$h"

# "ir: N units, M compiled now": M should be the count above
./translate.sh ir
cd ../phase2 && ./buildtu.sh
```

Step 3 only changes the time of `src-p9`'s copy; the next `prep.sh` keeps it
while the branch's text stays the same. If `M` comes out as every unit, a header
is still newer than the bitcode: find it with `find work/src-p9 -newer
work/tr/ir/flags.txt -name '*.h*'`.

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
cd phase2
./run9front.sh
```

It translates the socket tests, boots 9front 11952 diskless under QEMU/KVM with
this repository mounted on `/n/ottd`, and runs `build.rc` there, which:

- builds FreeType (in a copy, `phase1/work/freetype9f`) and checks its struct
  layout against the translation's (`freetype: layout same`);
- runs `mk SYS=9front` in `phase2/work/tu` (objects in `obj.9front`; first time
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
# the VM stays up afterwards: ./vmsh is rc in it, ./vmfs its namespace
keep=1 ./run9front.sh
# ...and this ends it
./vmsh 'echo reboot >/dev/reboot'
# just the socket tests (under 2 minutes)
only=net ./run9front.sh
# the game on the screen, screenshots in work/9front-screen.*.png
ticks=100 gui=1 guishots="20 40" ./run9front.sh
```

The GUI tests with scripted input (`guiinput=../phase3/*.input`) are listed in
`phase3/README.md`; use `ticks=100` with them, as there, since they are not gate
runs.

### 5.2 9legacy

Once: the root tree. `run9legacy.sh` expects 9legacy's CD image unpacked in
`phase5/work/root`, with the amd64 terminal kernel at
`phase5/work/root/amd64/9k10f.elf`. p9vm's setup makes it, loop-mounting the
image (sudo), which keeps the files' modes; u9fs serves them to the VM:

```
cd phase5
mkdir -p work/dl
curl -fL -o work/dl/9legacy.iso.bz2 http://9legacy.org/download/9legacy.iso.bz2
# fb7e5c9e... for the 2026-11-26 image
sha256sum work/dl/9legacy.iso.bz2
bunzip2 -k work/dl/9legacy.iso.bz2 && mv work/dl/9legacy.iso work/
# the whole tree, about 800 MB
root=$PWD/work/root iso=$PWD/work/9legacy.iso ~/p9vm/bin/setup 9legacy
../phase0/plan9/setup_vm.sh 9legacy
```

A tree unpacked by 7z has no exec modes, which u9fs needs: make it again
as above.

Then:

```
cd phase5
script=phase5/build.rc timeout=7200 ./run9legacy.sh
```

`script` is a path in the repository; without it the VM only runs `probe.rc`
(what the system has). `timeout` is how long QEMU may run, in seconds: its
default, 600, is enough for an incremental build but not for the first (`mk
SYS=9legacy` of every unit), so give more the first time.

`build.rc` builds FreeType (in its own tree, `phase1/work/freetype`) and the
game with 9legacy's 6c (`obj.9legacy`), plays the gate's scenarios (`ticks`,
default 100000), runs the thread test t2 ten times and a dedicated server that
the stock client joins; `run9legacy.sh` then compares the saves with the
reference. Output in `work/out.txt` and printed; the console in
p9vm's `work/ottdl/console`. `keep=1` keeps the VM up for `vmport=17020 ../phase2/vmsh`. GUI runs as
in `phase5/README.md` (`gui=1 ...`).

### 5.3 Smaller tests

```
# the C++ feature tests, each one unit, through goken's 6c
phase0/tu/one.sh
# goken's CompCert benchmarks (ISO C) the same way
phase0/plan9/run_compcert.sh
# the unit-by-unit tests (t2: threads) on goken and Linux
phase0/tu/test.sh
# the socket tests with plan9port
phase0/plan9/run_net.sh
```

## 6. Bundles

All three are made on Linux from what the VMs built; the version in the names is
the release's (`phase1/work/ottdrev`). A bundle records this repository's
commit, with "(with uncommitted changes)" if the tree is dirty: commit first.

### 6.1 Binary, 9front

```
# if obj.9front/6.openttd is not current
phase2/run9front.sh
# phase3/work/openttd-15.3-9front-amd64.tgz
phase3/bundle.sh
```

Check it on 9front (unpacked in a fresh home, run in place and installed with
`mk install`):

```
cd phase2
keep=1 ./run9front.sh
# logs and screenshots in phase3/work/bundle-*
./vmsh 'rc /n/ottd/phase3/bundletest.rc'
./vmsh 'echo reboot >/dev/reboot'
```

### 6.2 Binary, 9legacy

```
# if obj.9legacy/6.openttd is not current
cd phase5 && script=phase5/build.rc ./run9legacy.sh
# phase3/work/openttd-15.3-plan9-amd64.tgz
cd .. && sys=9legacy phase3/bundle.sh
cd phase5 && script=phase5/bundletest.rc ./run9legacy.sh
```

`bundletest.rc` unpacks it in a fresh home, installs it with `mk install` and
plays 100 ticks with the installed binary.

### 6.3 Source

```
# the generated C must be current
phase2/buildtu.sh
# phase6/work/openttd-15.3-src.tgz
phase6/srcbundle.sh
```

The bundle is the generated C (`tu/`), the hand-written runtime, FreeType's
source, the data and a plain `mkfile`: on Plan 9, `mk` builds it and `mk
install` installs it (`README.Plan9` in the bundle).

Check it: the test unpacks it in the VM, runs `mk` (a build from nothing: about
42 minutes on 9front), plays the gate's scenarios and installs it.

```
cd phase2 && script=phase6/srctest.rc ./run9front.sh
cd ../phase5 && script=phase6/srctest.rc timeout=7200 ./run9legacy.sh

# the saves against the reference (sys: 9front or 9legacy)
cd ../phase1
sys=9front
mkdir -p out/src$sys
for s in world regression; do
	python3 savenorm.py ../phase6/work/t.$sys/out/$s.sav out/src$sys/$s.sav
done
./gate.sh cmp ref src$sys
```

## 7. When something goes wrong

- A script stops with `no ...: run X.sh`: run X first (the order in section 3).
- `phase1/work/build-p9.log`, `phase1/work/build-ref.log`: the native builds'
  logs.
- In the VMs: `phase2/work/9f/mk.log` and `ft.log` (9front),
  `phase5/work/out/mk.log` and `ft.log` (9legacy); the build scripts print the
  last lines of a failed `mk`.
- A gate `DIFFERENT` at a few offsets after a short run: check `ticks` (the
  reference is 100000).
- A GUI run that faults leaves the stack in `phase2/work/9f/gui/stack`.
- To look inside a running 9front VM: `phase2/vmsh ps`, `phase2/vmfs read
  /dev/kmesg`, the QEMU monitor at p9vm's `work/ottdf/mon` (`screendump x.ppm`).
