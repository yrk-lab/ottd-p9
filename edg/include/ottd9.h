/*
 * Preincluded in every OpenTTD unit: builtins that clang mode passes to
 * the C as they are and cxx9's edg/builtin.c has not.
 */
#define __builtin_expect(x, y)	(x)
#define __builtin_assume(x)	((void)0)
/* libdraw's _screen is another thing */
#define _screen	_ottd_screen
