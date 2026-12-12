# The toolchain image

`image/Dockerfile` puts what BUILDING.md section 1 installs into an image,
as emscripten/emsdk does for emscripten: clang 17, the llvm-cbe fork,
goken9cc, plan9port, libc++ as IR for amd64, 386 and arm, zlib, xz and
FreeType's sources and the base sets, all at the versions in `pins`.  The
checkout is `/ottd-p9` in the image, its `work/` already holding them.
OpenTTD itself is not in it: `bin/setupottd.sh` fetches the release named
by `tag` at run time.

Two targets:

- `toolchain`: the above.  It translates and builds, and plays the gate
  with goken's build on Linux.
- `vm`, with `--build-arg sys=9front` or `sys=9legacy`: the toolchain
  plus QEMU, p9vm (`/p9vm`, at `pins`' commit) and that system's root,
  taken from p9vm's published image (`ghcr.io/yrk-lab/p9vm:9front`,
  `:9legacy`) and linked where the scripts look for it; the instance
  (`bin/setupvm.sh`) is made in the image.  Its runs need KVM:
  `--device /dev/kvm` (without it QEMU emulates, far slower).

Building:

```
docker build -f image/Dockerfile --target toolchain -t ottd-p9 .
docker build -f image/Dockerfile --target vm --build-arg sys=9front \
	-t ottd-p9:9front .
```

The setup layers come first and each needs only `pins` and its own
script, so a change elsewhere in the tree rebuilds only the last layers
(the checkout and libc++'s IR).

## Running

`bin/check.sh` goes from the image's `work/` to the gates: OpenTTD's
sources, the reference build and its saves (each skipped when there),
then `prep.sh`, `bitcode.sh`, `translate.sh`, `buildtu.sh`, and the gate
on each system in `$sys` (default `goken`; `9front` and `9legacy` boot
their VM).

```
docker run --rm --shm-size=2g -v ottdwork:/ottd-p9/work ottd-p9 bin/check.sh
docker run --rm --device /dev/kvm --shm-size=2g -e sys=9front \
	-v ottdwork9f:/ottd-p9/work \
	ottd-p9:9front bin/check.sh
```

`--shm-size`: each unit is translated in `/dev/shm`, and Docker's
default of 64 MB is too small for the larger ones.

With `-e arch=386` the toolchain translates and builds for i386 and
plays goken's gate with `8.openttd` (as `goken386`, against the same
reference); the 9legacy tag then boots 9legacy's 386 kernel and builds
with 8c.  With `-e arch=arm` the same for 32-bit ARM with goken's 5c,
`5.openttd` running under qemu-arm (as `gokenarm`); the VMs do not
take arm (its Plan 9 runs are test/arm's, under 5e or on a Pi).  The
9front tag is amd64 only.

A named volume on `/ottd-p9/work` starts as a copy of the image's
`work/` and keeps what the runs build, so the next run is incremental, as
on a workstation.  Give each tag its own volume: the 9legacy root lives
in `work/9legacy`.  A host directory mounted there instead starts
empty, without the toolchain's parts.

Any script runs the same way, for example a shell in the container:

```
docker run --rm -it --shm-size=2g -v ottdwork:/ottd-p9/work ottd-p9 bash
```

In the OpenTTD fork's CI the tree to test is a commit of the fork:
`p9rev=<sha>` makes `setupottd.sh` fetch it and `prep.sh` check it out
in place of the `plan9-<tag>` branch.

## Publishing

`.github/workflows/image.yml` builds the three images on each pull
request and runs `bin/check.sh` in each (goken in the toolchain, 9front
and 9legacy in theirs).  On a tag `v*` it then pushes them to GHCR as
`ghcr.io/yrk-lab/ottd-p9:<tag>`, `:<tag>-9front` and `:<tag>-9legacy`,
and as `latest`, `latest-9front`, `latest-9legacy`.

Not in the image yet: ARM (5c's libraries for Linux, the 9front root's
`/arm` userland and the patched 5e), and plan9port's GUI loop
(`test/p9p/run.sh` needs an X server).
