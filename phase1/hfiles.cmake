# hfiles.cmake: build_p9.sh's CMAKE_PROJECT_openttd_INCLUDE.  OpenTTD's
# CMakeLists name every header with the sources (add_files): write those
# of openttd_lib, one a line, to hfiles in the build directory, the
# headers ir.py watches, as an mkfile's HFILES.
file(GENERATE OUTPUT ${CMAKE_BINARY_DIR}/hfiles
	CONTENT "$<JOIN:$<FILTER:$<TARGET_PROPERTY:openttd_lib,SOURCES>,INCLUDE,\\.(h|hpp)$>,\n>\n")
