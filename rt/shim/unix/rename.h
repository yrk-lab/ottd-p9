/*
 * The C library names of translated code on Linux (mk SYS=linux, with
 * glibc: tr/build.sh's config.linux), in place of ../rename.h: glibc's
 * own, but main, which mainunix.c calls as c_main after the
 * constructors, the pthread calls, which are the program's threads
 * (thread.c), the globals libdraw has too, and __THREW__, the thread's
 * exception state (../rename.h).  First glibc's math.h with
 * the declarations that take pointers out of the way: cbe declares
 * those with void*.
 */
#define modf glibc_modf
#define modff glibc_modff
#define modfl glibc_modfl
#define frexp glibc_frexp
#define frexpf glibc_frexpf
#define frexpl glibc_frexpl
#define remquo glibc_remquo
#define remquof glibc_remquof
#define remquol glibc_remquol
#define lgamma_r glibc_lgamma_r
#define lgammaf_r glibc_lgammaf_r
#define sincos glibc_sincos
#define sincosf glibc_sincosf
#include <math.h>
#undef modf
#undef modff
#undef modfl
#undef frexp
#undef frexpf
#undef frexpl
#undef remquo
#undef remquof
#undef remquol
#undef lgamma_r
#undef lgammaf_r
#undef sincos
#undef sincosf

#define main c_main
#define pthread_create c_pthread_create
#define pthread_join c_pthread_join
#define pthread_detach c_pthread_detach
#define pthread_self c_pthread_self
#define pthread_setname_np c_pthread_setname_np
#define pthread_key_create c_pthread_key_create
#define pthread_setspecific c_pthread_setspecific
#define pthread_getspecific c_pthread_getspecific
#define pthread_mutex_init c_pthread_mutex_init
#define pthread_mutex_destroy c_pthread_mutex_destroy
#define pthread_mutex_lock c_pthread_mutex_lock
#define pthread_mutex_trylock c_pthread_mutex_trylock
#define pthread_mutex_unlock c_pthread_mutex_unlock
#define pthread_mutexattr_init c_pthread_mutexattr_init
#define pthread_mutexattr_destroy c_pthread_mutexattr_destroy
#define pthread_mutexattr_settype c_pthread_mutexattr_settype
#define pthread_cond_destroy c_pthread_cond_destroy
#define pthread_cond_signal c_pthread_cond_signal
#define pthread_cond_broadcast c_pthread_cond_broadcast
#define pthread_cond_wait c_pthread_cond_wait
#define pthread_cond_timedwait c_pthread_cond_timedwait
#define pthread_cond_clockwait c_pthread_cond_clockwait

#define display p_display
#define font p_font
#define screen p_screen
#define _screen p__screen

#include <stdint.h>
extern uintptr_t *eh_self(void);
#define __THREW__ (*eh_self())
