/*
 * The C library names of translated code (tr/unit.sh puts this before
 * llvm-cbe's C) that Plan 9's libc lacks or has with another ABI (long is
 * 32 bits on Plan 9 amd64): libc.c, os.c and net.c define them as c_<name>;
 * the pthread calls are the program's threads (thread.c).  Then the
 * globals Plan 9's libraries have too (libdraw's display), glibc's
 * _setjmp, which must be Plan 9's setjmp itself, and __THREW__, which
 * is the thread's exception state (../eh/eh.h, EH_TLS: the first field
 * of eh_self's); llvm-cbe's extern declaration of it declares eh_self
 * again.  names.h, the architecture's (shim/<arch>), first maps glibc's
 * other names for some of them (lseek64 for lseek on i386) and declares
 * eh_self.  Linux's is shim/unix/rename.h.
 */
#include <names.h>

#define printf c_printf
#define fprintf c_fprintf
#define vprintf c_vprintf
#define vfprintf c_vfprintf
#define snprintf c_snprintf
#define vsnprintf c_vsnprintf
#define putc c_putc
#define fputc c_fputc
#define putchar c_putchar
#define fputs c_fputs
#define puts c_puts
#define fwrite c_fwrite
#define fflush c_fflush
#define fopen c_fopen
#define fclose c_fclose
#define getc c_getc
#define fgetc c_fgetc
#define getchar c_getchar
#define fgets c_fgets
#define perror c_perror
#define strtol c_strtol
#define strtoul c_strtoul
#define atol c_atol
#define labs c_labs
#define strlen c_strlen
#define exit c_exit
#define stdin c_stdin
#define stdout c_stdout
#define stderr c_stderr
#define main c_main
#define stat c_stat
#define lstat c_lstat
#define fstat c_fstat
#define opendir c_opendir
#define readdir c_readdir
#define closedir c_closedir
#define mkdir c_mkdir
#define remove c_remove
#define rename c_rename
#define getcwd c_getcwd
#define realpath c_realpath
#define open c_open
#define read c_read
#define write c_write
#define lseek c_lseek
#define dup c_dup
#define close c_close
#define time c_time
#define strerror c_strerror
#define isatty c_isatty
#define fread c_fread
#define fseek c_fseek
#define fseeko c_fseeko
#define ftell c_ftell
#define ftello c_ftello
#define feof c_feof
#define ferror c_ferror
#define clearerr c_clearerr
#define fileno c_fileno
#define flockfile c_flockfile
#define funlockfile c_funlockfile
#define fflush_unlocked c_fflush_unlocked
#define ungetc c_ungetc
#define getwc c_getwc
#define ungetwc c_ungetwc
#define fputwc c_fputwc
#define vasprintf c_vasprintf
#define tan c_tan
#define socket c_socket
#define bind c_bind
#define listen c_listen
#define accept c_accept
#define connect c_connect
#define send c_send
#define sendto c_sendto
#define recv c_recv
#define recvfrom c_recvfrom
#define setsockopt c_setsockopt
#define getsockopt c_getsockopt
#define getsockname c_getsockname
#define getpeername c_getpeername
#define getaddrinfo c_getaddrinfo
#define freeaddrinfo c_freeaddrinfo
#define getnameinfo c_getnameinfo
#define gai_strerror c_gai_strerror
#define getifaddrs c_getifaddrs
#define freeifaddrs c_freeifaddrs
#define select c_select
#define ioctl c_ioctl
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

#define _setjmp setjmp
#define __THREW__ (*eh_self())
