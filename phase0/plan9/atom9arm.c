/*
 * 9legacy's compare and swap for atom_p9.c on arm: its libc's cas (LDREX
 * and STREX), and no 64-bit one, so 64-bit words are compared and
 * swapped under a lock, as 9front's acasv does on arm.  Every 64-bit
 * atomic in atom_p9.c is an atcas64, so the lock covers them all.
 */
#include <u.h>
#include <libc.h>

int	cas(ulong*, ulong, ulong);

static Lock lk64;

int
atcas32(u32int *p, u32int old, u32int new)
{
	return cas((ulong*)p, old, new);
}

int
atcas64(u64int *p, u64int old, u64int new)
{
	int r;

	lock(&lk64);
	r = *p == old;
	if(r)
		*p = new;
	unlock(&lk64);
	return r;
}
