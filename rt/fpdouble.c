/*
 * p9fpdouble: the x87 to double precision, as 386 Plan 9 already starts
 * a process (the kernel's FCW 0x0232; goken's runs on Linux, which does
 * not: 386/fpdoublegoken.s).  Linked into 386 Plan 9 builds only
 * (../tr/build.sh); libc.c's main calls it through cabi.h's
 * p9archinit.
 */
#include <u.h>
#include <libc.h>

void
p9fpdouble(void)
{
	setfcr((getfcr() & ~FPPMASK) | FPPDBL);
}
