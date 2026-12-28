# The source bundle

The Plan 9 community expects sources, even generated ones: a binary-only
distribution suits a few, and the source leaves room to experiment.
dist/srcbundle.sh makes work/srcbundle/openttd-<version>-src.tgz:
OpenTTD as C that Plan 9's own compilers build, on 9front or 9legacy,
amd64, with nothing from the host.  Run tr/translate.sh first.

## What is in it

- tu: the C that tr/translate.sh made (c/*.c) and the lists of units.
- plan9/mkfile and rt: this repository's.
- cxx9: the C library and what the C of llvm-cbe needs, and in
  cbe/dupok the diffs for 6c, 6l and ar.
- freetype: FreeType's source, with its own Plan 9 mkfile.
- lang, ai, game, media, bin, baseset: the data, as the binary
  bundle's; doc: the licences, OpenTTD's and its third-party code's, and
  those of what is translated with it (libc++, libc++abi, zlib,
  liblzma) or linked (FreeType).
- mkfile (dist/srcbundle.mkfile): mk builds the compilers that know
  #pragma dupok (tools; the system's own stay as they are), FreeType,
  then the game, and leaves 6.openttd next to the data; mk install is
  the binary bundle's.
- README.Plan9 (dist/srcbundle.README): that the C is generated, how,
  which files are written by hand, and what it was made from:
  this repository's commit, OpenTTD's version and hash, and the
  versions of clang, libc++, llvm-cbe, cxx9, FreeType, zlib and xz.

## Checking it

test/vm/srctest.rc unpacks the bundle in the VM, runs mk, plays the
gate's scenarios with the 6.openttd it made and installs it in a fresh
home:

	script=test/vm/srctest.rc test/vm/run9front.sh
	script=test/vm/srctest.rc timeout=7200 test/vm/run9legacy.sh

BUILDING.md, "Source", has how to compare its saves.
