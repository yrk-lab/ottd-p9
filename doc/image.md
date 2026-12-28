# The toolchain image

image/Dockerfile puts what BUILDING.md section 1 installs into an image,
as emscripten/emsdk does for emscripten: clang, opt and llvm-cbe built
from the forks, cxx9, libc++'s configuration and sources, zlib, xz and
FreeType's sources and the base sets, all at the versions in pins.  The
checkout is /ottd-p9 in the image, its work/ already holding them.
OpenTTD itself is not in it: bin/setupottd.sh fetches the release named
by tag at run time.

Two targets:

- toolchain: the above.  It translates.
- vm, with --build-arg sys=9front or sys=9legacy: the toolchain plus
  QEMU, p9vm (/p9vm, at the pins' commit) and that system's root, taken
  from p9vm's published image (ghcr.io/yrk-lab/p9vm:9front, :9legacy)
  and linked where the scripts look for it; the instance
  (bin/setupvm.sh) is made in the image.  Its runs need KVM:
  --device /dev/kvm (without it QEMU emulates, far slower).

Building (LLVM takes most of it, an hour or more on four processors):

	docker build -f image/Dockerfile --target toolchain -t ottd-p9 .
	docker build -f image/Dockerfile --target vm \
		--build-arg sys=9front -t ottd-p9:9front .

The setup layers come first and each needs only pins and its own script,
so a change elsewhere in the tree rebuilds only the last one.

## Running

bin/check.sh goes from the image's work/ to the gates: OpenTTD's
sources, the reference build and its saves (each skipped when there),
then prep.sh, bitcode.sh and translate.sh, and the build and gate in the
VM of each system in $sys (default 9front).

	docker run --rm --device /dev/kvm --shm-size=2g -e sys=9front \
		-v ottdwork9f:/ottd-p9/work \
		ottd-p9:9front bin/check.sh

A named volume on /ottd-p9/work starts as a copy of the image's work/
and keeps what the runs build, so the next run is incremental, as on a
workstation.  Give each tag its own volume: the 9legacy root lives in
work/9legacy.  A host directory mounted there instead starts empty,
without the toolchain's parts.

Any script runs the same way, for example a shell in the container:

	docker run --rm -it -v ottdwork:/ottd-p9/work ottd-p9 bash

In the OpenTTD fork's CI the tree to test is a commit of the fork:
p9rev=<sha> makes setupottd.sh fetch it and prep.sh check it out in
place of the plan9-<tag> branch.

## Publishing

.github/workflows/image.yml builds the two systems' images on each pull
request and runs bin/check.sh in each.  On a tag v* it then pushes them
to GHCR as ghcr.io/yrk-lab/ottd-p9:<tag>-9front and :<tag>-9legacy, the
toolchain alone as :<tag>, and all three as latest too.
