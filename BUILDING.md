# Building, testing and bundling by hand

Step-by-step commands for building the translated OpenTTD, rebuilding it
after a change without redoing everything, testing it on 9front and
9legacy, and making the bundles.  How it works is in doc/translator.md
and the other docs in doc/; this file is only the how.

The toolchain image (image/Dockerfile, doc/image.md) holds what section
1 installs, and its bin/check.sh runs sections 2 and 3 and the gates of
section 5; the commands below work the same inside it.

Everything on the Linux side runs on Ubuntu 24.04 or later, WSL2 too,
from a checkout of this repository.  Paths below are relative to the
checkout's top.  Each script's own header comment lists its settings
(environment variables such as ticks=, gui=, keep=); bin/defs.sh has
those that all share, and pins the versions.

## The pipeline in one picture

	bin/setup.sh		clang, opt, llvm-cbe, cxx9, libc++
				-> work/llvm, work/cxx9, work/root
	bin/setupottd.sh	OpenTTD, zlib, xz, FreeType, base sets
				-> work/
	test/gate/ref.sh	the stock build, the reference
				-> work/build-ref/openttd
	bin/prep.sh		the OpenTTD fork's plan9-<tag>
				-> work/src-p9/
	tr/bitcode.sh		each unit to LLVM IR, by CMake
				-> work/build-p9/
	tr/translate.sh		all of it to C
				-> work/tu/c/
	test/vm/run9front.sh	boots 9front, builds and tests there
				-> work/tu/obj.9front/6.openttd
	test/vm/run9legacy.sh	the same on 9legacy (build9legacy.rc)
				-> work/tu/obj.9legacy/6.openttd
	dist/bundle.sh		binary bundle
				-> work/bundle/
	dist/srcbundle.sh	source bundle
				-> work/srcbundle/

Every step after setup leaves a file's time alone when its content did
not change, so the next step redoes only what changed.

## 1. Once per machine

Needs sudo (apt), about 15 GB of disk, and KVM for the VMs (/dev/kvm
writable; without KVM QEMU emulates, which is far slower).

	# the compilers, about an hour on four processors: clang, opt and
	# llvm-cbe from the forks; cxx9; libc++'s configuration
	bin/setup.sh
	# 9front's root, kernel and u9fs in ~/9front (rel=... for another)
	bin/setup9front.sh
	# its VM, p9vm's instance ottdf (again after p9vm changes)
	bin/setupvm.sh 9front

A build of the forks that is there already is used with clang= and
llvm=, the directories of clang and of opt and llvm-cbe.

Also needed, not installed by the scripts:

- socat (QEMU's monitor: GUI input), rsync, bc, nc (test/vm/vmsh);
  plan9port's 9p for test/vm/vmfs.
- p9vm (https://github.com/yrk-lab/p9vm) in ~/p9vm (or $p9vm): it boots
  the VMs, as its instances ottdf (9front, root ~/9front/root) and ottdl
  (9legacy, root work/9legacy/root, see 5.2), which bin/setupvm.sh makes
  (again after p9vm changes: it removes the old one first).

On Plan 9 the build needs 6c, 6l and ar that know #pragma dupok.  The VM
scripts make them, in work/dupok.<system>, from the system's own source
with the diffs of cxx9's cbe/dupok, and bind them over the system's.

## 2. Once per OpenTTD release

	# sources and data into work/; the tag is the pins file's
	bin/setupottd.sh
	# the stock build: work/build-ref/openttd
	test/gate/ref.sh
	# the reference saves, work/gate/ref/{world,regression}.sav
	test/gate/gate.sh run work/build-ref/openttd ref

The reference saves are what every other build is compared with (gate.sh
cmp ref <name>).  They are played for 100000 ticks; any test run must
use the same number of ticks or its saves will differ.

## 3. First full build

	# work/src-p9: the fork's plan9-<tag> branch
	bin/prep.sh
	# every unit to LLVM IR: work/build-p9 (also the data
	# directories and compile_commands.json)
	tr/bitcode.sh
	# the game, libc++, zlib and liblzma to C in work/tu/c
	tr/translate.sh

Then the VM (section 5) compiles and links it.

## 4. Rebuilding after a change

Change files only through the scripts, and never touch every source "to
be safe".  What to run for each kind of change:

- A source or header on the fork's plan9 branch (commit it on its topic
  branch, merge into plan9-<tag> in work/openttd): bin/prep.sh,
  tr/bitcode.sh, tr/translate.sh, then the VM.
- The game's glue (rt/), or cxx9: only the VM.  A change of cxx9's
  headers needs tr/bitcode.sh and tr/translate.sh first.
- The translator (llvm-cbe, cxx9's cbe): remove work/tu/c, then
  tr/translate.sh and the VM.
- Nothing: anything you run finds everything up to date (ninja, mk).

prep.sh checks the branch out into src-p9 with an index of its own, so
git writes only the files whose text changed; bitcode.sh builds with
ninja, whose records recompile a unit when a header it includes changed;
mk compiles only C newer than its object.  Each system has its own
objects (work/tu/obj.9front, obj.9legacy) and its own copy of FreeType
(work/freetype.9front, freetype.9legacy).

## 5. Testing

The gate: both scenarios (world, a new game from a fixed seed;
regression, upstream's test save) are played for 100000 ticks with the
null video driver and saved on exit; the saves, normalized, must be
byte-identical to the reference build's.  The VM scripts compare them
and print "world: same" and "regression: same".

bin/check.sh does sections 2 and 3, skipping what is there, and the gate
on each system in sys (sys='9front 9legacy').

### 5.1 9front

	test/vm/run9front.sh

It boots 9front diskless under QEMU with this repository mounted on
/n/ottd, and runs test/vm/build9front.rc there, which

- makes the compilers (work/dupok.9front) and runs mk with plan9/mkfile
  in work/tu/obj.9front;
- loads every glyph of the game's fonts with FreeType, linked as the game
  is (test/vm/fttest.rc);
- runs openttd -h, the gate, and a dedicated server that the stock Linux
  build joins as a client, and checks that the game quits on an
  interrupt and leaves nothing behind.

Results: printed at the end, and in work/9f/results.txt; mk's output in
work/9f/mk.log, the console in p9vm's work/ottdf/console.

Useful settings (more in the script's header):

	# the VM stays up afterwards: test/vm/vmsh is rc in it,
	# test/vm/vmfs its namespace
	keep=1 test/vm/run9front.sh
	# ...and this ends it
	test/vm/vmsh 'echo reboot >/dev/reboot'
	# the game on the screen, screenshots in work/9front-screen.*.png
	ticks=100 gui=1 guishots="20 40" test/vm/run9front.sh

The GUI tests with scripted input (guiinput=test/gui/*.input) are listed
in doc/drivers.md; use ticks=100 with them, as there, since they are not
gate runs.

### 5.2 9legacy

Once: the root tree.  run9legacy.sh expects 9legacy's CD image unpacked
in work/9legacy/root.  p9vm's setup makes it, loop-mounting the image
(sudo), which keeps the files' modes; a tree unpacked by 7z has none.

	w=work/9legacy
	mkdir -p $w/dl
	curl -fL -o $w/dl/9legacy.iso.bz2 \
		http://9legacy.org/download/9legacy.iso.bz2
	bunzip2 -k $w/dl/9legacy.iso.bz2 && mv $w/dl/9legacy.iso $w/
	# the whole tree, about 800 MB
	root=$PWD/$w/root iso=$PWD/$w/9legacy.iso ~/p9vm/bin/setup 9legacy
	bin/setupvm.sh 9legacy

Then:

	script=test/vm/build9legacy.rc timeout=7200 test/vm/run9legacy.sh

script is a path in the repository; without it the VM only runs
test/vm/probe.rc (what the system has).  timeout is how long QEMU may
run, in seconds: its default, 600, is too short for a first build.
build9legacy.rc does what build9front.rc does.  Output in
work/9legacy/out.txt and printed, mk's in work/9legacy/out/mk.log; the
console in p9vm's work/ottdl/console.  keep=1 keeps the VM up for
vmport=17020 test/vm/vmsh.  GUI runs as in doc/9legacy.md.

### 5.3 The C library's and the translator's own tests

They are in cxx9: test/ (threads, sockets, atomics) and the C++ tests
that cbe/README.md names.

### 5.4 The second front end, EDG (cxx=edg)

The default pipeline translates C++ through clang and llvm-cbe
(cxx=cbe).  The second one has EDG's C++ front end, cpfe, write C
directly (edg/).  It uses the same OpenTTD source, C library (cxx9), glue
(rt/) and tests, with libc++ 17.  It is for 9front, and slower to run, so
cbe stays the default; cxx=edg is a cross-check of the translation.

	# once per machine, after bin/setup.sh: edg9, EDG with edg9's
	# patches, libc++ 17, cpfe
	bin/setupedg.sh
	# after tr/bitcode.sh (which makes OpenTTD's generated sources):
	# every unit to C in work/edg/out/amd64
	edg/build.sh
	# build on 9front (objects in work/edg/obj.9front) and run the
	# tests, the gate included
	cxx=edg test/vm/run9front.sh

edg/build.sh runs edg/plan9/translate.mk with 9base's mk.  cpfe runs
with its inliner, except for src/main_gui.cpp and src/toolbar_gui.cpp
(NOINLINE in translate.mk): inlined, their hotkey lists' initializers
are one expression of more than the 500 comma operands 6c takes ("comma
list overflow").

### 5.5 cxx=edg on 9front itself

With a cpfe built for Plan 9 (edg9's doc/native.md) the translation runs
on 9front too.  What stays from Linux is what CMake's build makes:
work/build-p9/generated and work/build-p9/lang (copy them over).  It
needs

- cpfe in $home/bin/$objtype, and the 6c, 6l and ar that know #pragma
  dupok (rc cxx9/cbe/dupok/build.rc dir makes them; bind them);
- edg9, EDG with edg9's patches, cxx9, and the llvm-project fork's
  branch plan9-libcxx17, at the pins' revisions;
- in work/: src-p9 (the OpenTTD fork at the pins' revision), zlib and xz
  (their pinned releases), as bin/setupottd.sh lays them out; hget of
  GitHub's tar.gz archives does;
- FreeType's source, a copy for each system in work/freetype.9front.

In the repository's root, naming the paths that differ from work/'s:

	mk -k -f edg/plan9/translate.mk 'E9='$home/src/edg9 \
		'EDG='$home/src/edg 'CXX9='$home/src/cxx9 \
		'LLVM='$home/src/llvm17
	r=`{pwd}
	mkdir -p work/edg/obj.9front
	cd work/edg/obj.9front
	mk -f $r/edg/plan9/mkfile 'R='$r 'E9='$home/src/edg9 \
		'X='$home/src/cxx9
	# as $home/bin/$objtype/openttd; its data (lang and baseset, as a
	# bundle has them) in $home/lib/openttd
	mk -f $r/edg/plan9/mkfile 'R='$r install

(rc reads = in an argument as an assignment: hence the quotes.)

Each unit puts out the template instances it uses under #pragma dupok
and 6l keeps one.  For the same reason libc++'s functional.cpp is left
out: it is only bad_function_call's destructor, which each unit that
uses the class defines as well.  edg/plan9/cpfe.rc writes a unit's C
only once it is whole, so a stopped mk can be started again and goes on
where it was.

## 6. Bundles

They are made on Linux from what the VMs built; the version in the names
is the release's (work/ottdrev).  A bundle records this repository's
commit, with "(with uncommitted changes)" if the tree is dirty: commit
first.

### 6.1 Binary, 9front

	# if obj.9front/6.openttd is not current
	test/vm/run9front.sh
	# work/bundle/openttd-<version>-9front-amd64.tgz
	dist/bundle.sh

Check it on 9front (unpacked in a fresh home, run in place and installed
with mk install):

	keep=1 test/vm/run9front.sh
	# logs and screenshots in work/bundle/bundle-*
	test/vm/vmsh 'rc /n/ottd/test/vm/bundletest.rc'
	test/vm/vmsh 'echo reboot >/dev/reboot'

### 6.2 Binary, 9legacy

	# if obj.9legacy/6.openttd is not current
	script=test/vm/build9legacy.rc test/vm/run9legacy.sh
	# work/bundle/openttd-<version>-plan9-amd64.tgz
	sys=9legacy dist/bundle.sh
	script=test/vm/bundletest9legacy.rc test/vm/run9legacy.sh

### 6.3 Source

	# the generated C must be current
	tr/translate.sh
	# work/srcbundle/openttd-<version>-src.tgz
	dist/srcbundle.sh

What is in it: doc/srcbundle.md.  Check it: the test unpacks it in the
VM, runs mk (a build from nothing), plays the gate's scenarios and
installs it.

	script=test/vm/srctest.rc test/vm/run9front.sh
	script=test/vm/srctest.rc timeout=7200 test/vm/run9legacy.sh

	# the saves against the reference (sys: 9front or 9legacy)
	sys=9front
	mkdir -p work/gate/src$sys
	for s in world regression; do
		python3 test/gate/savenorm.py \
			work/srcbundle/t.$sys/out/$s.sav \
			work/gate/src$sys/$s.sav
	done
	test/gate/gate.sh cmp ref src$sys

## 7. When something goes wrong

- A script stops with "no ...: run X.sh": run X first (the order in
  section 3).
- work/llvm.log, work/build-libcxx.log, work/build-p9.log,
  work/build-ref.log: the logs of the compilers', libc++'s, the IR and
  the reference builds.
- In the VMs: work/9f/mk.log and dupok.log (9front), and the same in
  work/9legacy/out (9legacy); the build scripts print the last lines of
  a failed mk.
- 6l is killed: it takes about 1 GB, and mk's other jobs their own.
- A gate DIFFERENT at a few offsets after a short run: check ticks (the
  reference is 100000).
- A GUI run that faults leaves the stack in work/9f/gui/stack.
- To look inside a running 9front VM: test/vm/vmsh ps,
  test/vm/vmfs read /dev/kmesg, the QEMU monitor at p9vm's
  work/ottdf/mon (screendump x.ppm).
