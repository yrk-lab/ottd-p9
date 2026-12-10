# Phase 6: the source bundle (issue #34)

The Plan 9 community expects sources, even generated ones: a binary-only
distribution suits a few, and the source leaves room to build for other
platforms and to experiment. `srcbundle.sh` makes
`work/openttd-<version>-src.tgz`: OpenTTD as C that Plan 9's own compilers
build, on 9front or 9legacy, for amd64, 386 or arm, with nothing from the
host.

	./buildtu.sh; arch=386 ./buildtu.sh; arch=arm ./buildtu.sh	# in ../phase2, first
	./srcbundle.sh

## What is in it

One bundle serves all three architectures: `$objtype` picks what is the
architecture's, and everything else is shared.

- `tu/amd64/`, `tu/386/`, `tu/arm/`: the C the pipeline generated for each
  (../phase2/work/tu, ../phase2/work/386/tu, ../phase2/work/arm/tu: the units the mkfile names,
  `invoke.c`, `ctors.c`).  This is the only part that is the architecture's:
  the C has the sizes of the translated code's pointers and longs in it, so
  594 of the 599 files differ between the two.
- `tu/`: the generated mkfile and rules, and `config.9front` and
  `config.9legacy` with the bundle's paths (`P0=../runtime`, FreeType's
  library in `../freetype`, the C in `GENDIR=$objtype/`).  They are the same
  for all the architectures (srcbundle.sh checks that the trees agree): the
  configurations take what differs from `runtime/plan9/$objtype/mkarch`
  (RTARCH, ATOM9, and LDARCH: arm's is 5l's `-f`, VFP floating point,
  which 9legacy's 5l does not use otherwise).
- `runtime/`: the hand-written runtime, the parts the two configurations name
  and what each architecture adds (`../phase0/plan9`, with its headers and the
  cbe shim, and `../phase0/eh`); `runtime/plan9/amd64`,
  `runtime/plan9/386` and `runtime/plan9/arm` hold each one's glibc layouts (`cabi.h`) and `mkarch`.
- `freetype/`: FreeType's source (2.15.0), with its own Plan 9 mkfile, whose
  objects are `$O`'s.
- The data, as the binary bundle's; `doc/`: the licences, OpenTTD's and its
  third-party code's, and those of what was translated with it (libc++,
  libc++abi, zlib, liblzma) or is linked (FreeType).
- `mkfile` (`srcbundle.mkfile`): `mk` builds FreeType, then the game for
  `$objtype` (`tu`, with the system's configuration: 9front where libc.h has
  atomic(2), else 9legacy), and leaves `$O.openttd` (`6.openttd`,
  `8.openttd`, `5.openttd`) next to the data; the configurations leave out the compilers'
  `-w` (the generated C has many warnings).  `objtype=386 mk` builds for 386
  on another architecture, `objtype=arm mk` for arm.  `mk install` as the binary bundle's, in
  `$home/bin/$objtype` (BIN as usual).
- `README.Plan9` (`srcbundle.README`): that the C is generated, by an
  automated pipeline, not written by hand, and how, step by step; which files
  are generated (don't edit: translate again) and which are hand-written (the
  runtime); the provenance, filled in by srcbundle.sh: this repository's
  commit, OpenTTD's version and hash, clang's, LLVM's and llvm-cbe's versions,
  the FreeType, zlib and xz tags.

The bundle is 89 MB, of which the generated C is about 23 MB for each
architecture; the data (20 MB), FreeType (2.5 MB) and the runtime are shared.
amd64's alone would be 44 MB: 386 adds 23 MB and arm 22 MB, where a bundle of
its own would be another 44 each.

## Checked

`srctest.rc` unpacks the bundle in the VM, runs `mk` for the VM's
`$objtype`, plays the gate's scenarios with the built `$O.openttd`, and
installs it with `mk install` in a fresh home:

	script=phase6/srctest.rc ../phase2/run9front.sh
	script=phase6/srctest.rc ../phase5/run9legacy.sh
	arch=386 script=phase6/srctest.rc ../phase5/run9legacy.sh
	inst=arm9l ../arm/run5e.sh arm/srctest.rc	# 9legacy: built, not run
	inst=arm9f ../arm/run5e.sh arm/srctest.rc	# 9front: run under 5e

Its saves, normalized, against the reference build's (`../phase1/gate.sh cmp
ref src9front`):

- 9front (#35): built from source in about 42 minutes (647 compiler commands),
  the gate the same, installed and run.
- 9legacy (#36): built from source with 9legacy's own compilers (640
  commands), the gate the same, installed and run.
- The bundle for both architectures (#30), on 9legacy: amd64 with 6c (647
  commands) and 386 with 8c (649 commands, about 5 minutes with KVM), each
  with the gate the same as the reference's, installed and run.  On 9front
  amd64 too (647 commands), the gate the same, installed and run: about 62
  minutes from unpacking to the binary, of which unpacking, over u9fs, took
  about half; 386's C is unpacked there too, where it is not built (a 9front
  VM for 386 was not tried).  run9front.sh's own checks after it (sockets,
  build.rc's gate, the dedicated server) report failures because
  srctest.rc does not make their outputs; srctest.rc's own saves are
  compared separately (`gate.sh cmp ref src9front`).
- arm, in the amd64 VMs: on 9legacy with its own 5c and 5l (648 commands,
  about 8 minutes), built; on 9front (648 commands, about 4 minutes), run
  under 5e for 1000 ticks, its saves the same as the native build's, and
  installed and run.  On a Raspberry Pi with 9legacy (Cortex-A53, 1.2 GHz),
  natively: unpacked in 3 minutes, built in about 20 (the link `5l -f`),
  installed in a home under /tmp, `-h` and 100 ticks headless run.  That
  machine's `/arm/include/u.h` is older than 9legacy's patch that gives
  every architecture `intptr`, which the runtime uses: it was built with a
  copy of u.h that has `typedef long intptr;` bound over it.
