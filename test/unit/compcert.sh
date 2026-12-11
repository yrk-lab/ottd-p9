#!/bin/bash
# compcert: goken9cc's CompCert benchmarks through one.sh, against native and Results/prog
# usage: test/unit/compcert.sh [prog...]
. "$(dirname "$0")/../../bin/defs.sh"

dir=$goken/benchs/compcert
progs=${*:-"fib integr qsort fft fftsp fftw sha1 sha3 aes almabench lists binarytrees
	fannkuch knucleotide mandelbrot nbody nsieve nsievebits spectral vmach bisect chomp
	perlin siphash24"}
pass=0
n=0
for p in $progs
do
	x=
	case $p in
	siphash24)	# goken edited it to get u64 etc. from its own u.h
		x='-include stdint.h -Du64=uint64_t -Du32=uint32_t -Du8=uint8_t' ;;
	esac
	n=$((n+1))
	r=$("$repo/test/unit/one.sh" -x "$x" -e "$dir/Results/$p" "$dir/$p.c")
	echo "$r"
	case $r in
	*': PASS')	pass=$((pass+1)) ;;
	esac
done
echo "compcert: $pass/$n"
[ $pass -eq $n ]
