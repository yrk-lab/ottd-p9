/*
 * stdio.h for FreeType, whose p9lib.h includes it after libc.h: cxx9's
 * stdio (its rt/stdio.c), which the program is linked with, as far as
 * FreeType calls it.  /sys/include/stdio.h is libstdio's: its fread has
 * 32-bit counts, cxx9's 64-bit ones, whose upper halves were then what
 * the stack had there.
 */
#define NULL	((void*)0)
#define SEEK_SET	0
#define SEEK_CUR	1
#define SEEK_END	2

typedef struct FILE FILE;

FILE*	fopen(char*, char*);
int	fclose(FILE*);
usize	fread(void*, usize, usize, FILE*);
int	fseek(FILE*, long, int);
long	ftell(FILE*);
int	snprintf(char*, usize, char*, ...);
