![OpenTTD natively on the T420](doc/screens/scr.png)

Makes the wonderful classic game, OpenTTD, run natively on Plan 9.

OpenTTD's C++ is translated to Plan 9 C unit by unit (clang for Plan 9,
then llvm-cbe, both our forks) and built with the system's own compilers
and mk, on 9front and 9legacy, amd64.  The C library under it, POSIX and
C++'s support on Plan 9, is cxx9 (https://github.com/yrk-lab/cxx9),
which other C++ programs share.  (386 and 32-bit ARM worked up to tag
v0.3.)

The quickest way to build and check it is the toolchain image:

	docker build -f image/Dockerfile --target vm --build-arg sys=9front \
		-t ottd-p9:9front .
	docker run --rm --device /dev/kvm --shm-size=2g -e sys=9front \
		-v ottdwork:/ottd-p9/work ottd-p9:9front bin/check.sh

That translates OpenTTD, builds it in a 9front VM, and plays the gate:
two scenarios whose saves must equal the stock Linux build's byte for
byte.  More in doc/image.md.

Build instructions without Docker, step by step, in BUILDING.md.

Where things are:

	tr/	the translator: OpenTTD's build as LLVM IR, then C
	plan9/	the mkfile that builds the C on Plan 9
	rt/	the game's own glue: window, keyboard, sound, console
	edg/	the second translator, EDG's front end
	bin/	setup, prep, check
	test/	the gate, VM scripts, GUI input
	dist/	binary and source bundles
	image/	the toolchain image
	doc/	how each part works: translator.md, drivers.md,
		9legacy.md, image.md, srcbundle.md, upstream.md; the
		others are a record of how it came to be

The patches to OpenTTD are topic branches of the fork
https://github.com/yrk-lab/OpenTTD (plan9-<release> merges them), the
translator's of llvm-cbe's fork https://github.com/yrk-lab/llvm-cbe,
clang's of https://github.com/yrk-lab/llvm-project;
pins names every version used.

____
An LLM helped to make this possible.
