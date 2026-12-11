/*
 * Preincluded in every OpenTTD unit: what OpenTTD calls that the
 * edg9 headers do not declare (ottd/rt).
 */
#include <sys/types.h>
extern "C" {
pid_t	fork(void);
pid_t	setsid(void);
int	dup2(int, int);
int	__ottd_dup(int);
void	_exit(int);
}
/* clang mode lets it through to the C */
#define __builtin_expect(x, y)	(x)
/* clang mode passes these to the C undeclared: the library's */
#define __builtin_acosf	acosf
#define __builtin_asinf	asinf
#define __builtin_atan2f	atan2f
#define __builtin_atanf	atanf
#define __builtin_cosf	cosf
#define __builtin_expf	expf
#define __builtin_fabs	fabs
#define __builtin_fabsf	fabsf
#define __builtin_llabs	llabs
#define __builtin_log10f	log10f
#define __builtin_logf	logf
#define __builtin_modff	modff
#define __builtin_powf	powf
#define __builtin_round	round
#define __builtin_sinf	sinf
#define __builtin_sqrt	sqrt
#define __builtin_sqrtf	sqrtf
#define __builtin_tanf	tanf
#define __builtin_assume(x)	((void)0)
#define __builtin_signbit(x)	__ottd_signbit((double)(x))
#define __builtin_addcll	__ottd_addcll
extern "C" {
int	__ottd_signbit(double);
unsigned long long	__ottd_addcll(unsigned long long, unsigned long long, unsigned long long, unsigned long long*);
float	acosf(float), asinf(float), atanf(float), atan2f(float, float), cosf(float), sinf(float), tanf(float);
float	expf(float), logf(float), log10f(float), powf(float, float), sqrtf(float), fabsf(float), modff(float, float*);
double	fabs(double), sqrt(double), round(double);
long long	llabs(long long);
}
/* Plan 9's dup takes two descriptors */
inline int dup(int fd) { return __ottd_dup(fd); }
/* libdraw's _screen is another thing */
#define _screen	_ottd_screen
