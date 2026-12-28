#!/bin/bash
# translate: OpenTTD, libc++, zlib and liblzma to C, in work/tu
# usage: tr/translate.sh

# The game's units are the bitcode build's (tr/bitcode.sh); the rest is
# compiled to LLVM IR here.  Each unit is work/tu/ir/name.ll and becomes
# work/tu/c/name.c and name.i.c (cxx9's cbe/ll2c); units.game, units.lib
# (libc++) and units.c (zlib and liblzma) in work/tu name them for
# plan9/mkfile.  Only what changed is done again.
. "$(dirname "$0")/../bin/defs.sh"

tu=$work/tu
mkdir -p "$tu/ir" "$tu/c" || exit

# the game
test -f "$bc/compile_commands.json" || fatal "no $bc: run tr/bitcode.sh"
python3 "$repo/tr/units.py" "$bc/compile_commands.json" "$tu/ir" >"$tu/units.game" ||
	exit
echo "game: $(wc -l <"$tu/units.game") units"

# libc++ and libc++abi, less the parts cxx9 has its own of, and what
# catches the exceptions (cxx9's cbe/README.md)
python3 "$repo/tr/ir.py" \
	-x '^cxx_experimental|^abi_cxa_(guard|personality|thread_atexit|exception_storage)$' \
	"$tu/units.lib" cxx_="$llvmsrc/libcxx/src" abi_="$llvmsrc/libcxxabi/src" \
	cbe_catch="$cxx9/cbe/catch.cpp@abi_cxa_handlers" \
	-- "$libcxx/compile_commands.json" -U__SIZEOF_INT128__ ||
	exit

# ir name source flags...: a unit in C, to IR if it or its flags changed
ir()
{
	local o=$tu/ir/$1.ll src=$2
	shift 2
	set -- "$clang/clang" $target -isystem "$inc/c" -O1 -g0 -w "$@" -S -emit-llvm "$src"
	if ! [ "$o" -nt "$src" ] || [ "$(cat "$o.cmd" 2>/dev/null)" != "$*" ]
	then
		"$@" -o "$o" && echo "$*" >"$o.cmd"
	fi
}

ir rt_emutls "$llvmsrc/compiler-rt/lib/builtins/emutls.c" &&
	echo rt_emutls >>"$tu/units.lib" || fatal 'emutls failed'

# zlib and liblzma: their lists and flags are mk's (clib.mk)
ZLIB=$zlib XZ=$xz
mkvar()
{
	eval "$1=($(sed -n ':a; /\\$/{N; s/\\\n//; ba}; s/^'"$1"'=//p' "$repo/tr/clib.mk"))"
}
mkvar ZL
mkvar ZFLAGS
mkvar XZL
mkvar XZFLAGS
for f in "${ZL[@]}"
do
	ir "z_$f" "$zlib/$f.c" "${ZFLAGS[@]}" && echo "z_$f" || fatal 'zlib failed'
done >"$tu/units.c" || exit
for f in "${XZL[@]}"
do
	n=xz_${f//\//_}
	ir "$n" "$xz/src/$f.c" "${XZFLAGS[@]}" && echo "$n" || fatal 'liblzma failed'
done >>"$tu/units.c" || exit
echo "zlib and liblzma: $(wc -l <"$tu/units.c") units"

export cxx9 llvm
cat "$tu"/units.{game,lib,c} |
	xargs -P "$(nproc)" -I{} "$repo/tr/unit.sh" "$tu/ir/{}.ll" "$tu/c" ||
	fatal "ll2c failed; logs in $tu/c"
echo "translated: $tu"
