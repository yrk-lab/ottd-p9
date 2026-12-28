# plan9.cmake: CMake toolchain that compiles to LLVM IR for the translator
# usage: tr/bitcode.sh (it names this file and the flags)

# Each unit is compiled once, to IR in its .o (bcc); ninja's dependency
# records then rebuild exactly the includers of a changed header.  The
# "link" lists its inputs: the translator takes the units from
# compile_commands.json.  CMake's own checks read what they learn out of
# the .o, which works on IR too; try_compile stops at a static library,
# as there is no real link.
set(CMAKE_C_COMPILER ${CMAKE_CURRENT_LIST_DIR}/bcc)
set(CMAKE_CXX_COMPILER ${CMAKE_CURRENT_LIST_DIR}/bcxx)
set(CMAKE_AR /usr/bin/ar CACHE FILEPATH "archives")
set(CMAKE_RANLIB /usr/bin/ranlib CACHE FILEPATH "archives")
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)
