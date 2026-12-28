# The translator: OpenTTD's C++ to C for Plan 9's compilers

OpenTTD, libc++, libc++abi, zlib and liblzma become C that 6c compiles,
one file at a time, in four steps.  What earlier versions did with
scripts of this repository is now done by the compiler, the linker and
the C library:

1. clang (the llvm-project fork, branch plan9) compiles a unit to LLVM
   IR for the target x86_64-unknown-plan9-kencc: Plan 9's data model
   (long is 32 bits, pointers 64, structures as 6c lays them out), so
   translated and native C agree about every structure, FreeType's
   too.  The headers are the system's own, with cxx9's over them for
   what ISO C and POSIX have besides, and libc++ 23's.
2. LLVM's opt lowers exceptions (the emscripten way: a call that may
   throw goes through a small wrapper that says what was thrown) and
   cxx9's cbe/pmf.py and cbe/mkinvoke.py finish member pointers and
   write the wrappers.
3. llvm-cbe (our fork) prints the IR as C.
4. 6c and 6l build it.  What C++ lets several units define (inline
   functions, templates, vtables, static locals) is under #pragma
   dupok, and 6l keeps one copy.

Steps 2 and 3 are cxx9's cbe/ll2c; the link is cxx9's cbe/c++l, which
also makes the table of static constructors.  cxx9's cbe/README.md has
the details and what is not there.

## The scripts

	tr/bitcode.sh	runs OpenTTD's own CMake build with tr/bcc as the
			compiler (tr/plan9.cmake), which writes IR where
			CMake expects an object
	tr/translate.sh	step 2 and 3 for the game's units, and all of it
			for libc++, libc++abi, zlib and liblzma; leaves
			work/tu/c/*.c and the lists units.game, units.lib
			and units.c
	tr/units.py	names the game's units from
			compile_commands.json
	tr/ir.py	compiles the libraries' units to IR
	tr/unit.sh	one unit through ll2c, if its IR changed
	tr/clib.mk	zlib's and liblzma's sources and flags
	plan9/mkfile	compiles and links it all on Plan 9

A unit is two files: name.c, and name.i.c with its exception wrappers.

## The C library

Everything the C++ calls is Plan 9's libc or cxx9
(https://github.com/yrk-lab/cxx9), which EDG's translation (edg/) and
clang's own code for Plan 9 use too: stdio, files with POSIX's errno,
the "C" locale, wide characters, time, pthreads as processes that share
memory, atomics on the system's compare and swap, sockets on /net,
notes as signals.  This repository's rt/ holds only what is the
game's: the window, keyboard, sound, console and plumber under its
Plan 9 drivers (drivers.md), and ottd9.c, which sets cxx9's hooks.

## liblzma

It is configured down: LZMA1 and LZMA2 (what .xz saves use), one
thread, no processor's own CRC, no SSE2, the range decoder in C.  Its
CMake build can't run its checks with this compiler, so tr/clib.mk
lists the sources and the choices.

## Traps

- OpenTTD has a global _screen, and so has libdraw: the game is
  compiled with -D_screen=ottd_screen.
- clang's cpuid is x86 assembly, which llvm-cbe can't print: the
  OpenTTD fork's plan9 branch leaves it out.
- A template used but only declared in one unit (OpenTTD's
  TryGetBaseSetFile) counts on another unit's implicit instance, which
  the inliner may remove: the fork instantiates it explicitly.
- 6c takes names of at most 1500 characters: llvm-cbe hashes the end
  of longer ones.
- 6l as the systems have it takes many minutes over a program this big;
  cxx9's cbe/dupok makes that half a minute.
- 9legacy's _main does not run constructors: cxx9's
  clang/main9legacy.s does.
