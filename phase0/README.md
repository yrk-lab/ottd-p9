# Phase 0: feasibility harness (C++20 -> LLVM IR -> llvm-cbe -> C)

Question answered: *can the clang -> llvm-cbe pipeline translate C++20 code that uses classes, templates, lambdas, virtual
dispatch, static init and the STL (with libc++ itself translated too), and produce programs whose behaviour is identical
to the native build?*

## Run it (WSL2 Ubuntu 24.04 or 26.04)
```
./setup.sh          # apt packages, the llvm-cbe fork at its pin (../pins), libc++ 17.0.6 sources (sparse clone)
plan9/setup_goken.sh  # once: goken9cc (kencc hosted on Linux), ~10 min; build.sh also needs plan9port's mk
tu/one.sh           # every test, unit by unit, on goken; output must equal the native build
tu/one.sh tests/t3_stl.cpp
```
The whole-program pipeline this phase began with (link everything with libc++, internalize, globaldce, one cbe file,
gcc: run_phase0.sh, p9check.sh, arlink.py, audit.py) is gone; the results below are its record.
Layout: `tests/` tests (t1-t3 language/STL, e1-e5 exceptions), `rt.c` tiny runtime shim (new/delete, pure-virtual, atomics),
`eh/` the exception runtime, `out/` per-test logs and artifacts.
Since 2026-11-26 every C++ test is built with exceptions and RTTI (see the section on exceptions below); the results
table just below is the original -fno-exceptions run.

## Result on my run (sandbox, Ubuntu 24.04, clang/LLVM 17.0.6, gcc as stand-in C compiler, x86_64)
| test | content | result | C lines |
|---|---|---|---|
| t1_c_like | structs, integer hashing, printf | PASS | 126 |
| t2_classes | virtuals, ctors/dtors, namespaces, templates, lambdas, dynamic static init, RAII | PASS | 325 |
| t3_stl | vector, string, unordered_map, map, sort, structured bindings, optional, variant, span, unique_ptr, to_string | PASS | 11,040 |

**GATE 0: PASS.** Output byte-identical to the native clang/libc++ build for all three.

## What it took (three llvm-cbe fixes, now topic branches of the
llvm-cbe fork, merged on its `openttd` branch; see ../pins)
1. `llvm.fshl/fshr` (rotates, used by libc++'s string hash) were unsupported: added.
2. Itanium constructor/destructor *aliases* (C1 -> C2) crashed cbe (alignment query on a function type): guarded.
3. Early forward declarations of internal functions were emitted without `static`, which gcc rejects: fixed.
Also: llvm-cbe master now needs LLVM 22; the fork is based on rev 5341f88
(last before LLVM 19 support), which works with LLVM 17.

## Data for the later phases (from `audit.py`, t3_stl)
- GNU-isms are everywhere: `__attribute__`, `__forceinline`, `__builtin_*`, C99 stdint types (3.7k uses), alignment macros.
  => Phase 2 needs either an old gcc under APE or a dialect-lowering patch to cbe; 6c would reject this output today.
- Identifiers up to 398 characters, 75 over 28, 6 over 255 (mangled template names). => symbol-hashing pass is required for Plan 9 linkers.
- Bloat: a ~40-line program becomes 11k lines / 347 KB of C even after pruning, because libc++ templates are instantiated into it.
  For OpenTTD, link all TUs into one module and run globaldce *before* cbe, so each instantiation appears once.

## Not covered by Phase 0 (do not read more into the PASS)
- Exceptions (disabled; OpenTTD has a few try/catch sites to rewrite), threads, `std::filesystem`, fmt, floating-point printing paths,
  32-bit targets, optimisation levels other than -O1, and scale (OpenTTD is ~hundreds of thousands of lines).
- gcc stands in for the Plan 9 C compiler: nothing here shows 6c/8c/pcc or Plan 9 libc accepting the output.
- The runtime shim uses Linux libc; Plan 9/APE equivalents come in Phase 2.

## Phase 0.5 (Plan 9 compiler acceptance)
```
plan9/setup_goken.sh      # once: goken9cc (kencc hosted on Linux) + Plan 9 style libc.a  (~10 min)
tu/one.sh                 # C++ tests through 6c (fast loop); output must equal the native build
plan9/run_compcert.sh     # goken's 24 CompCert benchmarks (ISO C) the same way
tu/one.sh f.cpp           # one test (.cpp or .c)
plan9/setup_9front.sh     # once: 9front root, kernel, u9fs in ~/9front (needs sudo)
plan9/setup_vm.sh 9front  # once, and after p9vm changes: its VM, p9vm's instance ottdf
```
On 9front and 9legacy the trees one.sh and tu/test.sh leave are built with mk SYS=... (../phase5/tests.rc,
../phase2/vmsh); the bundle for a 9front run (p9bundle.sh, run_9front.sh) went with the whole-program pipeline.
Settings (`common.sh`) can be overridden from the environment: `work out cbe goken nine triple`.
Result on the user's WSL (2026-11-26): goken C++ 8/8, CompCert 23/24 (binarytrees: goken's never-freeing malloc);
**real 9front 32/32**. See ../PLAN.md for what 6c and the Plan 9 libc needed.

## C++ exceptions through the translator
Exceptions are not optional: every C++ test goes this way (`tu/one.sh` on goken 6c, the
same trees with mk on 9front and 9legacy).
Exceptions are lowered in the IR (`opt -wasm-lower-em-ehsjlj -enable-emscripten-cxx-exceptions`): every invoke becomes
a call through an `__invoke_<sig>` wrapper plus a test of `__THREW__`. `eh/mkinvoke.py` generates the wrappers in C
from the lowered IR; `eh/eh_rt.c` is the `__cxa_*` runtime (setjmp/longjmp; `eh/unix` and `eh/plan9` headers);
`eh/eh_match.cpp` matches catch clauses with libc++abi's typeinfo classes, which are translated with the program
(`build_libcxx.sh`, one IR module `out/libcxx.ll`). Result 2026-11-26: e1-e5 identical to native on gcc, goken 6c and
real 9front (bundle 37/37).
Found on the way: a cbe GEP bug (a struct field that is an array, indexed after the `P->field` shortcut, lost its
`.array`), static constructors for kencc (`lower.py` emits `__p9_ctors`), glibc's `__errno_location`,
`__isoc23_strtol` and `__atomic_*` calls in libc_p9.c / rt_p9.c.

## std::filesystem
`tests/f1_filesystem.cpp` uses the std::filesystem operations OpenTTD uses (path decomposition, exists,
create_directories, file_size, rename over an existing file, remove, directory_iterator, last_write_time,
weakly_canonical; error_code overloads). libc++'s filesystem sources are part of `out/libcxx.ll`; on Plan 9,
`plan9/libc_p9.c` implements the POSIX calls (stat/lstat/fstat, opendir/readdir/closedir, mkdir, remove, rename,
getcwd, realpath, snprintf/vsnprintf, strerror_r, clock_gettime) with glibc's x86-64 `struct stat`/`struct dirent`
layouts and Linux errno values; `lower.py --libc` renames the ones that clash with Plan 9 libc. Result 2026-11-26:
identical to native on gcc, goken 6c and real 9front (bundle 38/38).
Found on the way: llvm-cbe turns `sret` functions into struct-returning C functions, which an `__invoke_` wrapper
calling them with the IR signature does not match (mkinvoke.py now drops `sret`); variadic invokes (mkinvoke.py
specializes them per call site); lower.py renamed identifiers inside string literals ("exit.sav" became "c_exit.sav");
x86-64 `va_list` is a pointer to a tag (shim/stdarg.h, v*printf take the pointer); goken's libc leaves errstr empty
for missing files; 9front's preprocessor garbles a string-literal argument of a macro whose body has a string literal.

## 386 (i386, for 9legacy and 9front on 32-bit machines)
`arch=386` (common.sh; default `amd64`) translates for i386 Linux (`i686-unknown-linux-gnu`, ILP32) with glibc's
64-bit `off_t` and `time_t` (`-D_FILE_OFFSET_BITS=64 -D_TIME_BITS=64`), compiles with 8c and 8l and keeps its output in
`out/386`. It needs the 32-bit glibc headers (`sudo apt-get install -y libc6-dev-i386`).
```
arch=386 ./build_libcxx.sh
arch=386 tu/test.sh      # t1, t2 through goken 8c: obj.goken/8.tN
```
What differs, each in a file of its own that the build picks (no `#ifdef`):
- `plan9/$arch/cabi.h`: the C ABI the runtime serves where u.h does not describe it: glibc's
  `struct stat`, `dirent`, `timespec`, `tm`, `statvfs`, FILE and sigaction sizes, how a `va_list` arrives (`cva`).
  libc_p9.c, os_p9.c, thread_p9.c, thread_none.c, net_p9.c and net_none.c are written in these, and in u.h's
  `intptr` and `uintptr` for the translated code's `long` and `size_t`, pointer-sized on both.
- `plan9/386/glibc.names`: glibc's names for calls with 64-bit `off_t` or `time_t` (`lseek64`, `__stat64_time64`),
  which `lower.py --names` maps to the runtime's.
- `plan9/shim/386/`: `stdint.h`, `stdarg.h`, `setjmp.h` for the translated code, in front of `plan9/shim`.
- `plan9/rt386.c`: operator new and delete as ILP32 mangles them (`_Znwj`).
- 64-bit atomics: 9legacy's libc has `cas64` on both (`atom9.c`; 9front has `acasv`, `atom9f.c`); a 64-bit load is
  two 32-bit ones on 386, so `__atomic_load_8` reads with a compare and swap (`atom_p9.c`).
- `eh/pmf.py` and `eh/mkinvoke.py` take pointer and `i64`/`double` sizes from the IR's datalayout; on 386 a member
  pointer is virtual below 0x1000 (Plan 9 386 text starts at 0x1020). `thread9f.c` builds a thread's first frame in
  pointer-sized words.

Result 2026-12-07 on goken 8c: tests_tu t1, t2, and the 12 tests in tests/ (each built as one unit with tu/build.sh)
give the native (x86-64) build's output and status. The Plan 9 runtime parts compile with goken 8c and 6c against
9legacy's headers. Not done yet: anything on a real 386 Plan 9, and OpenTTD itself for 386.

## arm (32-bit ARM, for 9front and 9legacy on the Raspberry Pi)
`arch=arm` translates for 32-bit ARM Linux (`armv7-unknown-linux-gnueabihf`, ILP32) with glibc's 64-bit `off_t` and
`time_t`, as 386, compiles with 5c and 5l and keeps its output in `out/arm` (plan: `../arm/PLAN.md`). It needs ARM's
glibc headers (`sudo apt-get install -y libc6-dev-armhf-cross`, used as `--sysroot`), goken's arm libc built for Linux
(`plan9/setup_goken.sh`) and QEMU's user-mode emulator, which runs goken's binaries (`qemu-arm`, common.sh's `$run`).
```
arch=arm ./build_libcxx.sh
arch=arm tu/test.sh      # t1, t2, t3 through goken 5c: qemu-arm obj.goken/5.tN
arch=arm tu/one.sh       # tests/, each as one unit
```
What differs from 386:
- The old APCS (`-mabi=apcs-gnu`), not EABI: 5c aligns 64-bit integers and doubles to 4 bytes, as i386 does, and
  APCS does too; under EABI's 8 the translated code's offsets and sizes would not be 5c's. With it every glibc
  structure the runtime copies has i386's layout, checked against clang's for this target: `plan9/arm/cabi.h` is
  `plan9/386/cabi.h`'s, and `plan9/arm/glibc.names` the same names. A va_list is a pointer, as on 386 (`plan9/shim/arm`).
- `-fsigned-char`: 5c's char is signed, ARM Linux's unsigned.
- clang marks functions `arm_apcscc`, which llvm-cbe prints as `__stdcall`; lowereh drops it.
- A small struct passed by value is an array in the IR (`[2 x i32]`); `eh/mkinvoke.py` wraps it in a struct, as
  llvm-cbe does.
- Member pointers: ARM's C++ ABI marks a virtual one in the adjustment word, not the pointer's bit 0, so
  `eh/pmf.py` finds nothing to change.
- goken's 5l writes the old FPA's floating point unless given `-f` (VFP, which 9front's 5l writes); under qemu-arm's
  FPA emulation float-to-int conversions rounded (tests/m2_fptoi.cpp). `-cbe-split-i64` and `-cbe-fptoi-via-i64` are
  not needed.
- No FPU setup at start (`p9archinit`): VFP doubles are IEEE doubles.

Result 2026-12-09 on goken 5c with 5l -f under qemu-arm: tests_tu t1, t2, t3 and the 15 tests in tests/ give the
native (x86-64) build's output and status.

Under 9front's 5e: `../arm/run5e.sh` (with `ftsrc=` naming a checkout's `phase1/work/freetype` if this one has none)
boots the harness VM and runs `../arm/tests.rc`: the trees above built with 9front's 5c and 5l, run under 5e
patched for `tsemacquire`.  Two things only 5e showed: on arm, `longjmp` jumps to the saved pc rather than
returning to it, so a new thread's first frame sits a word lower (`thread9f.c`, cabi.h's `Launchwords`), and
a misaligned word load or store faulted, so `lower.py --strict-align` (common.sh's `$lowerflags`) made
llvm-cbe's under-aligned accesses byte-wise.  ARMv7 with SCTLR.A clear, as the Pi's kernels leave it, does
16- and 32-bit ones at any address, and `5e-unaligned.diff` makes 5e do the same: arm's `$lowerflags` is
`--strict-align=64`, which keeps only the 64-bit ones (5c's LDM and STM need a word's alignment), as two words.  Result 2026-12-09: t1, t2, t3 and the 15 tests pass under 5e.
