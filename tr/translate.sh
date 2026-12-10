#!/bin/bash
# translate: OpenTTD's units, zlib's and liblzma's to LLVM bitcode, into work/tr/ir
# usage: [arch=386|arm] tr/translate.sh

# Every unit of build-p9 (compile_commands.json), zlib and liblzma, for
# the unit by unit translation (buildtu.sh).  defs.sh first for the
# translator's settings (triple, cflags), then ottddefs.sh for
# OpenTTD's; each its own out and work, not the caller's or the other's.
out= work=
. "$(dirname "$0")/../bin/defs.sh"
out= work=
. "$(dirname "$0")/../bin/ottddefs.sh"

# zlib's library sources, translated with the program (doc/phase2.md)
zlibsrcs='adler32 compress crc32 deflate gzclose gzlib gzread gzwrite infback inffast inflate inftrees trees uncompr zutil'

# liblzma, configured down with its own CMake build (only its compile
# commands are used: the defines it chose): LZMA1/LZMA2 only (what .xz
# saves use; no BCJ filters, microlzma, lzip), no threads, no CLMUL or
# other CPU-specific CRC, no unaligned-access fast paths (they are SSE2
# code: memcmplen, the dictionary copy), the range decoder in C
# (LZMA_RANGE_DECODER_CONFIG=0: on x86-64 it is inline assembly),
# static, no tools.  Each source is a unit; one is compiled again when
# its command or source changed.
xzopts='-DBUILD_SHARED_LIBS=OFF -DXZ_THREADS=no -DXZ_CLMUL_CRC=OFF -DXZ_ARM64_CRC32=OFF
-DXZ_LOONGARCH_CRC32=OFF -DTUKLIB_FAST_UNALIGNED_ACCESS=OFF -DXZ_NLS=OFF -DXZ_SANDBOX=no
-DXZ_ENCODERS=lzma1;lzma2 -DXZ_DECODERS=lzma1;lzma2 -DXZ_MICROLZMA_ENCODER=OFF
-DXZ_MICROLZMA_DECODER=OFF -DXZ_LZIP_DECODER=OFF -DXZ_TOOL_XZ=OFF -DXZ_TOOL_XZDEC=OFF
-DXZ_TOOL_LZMADEC=OFF -DXZ_TOOL_LZMAINFO=OFF -DXZ_TOOL_SCRIPTS=OFF -DXZ_DOC=OFF -DBUILD_TESTING=OFF'

lzma()
{
	local b=$work/build-xz o=$tr/ir/lzma n=0 src out cmd flags xzsrc
	if ! test -f "$b/compile_commands.json" ||
	  [ "$(cat "$b/opts" 2>/dev/null)" != "$xzopts" ]
	then
		rm -rf "${b:?}"
		cmake -S "$xz" -B "$b" -G Ninja -Wno-dev \
			-DCMAKE_C_COMPILER=clang-17 \
			-DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
			$xzopts \
			>"$work/build-xz.log" 2>&1 ||
			fatal "cannot configure xz: $work/build-xz.log"
		echo "$xzopts" >"$b/opts"
	fi
	# a line each: the source, a tab, its defines and includes, quoted;
	# the unit is named for its path under src/ (compile_commands.json
	# has real paths, and $xz may be through a link)
	xzsrc=$(realpath "$xz")/src/
	while IFS=$'\t' read -r src cmd
	do
		out=$o/${src#"$xzsrc"}
		out=${out%.c}.bc
		mkdir -p "$(dirname "$out")"
		# shell-quoted: PACKAGE_NAME is "XZ Utils"
		eval "flags=($cmd)"
		flags+=(-DLZMA_RANGE_DECODER_CONFIG=0 $xzflags)
		cmd="$cflags $cmd -DLZMA_RANGE_DECODER_CONFIG=0${xzflags:+ $xzflags}"
		if ! [ "$out" -nt "$src" ] ||
		  [ "$(cat "${out%.bc}.cmd" 2>/dev/null)" != "$cmd" ]
		then
			clang-17 $cflags "${flags[@]}" -c -emit-llvm "$src" -o "$out" || return
			echo "$cmd" >"${out%.bc}.cmd"
		fi
		echo "$out" >>"$tr/ir/units.txt"
		n=$((n+1))
	done < <(python3 -c '
import json, shlex, sys
for c in json.load(open(sys.argv[1])):
	a = shlex.split(c["command"])
	keep = [x for x in a if x.startswith(("-D", "-I"))]
	print(c["file"] + "\t" + " ".join(shlex.quote(x) for x in keep))
' "$b/compile_commands.json")
	echo "liblzma: $n units"
}

test -f "$work/build-p9/compile_commands.json" || fatal 'no compile_commands.json: run tr/native.sh'
test -d "$zlib" || fatal "no $zlib: run bin/setupottd.sh"
test -d "$xz" || fatal "no $xz: run bin/setupottd.sh"
mkdir -p "$tr/ir/zlib" || exit
# the target and the architecture's flags (defs.sh, ottddefs.sh);
# FreeType's headers this architecture's (ft9.sh)
irtarget="--target=$triple $archflags $irflags" \
irld64=$ld64 \
irinclude="$work/ft9/include=$ft9/include" \
	python3 "$repo/tr/ir.py" "$work/build-p9/compile_commands.json" "$tr/ir" ||
	fatal 'ir failed'
for f in $zlibsrcs
do
	# as zlib's configure would on Linux
	clang-17 $cflags -DHAVE_UNISTD_H -DHAVE_STDARG_H -I"$zlib" -c -emit-llvm \
		"$zlib/$f.c" -o "$tr/ir/zlib/$f.bc" || fatal 'ir failed'
	echo "$tr/ir/zlib/$f.bc" >>"$tr/ir/units.txt"
done
echo "zlib: $(echo $zlibsrcs | wc -w) units"
lzma || fatal 'ir failed'
