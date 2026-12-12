/*
 * glibc's names on 32-bit ARM with 64-bit off_t and time_t
 * (-D_FILE_OFFSET_BITS=64 -D_TIME_BITS=64: bin/defs.sh) for calls the
 * runtime has under their usual names, those types 64 bits wide as on
 * amd64.  Found by the __REDIRECT declarations of glibc's headers.
 * ../rename.h includes this, then renames the usual names.
 * The same as i386's (../386/names.h): glibc's __REDIRECT declarations
 * are those of every 32-bit target.
 */
#define __clock_gettime64	clock_gettime
#define __fstat64_time64	fstat
#define __getsockopt64	getsockopt
#define __gmtime64_r	gmtime_r
#define __ioctl_time64	ioctl
#define __localtime64_r	localtime_r
#define __lstat64_time64	lstat
#define __nanosleep64	nanosleep
#define __pthread_cond_clockwait64	pthread_cond_clockwait
#define __pthread_cond_timedwait64	pthread_cond_timedwait
#define __select64	select
#define __setsockopt64	setsockopt
#define __stat64_time64	stat
#define __time64	time
#define __utimensat64	utimensat
#define fopen64	fopen
#define fseeko64	fseeko
#define ftello64	ftello
#define ftruncate64	ftruncate
#define lseek64	lseek
#define open64	open
#define openat64	openat
#define readdir64	readdir
#define sendfile64	sendfile
#define statvfs64	statvfs
#define truncate64	truncate

/* __THREW__ (../rename.h): pointer-sized, as llvm-cbe declares it */
extern unsigned int *eh_self(void);
