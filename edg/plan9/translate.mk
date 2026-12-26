# translate.mk: OpenTTD to C with a cpfe that runs on Plan 9 (cxx=edg)
# usage: mk -f edg/plan9/translate.mk	(in the repository's root)

# What edg/build.sh does on a Linux host, done on Plan 9 itself:
# the game's units (units.game, the list edg/stage.py made from the
# bitcode build), EDG's runtime, libc++'s sources, zlib and liblzma,
# into $OUT, beside each its log; then the unit lists mkfile reads.
# The flags are edg/translate.py's, but for the template instances:
# here each unit puts out those it uses under #pragma dupok
# (--kencc_dupok --instantiate used) and the loader keeps one, so
# edg/prelink.py has nothing to do.  That needs a 6c, 6l and ar that
# know DUPOK (edg9's doc/system.md).  Every path can be given on
# mk's command line; the defaults are the Linux build's work/ layout.

W=work
OUT=$W/edg/out/$objtype
SRC=$W/src-p9
GEN=$W/build-p9/generated
ZLIB=$W/zlib
XZ=$W/xz
# FreeType, built by its own mkfile; its headers in 6c's data model
# (edg/plan9/ft9.rc) in $FT9
FT=$W/freetype
FT9=$W/ft9
# edg9 and EDG (edg9's patches applied), libc++'s headers as edg9's
# libcxx/mkfile's conf leaves them, an llvm-project tree for libc++'s
# sources, and the cpfe
E9=$W/edg9
EDG=$W/edgcpp
LIBCXX=$W/edg-libcxx
LLVM=$W/llvm-src
CPFE=$home/bin/$objtype/cpfe
NINE=

INC=edg/include
BASE=\
	--edg_base_dir $E9/edg/base --target plan9_$objtype\
	--kencc_packed_layout '-D_Noreturn=' --preinclude u.h\

SYSINC=\
	--sys_include $E9/include\
	--sys_include $EDG/include_c++\
	--sys_include $NINE/$objtype/include\
	--sys_include $NINE/sys/include\

INST=--no_auto_instantiation --kencc_dupok --instantiate used
CXXFLAGS=$BASE --c++20 $INST --clang --clang_version 170000\
	--preinclude $INC/ottd9.h\
	--sys_include $INC\
	--sys_include $ZLIB\
	--sys_include $XZ/src/liblzma/api\
	--sys_include $FT9/include\
	--sys_include $E9/libcxx/include\
	--sys_include $LIBCXX/include\
	$SYSINC

# the bitcode build's (compile_commands.json): one set for every unit
GAMEFLAGS=\
	'-DGLOBAL_DATA_DIR="/sys/lib/openttd"' -DNDEBUG\
	'-DPERSONAL_DIR="lib/openttd"' -DPOINTER_IS_64BIT -DUNIX\
	-DWITH_FREETYPE -DWITH_LIBLZMA -DWITH_PERSONAL_DIR -DWITH_PLAN9\
	-DWITH_ZLIB\
	-I$SRC/src/3rdparty/squirrel/include\
	-I$GEN -I$GEN/script/api -I$SRC/src/script/api -I$GEN/script\
	-I$GEN/script/api/ai -I$SRC/src/script/api/ai\
	-I$GEN/script/api/game -I$SRC/src/script/api/game\
	-I$GEN/script/api/template -I$SRC/src/script/api/template\
	-D_LIBCPP_DISABLE_EXTERN_TEMPLATE -D_LIBCPP_HAS_NO_INT128\
	-DFMT_USE_INT128'='0 -DFMT_USE_FALLBACK_FILE'='1\

# their hotkey lists' static initializers, inlined, are one
# expression of more than 500 operands, more than 6c takes
NOINLINE=src/main_gui src/toolbar_gui

GAME=`{cat edg/plan9/units.game}

# EDG's runtime with the program's layout (edg/translate.py's RT)
RT=\
	array_del array_del_aligned array_new array_new_aligned\
	array_nodel array_nodel_aligned array_nonew array_nonew_aligned\
	array_pdel array_pnew bad_alloc del_virt delete delete_aligned\
	delnothrow delnothrow_aligned dtor_list edg_exit eh_util error\
	exception exit memzero munch_dtors new new_aligned\
	newhandler newnothrow newnothrow_aligned placedel placenew\
	pure_virt rtti set_new sized_array_del sized_array_del_aligned\
	sized_del sized_del_aligned static_init stdexcept throw typeinfo\
	vars vec_cctor vec_newdel vla_alloc
RTFLAGS=$BASE --c++20 --deprecated_string_conv $SYSINC\
	--building_runtime -I$EDG/lib_src

# libc++'s sources (edg/translate.py's LIB), less functional.cpp: it
# defines bad_function_call's destructor, which every unit that uses
# it defines too (inline, out of the library), and 6l takes one
# definition and DUPOK copies of it for a redefinition
LIB=\
	string hash charconv system_error stdexcept memory algorithm\
	optional variant vector any bind verbose_abort\
	thread mutex mutex_destructor condition_variable\
	condition_variable_destructor shared_mutex chrono atomic random\
	ryu/d2s ryu/d2fixed ryu/f2s\
	filesystem/path filesystem/operations filesystem/directory_iterator\
	filesystem/directory_entry filesystem/filesystem_clock\
	filesystem/filesystem_error\
	locale ios ios.instantiations iostream strstream regex
LIBFLAGS=-D_LIBCPP_BUILDING_LIBRARY -I$LLVM/libcxx/src -I$LLVM/libcxx/src/include

# zlib and liblzma in cpfe's C mode (stdarg is u.h's macros)
CFLAGS=$BASE --c11 --clang --clang_version 170000 --no_stdarg_builtin\
	--preinclude $INC/ottd9c.h $SYSINC
ZL=adler32 compress crc32 deflate gzclose gzlib gzread gzwrite infback\
	inffast inflate inftrees trees uncompr zutil
ZFLAGS=-DHAVE_UNISTD_H -DHAVE_STDARG_H -I$ZLIB
# liblzma's CMake on Linux, less what Plan 9 has not (translate.py)
XZL=\
	common/tuklib_physmem liblzma/check/check liblzma/check/crc32_fast\
	liblzma/check/crc64_fast liblzma/check/sha256\
	liblzma/common/alone_decoder liblzma/common/alone_encoder\
	liblzma/common/auto_decoder liblzma/common/block_buffer_decoder\
	liblzma/common/block_buffer_encoder liblzma/common/block_decoder\
	liblzma/common/block_encoder liblzma/common/block_header_decoder\
	liblzma/common/block_header_encoder liblzma/common/block_util\
	liblzma/common/common liblzma/common/easy_buffer_encoder\
	liblzma/common/easy_decoder_memusage liblzma/common/easy_encoder\
	liblzma/common/easy_encoder_memusage liblzma/common/easy_preset\
	liblzma/common/file_info liblzma/common/filter_buffer_decoder\
	liblzma/common/filter_buffer_encoder liblzma/common/filter_common\
	liblzma/common/filter_decoder liblzma/common/filter_encoder\
	liblzma/common/filter_flags_decoder\
	liblzma/common/filter_flags_encoder\
	liblzma/common/hardware_physmem liblzma/common/index\
	liblzma/common/index_decoder liblzma/common/index_encoder\
	liblzma/common/index_hash liblzma/common/stream_buffer_decoder\
	liblzma/common/stream_buffer_encoder liblzma/common/stream_decoder\
	liblzma/common/stream_encoder liblzma/common/stream_flags_common\
	liblzma/common/stream_flags_decoder\
	liblzma/common/stream_flags_encoder\
	liblzma/common/string_conversion liblzma/common/vli_decoder\
	liblzma/common/vli_encoder liblzma/common/vli_size\
	liblzma/lz/lz_decoder liblzma/lz/lz_encoder liblzma/lz/lz_encoder_mf\
	liblzma/lzma/fastpos_table liblzma/lzma/lzma2_decoder\
	liblzma/lzma/lzma2_encoder liblzma/lzma/lzma_decoder\
	liblzma/lzma/lzma_encoder liblzma/lzma/lzma_encoder_optimum_fast\
	liblzma/lzma/lzma_encoder_optimum_normal\
	liblzma/lzma/lzma_encoder_presets liblzma/rangecoder/price_table
XZFLAGS=\
	-DHAVE_CHECK_CRC32 -DHAVE_CHECK_CRC64 -DHAVE_CHECK_SHA256\
	-DHAVE_DECODERS -DHAVE_DECODER_LZMA1 -DHAVE_DECODER_LZMA2\
	-DHAVE_ENCODERS -DHAVE_ENCODER_LZMA1 -DHAVE_ENCODER_LZMA2\
	-DHAVE_INTTYPES_H -DHAVE_MF_BT2 -DHAVE_MF_BT3 -DHAVE_MF_BT4\
	-DHAVE_MF_HC3 -DHAVE_MF_HC4 -DHAVE_STDBOOL_H -DHAVE_STDINT_H\
	-DHAVE_VISIBILITY'='0 -DHAVE__BOOL -DNDEBUG\
	'-DPACKAGE_BUGREPORT="xz@tukaani.org"' '-DPACKAGE_NAME="XZ Utils"'\
	'-DPACKAGE_URL="https://tukaani.org/xz/"'\
	-DTUKLIB_CPUCORES_SCHED_GETAFFINITY -DTUKLIB_PHYSMEM_SYSCONF\
	-DTUKLIB_SYMBOL_PREFIX'='lzma_ -D_ALL_SOURCE -D_DARWIN_C_SOURCE\
	-D_GNU_SOURCE -D_NETBSD_SOURCE -D_OPENBSD_SOURCE\
	-D_POSIX_PTHREAD_SEMANTICS -D_TANDEM_SOURCE -D__EXTENSIONS__\
	-I$XZ/src/liblzma/api -I$XZ/src/liblzma/common\
	-I$XZ/src/liblzma/check -I$XZ/src/liblzma/lz\
	-I$XZ/src/liblzma/rangecoder -I$XZ/src/liblzma/lzma\
	-I$XZ/src/liblzma/delta -I$XZ/src/liblzma/simple -I$XZ/src/common

all:V: game rt lib clib lists

game:V: $FT9/include/ft2build.h ${GAME:%=$OUT/%.c}

# made once; mk does not see what a unit includes, so after a change
# remove the C of the units that include FreeType (grep -l ft2build)
$FT9/include/ft2build.h:
	rc edg/plan9/ft9.rc $FT $FT9
rt:V: ${RT:%=$OUT/rt/%.c}
lib:V: ${LIB:%=$OUT/libcxx/%.c} $OUT/libcxx/ottd_new.c
clib:V: ${ZL:%=$OUT/c/zlib/%.c} ${XZL:%=$OUT/c/xz/%.c}

# cpfe.rc: one unit, its log beside it
$OUT/src/%.c:	$SRC/src/%.cpp
	noinl=()
	if(~ src/$stem $NOINLINE)
		noinl=--no_inlining
	rc edg/plan9/cpfe.rc $OUT/src/$stem $prereq $noinl $CXXFLAGS $GAMEFLAGS

# fmt's two units are .cc
$OUT/src/3rdparty/fmt/%.c:	$SRC/src/3rdparty/fmt/%.cc
	rc edg/plan9/cpfe.rc $OUT/src/3rdparty/fmt/$stem $prereq $CXXFLAGS $GAMEFLAGS

# rev.cpp includes the host's paths to the sources: ours instead
$OUT/generated/rev.c:	$GEN/rev.cpp
	mkdir -p $OUT/generated
	here=`{pwd}
	sed 's,^#include ".*/src-p9/src/,#include "'$here/$SRC'/src/,' $prereq >$OUT/generated/rev.cpp
	rc edg/plan9/cpfe.rc $OUT/generated/rev $OUT/generated/rev.cpp $CXXFLAGS $GAMEFLAGS

$OUT/rt/%.c:	$EDG/lib_src/%.c
	rc edg/plan9/cpfe.rc $OUT/rt/$stem $prereq $RTFLAGS

$OUT/libcxx/ottd_new.c:	edg/libsrc/ottd_new.cpp
	rc edg/plan9/cpfe.rc $OUT/libcxx/ottd_new $prereq $CXXFLAGS $LIBFLAGS

$OUT/libcxx/%.c:	$LLVM/libcxx/src/%.cpp
	rc edg/plan9/cpfe.rc $OUT/libcxx/$stem $prereq $CXXFLAGS $LIBFLAGS

$OUT/c/zlib/%.c:	$ZLIB/%.c
	rc edg/plan9/cpfe.rc $OUT/c/zlib/$stem $prereq $CFLAGS $ZFLAGS

$OUT/c/xz/%.c:	$XZ/src/%.c
	rc edg/plan9/cpfe.rc $OUT/c/xz/$stem $prereq $CFLAGS $XZFLAGS

# mkfile's lists, as edg/stage.py writes them
lists:V:
	cd $OUT
	fn l { for(f in `{walk -f $* | grep '\.c$' | sort}) echo $f | sed 's/\.c$//' }
	l generated src >units.game.new
	l rt >units.rt.new
	l libcxx >units.lib.new
	l c >units.clib.new
	for(k in game rt lib clib){
		if(cmp -s units.$k.new units.$k) rm units.$k.new
		if not mv units.$k.new units.$k
	}
