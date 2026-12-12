/*
 * main for separately translated units (../tr) built on Linux with
 * the system's C library (mk SYS=linux): shim/unix/rename.h renames the
 * program's main c_main, and its static constructors are in
 * __p9_ctors (ctors.c), run first, as libc.c's main does on
 * Plan 9.
 */
#include <stdlib.h>

int	c_main(int, char**);
void	__p9_ctors(void);

int
main(int argc, char **argv)
{
	__p9_ctors();
	exit(c_main(argc, argv));
}
