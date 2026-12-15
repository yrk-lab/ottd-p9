![OpenTTD natively on the T420](doc/screens/scr.png)

Makes the wonderful classic game, OpenTTD, run natively on Plan 9.

OpenTTD's C++ is compiled to LLVM bitcode with a CMake toolchain
(bin/p9cmake, as emcmake is for emscripten), translated to Plan 9 C
unit by unit (llvm-cbe, our fork) and built with the system's own
compilers and mk, on 9front and 9legacy (amd64; 386 and ARM in
progress).  A runtime in rt/ gives it POSIX and the C++ ABI on Plan 9.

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

	tr/	the translator: bitcode toolchain, units, C
	rt/	the runtime, per system and architecture
	sysroot/	libc++ as IR, FreeType's headers for Plan 9
	bin/	setup, prep, check
	test/	the gate, unit tests, VM scripts, GUI input
	dist/	binary and source bundles
	image/	the toolchain image
	doc/	how each part works: translator.md, plan9.md,
		drivers.md, server.md, 9legacy.md, arm.md, image.md,
		srcbundle.md, upstream.md; plan.md is the original
		plan

The patches to OpenTTD are topic branches of the fork
https://github.com/yrk-lab/OpenTTD (plan9-<release> merges them), the
translator's of llvm-cbe's fork https://github.com/yrk-lab/llvm-cbe;
pins names every version used.

____
An LLM helped to make this possible.
