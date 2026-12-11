/*
 * Preincluded in every C unit (zlib, liblzma): what clang mode lets
 * through that 6c has not.
 */
#define __builtin_expect(x, y)	(x)
