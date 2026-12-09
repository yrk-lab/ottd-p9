/*
 * p9fpdouble: the x87 to double precision (53-bit significands), as the
 * Plan 9 kernel starts a 386 process (FCW 0x0232); Linux starts it in
 * extended precision (0x037f), where intermediate results round
 * otherwise than amd64's SSE doubles and Plan 9's: map generation
 * would differ.  goken's 386 libc has no setfcr (fpdouble_p9.c's).
 */
TEXT	p9fpdouble(SB), $4
	FSTCW	0(SP)
	MOVWLZX	0(SP), AX
	ANDL	$0xFFFFFCFF, AX
	ORL	$0x200, AX
	MOVW	AX, 0(SP)
	FLDCW	0(SP)
	RET
