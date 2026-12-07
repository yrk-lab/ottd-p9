/*
 * 9legacy's compare and swap for atom_p9.c: its libc's cas32 and cas64
 * (CMPXCHGQ on amd64, CMPXCHG8B on 386), which libc.h does not
 * declare.  9legacy has no atomic(2).
 */
#include <u.h>
#include <libc.h>

int	cas64(u64int*, u64int, u64int);

int
atcas32(u32int *p, u32int old, u32int new)
{
	return cas32(p, old, new);
}

int
atcas64(u64int *p, u64int old, u64int new)
{
	return cas64(p, old, new);
}
