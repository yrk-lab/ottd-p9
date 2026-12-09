/*
 * operator new and delete as i386 code names them: size_t is unsigned
 * int there, which the Itanium C++ ABI mangles j (amd64's unsigned long
 * is m: rt_p9.c).  Linked into the 32-bit builds, 386 and arm, only
 * (../tu/build.sh, arm/mkarch).
 */
#include <u.h>
#include <libc.h>

void	*_Znwm(uvlong);	/* rt_p9.c */

/* operator new(size_t) */
void*
_Znwj(ulong n)
{
	return _Znwm(n);
}

/* operator new[](size_t) */
void*
_Znaj(ulong n)
{
	return _Znwm(n);
}

/* operator new(size_t, const std::nothrow_t&) and new[] */
void*
_ZnwjRKSt9nothrow_t(ulong n, void*)
{
	return malloc(n ? n : 1);
}

void*
_ZnajRKSt9nothrow_t(ulong n, void*)
{
	return malloc(n ? n : 1);
}

/* operator delete(void*, size_t) */
void
_ZdlPvj(void *p, ulong)
{
	free(p);
}

/* operator delete[](void*, size_t) */
void
_ZdaPvj(void *p, ulong)
{
	free(p);
}
