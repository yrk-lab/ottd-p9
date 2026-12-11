/*
 * select over net_p9.c's c_select: glibc's fd_set (1024 bits) and its
 * struct timeval with 64-bit microseconds, converted here.
 */
#ifndef __OTTD_SYS_SELECT_H
#define __OTTD_SYS_SELECT_H
#include <sys/time.h>

#define FD_SETSIZE	1024
typedef struct {
	unsigned long long	fds_bits[FD_SETSIZE/64];
} fd_set;
#define FD_ZERO(s)	do { for(int __i = 0; __i < FD_SETSIZE/64; __i++) (s)->fds_bits[__i] = 0; } while(0)
#define FD_SET(d, s)	((s)->fds_bits[(d)/64] |= 1ULL<<((d)%64))
#define FD_CLR(d, s)	((s)->fds_bits[(d)/64] &= ~(1ULL<<((d)%64)))
#define FD_ISSET(d, s)	(((s)->fds_bits[(d)/64] & (1ULL<<((d)%64))) != 0)

extern "C" int	c_select(int, unsigned long long*, unsigned long long*, unsigned long long*, void*);

inline int
select(int n, fd_set *r, fd_set *w, fd_set *e, struct timeval *tv)
{
	long long t[2];

	if(tv == 0)
		return c_select(n, r ? r->fds_bits : 0, w ? w->fds_bits : 0, e ? e->fds_bits : 0, 0);
	t[0] = tv->tv_sec;
	t[1] = tv->tv_usec;
	return c_select(n, r ? r->fds_bits : 0, w ? w->fds_bits : 0, e ? e->fds_bits : 0, t);
}
#endif
