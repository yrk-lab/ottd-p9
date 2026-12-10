/* <setjmp.h> for translated code on Plan 9 arm: Plan 9's own setjmp and
 * longjmp (libc).  The jmp_buf storage the program reserves is glibc's
 * (392 bytes on ARM), larger than Plan 9's, so casting it to this type is safe. */
typedef unsigned long	jmp_buf[2];
int	setjmp(jmp_buf);
void	longjmp(jmp_buf, int);
