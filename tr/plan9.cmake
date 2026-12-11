# plan9.cmake: CMake toolchain that compiles to LLVM bitcode for the translator
# usage: bin/p9cmake cmake ... (it names this file and the flags)

# Each unit is compiled once, to bitcode in its .o (bcc), with the
# translator's flags; ninja's dependency records then rebuild exactly
# the includers of a changed header.  The "link" lists its inputs: the
# translator takes the units from compile_commands.json.  CMake's own
# checks (the compiler's identity, try_compile) get real objects from
# bcc, as CMake reads what it learns out of them; try_compile stops at
# a static library, as there is no real link.
set(CMAKE_C_COMPILER ${CMAKE_CURRENT_LIST_DIR}/bcc)
set(CMAKE_CXX_COMPILER ${CMAKE_CURRENT_LIST_DIR}/bcxx)
set(CMAKE_AR /usr/lib/llvm-17/bin/llvm-ar CACHE FILEPATH "bitcode archives")
set(CMAKE_RANLIB /usr/lib/llvm-17/bin/llvm-ranlib CACHE FILEPATH "bitcode archives")
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
