# translate.mk: OpenTTD to C with EDG's cpfe (cxx=edg)
# usage: mk -f edg/plan9/translate.mk	(in the repository's root)

# On Plan 9 with a cpfe that runs there, or on Linux (edg/build.sh):
# the game's units (units.game), EDG's runtime, libc++'s sources, zlib
# and liblzma, into $OUT, beside each its log; then the unit lists
# mkfile reads.  Each unit puts out the template instances it uses
# under #pragma dupok (--kencc_dupok --instantiate used) and the loader
# keeps one.  Every path can be given on mk's command line; the
# defaults are the Linux build's work/ layout.

MKSHELL=$PLAN9/bin/rc
objtype=amd64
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
# edg9 and EDG (edg9's patches applied), the C library under them, an
# llvm-project tree of the fork's branch plan9-libcxx17, and the cpfe
E9=$W/edg9
EDG=$W/edg
CXX9=$W/cxx9
LLVM=$W/llvm17
CPFE=$home/bin/$objtype/cpfe
NINE=

INC=edg/include
BASE=\
	--edg_base_dir $E9/edg/base --target plan9_$objtype\
	--kencc_packed_layout '-D_Noreturn=' --preinclude u.h\

SYSINC=\
	--sys_include $CXX9/edg/include\
	--sys_include $CXX9/include\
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
	--sys_include $LLVM/libcxx/include\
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

# EDG's runtime (edg9's mkfile's RT), with the program's layout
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

# libc++'s sources (edg9's libcxx/mkfile's SRC), less functional.cpp: it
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
	locale ios ios.instantiations iostream regex
LIBFLAGS=-D_LIBCPP_BUILDING_LIBRARY -I$LLVM/libcxx/src -I$LLVM/libcxx/src/include

# zlib and liblzma in cpfe's C mode (stdarg is u.h's macros)
CFLAGS=$BASE --c11 --clang --clang_version 170000 --no_stdarg_builtin\
	--preinclude $INC/ottd9c.h $SYSINC
<tr/clib.mk

all:V: game rt lib clib lists ctors

game:V: $FT9/include/ft2build.h ${GAME:%=$OUT/%.c}

# made once; mk does not see what a unit includes, so after a change
# remove the C of the units that include FreeType (grep -l ft2build)
$FT9/include/ft2build.h:
	rc ./edg/plan9/ft9.rc $FT $FT9
rt:V: ${RT:%=$OUT/rt/%.c}
lib:V: ${LIB:%=$OUT/libcxx/%.c} $OUT/libcxx/edg9.c
clib:V: ${ZL:%=$OUT/c/zlib/%.c} ${XZL:%=$OUT/c/xz/%.c}

# cpfe.rc: one unit, its log beside it
$OUT/src/%.c:	$SRC/src/%.cpp
	noinl=()
	if(~ src/$stem $NOINLINE)
		noinl=--no_inlining
	rc ./edg/plan9/cpfe.rc $OUT/src/$stem $prereq $noinl $CXXFLAGS $GAMEFLAGS

# fmt's two units are .cc
$OUT/src/3rdparty/fmt/%.c:	$SRC/src/3rdparty/fmt/%.cc
	rc ./edg/plan9/cpfe.rc $OUT/src/3rdparty/fmt/$stem $prereq $CXXFLAGS $GAMEFLAGS

# rev.cpp includes the host's paths to the sources: ours instead
$OUT/generated/rev.c:	$GEN/rev.cpp
	mkdir -p $OUT/generated
	here=`{pwd}
	sed 's,^#include ".*/src-p9/src/,#include "'$here/$SRC'/src/,' $prereq >$OUT/generated/rev.cpp
	rc ./edg/plan9/cpfe.rc $OUT/generated/rev $OUT/generated/rev.cpp $CXXFLAGS $GAMEFLAGS

$OUT/rt/%.c:	$EDG/lib_src/%.c
	rc ./edg/plan9/cpfe.rc $OUT/rt/$stem $prereq $RTFLAGS

$OUT/libcxx/edg9.c:	$E9/libcxx/src/edg9.cpp
	rc ./edg/plan9/cpfe.rc $OUT/libcxx/edg9 $prereq $CXXFLAGS $LIBFLAGS

$OUT/libcxx/%.c:	$LLVM/libcxx/src/%.cpp
	rc ./edg/plan9/cpfe.rc $OUT/libcxx/$stem $prereq $CXXFLAGS $LIBFLAGS

$OUT/c/zlib/%.c:	$ZLIB/%.c
	rc ./edg/plan9/cpfe.rc $OUT/c/zlib/$stem $prereq $CFLAGS $ZFLAGS

$OUT/c/xz/%.c:	$XZ/src/%.c
	rc ./edg/plan9/cpfe.rc $OUT/c/xz/$stem $prereq $CFLAGS $XZFLAGS

# mkfile's lists, kept if they are the same: mk goes by the times
lists:V:
	fn l {
		k=$1
		shift
		for(i) echo $i >>$OUT/units.$k.new
		if(cmp -s $OUT/units.$k.new $OUT/units.$k) rm $OUT/units.$k.new
		if not mv $OUT/units.$k.new $OUT/units.$k
	}
	rm -f $OUT/units.*.new
	l game $GAME
	l rt rt/^$RT
	l lib libcxx/^($LIB edg9)
	l clib c/zlib/^$ZL c/xz/^$XZL

# the table of static constructors that EDG's runtime calls
# (static_init.c), as edg9's munch makes it, but from the C: nm takes
# many minutes over the game's objects
ctors:V:	game lib clib
	fns=`{grep -h __sti__ $OUT/^$GAME^.c $OUT/libcxx/^($LIB edg9)^.c |\
		awk '{
			while(match($0, /__sti__[A-Za-z0-9_]*/)){
				print substr($0, RSTART, RLENGTH)
				$0 = substr($0, RSTART+RLENGTH)
			}
		}' | sort -u}
	{
		echo 'typedef void (*PFV)(void);'
		for(f in $fns)
			echo 'extern void '$f'(void);'
		echo 'PFV _ctors[] = {'
		for(f in $fns)
			echo '	'$f','
		echo '	0,'
		echo '};'
	} >$OUT/ctors.c.new
	if(cmp -s $OUT/ctors.c.new $OUT/ctors.c) rm $OUT/ctors.c.new
	if not mv $OUT/ctors.c.new $OUT/ctors.c
