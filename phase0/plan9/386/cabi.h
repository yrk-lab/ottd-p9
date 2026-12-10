/*
 * The C ABI the translated code was compiled for, i386 Linux (ILP32)
 * with glibc's 64-bit off_t and time_t (-D_FILE_OFFSET_BITS=64
 * -D_TIME_BITS=64: ../../common.sh), where u.h does not describe it:
 * the runtime's copies of glibc's structures and sizes, as
 * ../amd64/cabi.h has them for x86-64.  The structures are packed and
 * laid out field by field at glibc's offsets: i386 aligns 64-bit
 * fields to 4 bytes only.
 */

/*
 * The program's long and ssize_t: signed and pointer-sized, as u.h's
 * uintptr is its size_t (u.h's intptr would do, but 9legacy's older
 * u.h's have none).
 */
typedef long	Clong;

enum
{
	Glibcfile	= 148,	/* sizeof(FILE) */
	Sigactsize	= 140,	/* sizeof(struct sigaction) */
};

/* uname's machine */
static char	Cmachine[] = "386";

/* A va_list as the translated code passes it: i386's is the Plan 9 va_list itself */
#define	cva(ap)	((va_list)(ap))

typedef struct Ctimespec Ctimespec;
typedef struct Cstat Cstat;
typedef struct Cdirent Cdirent;
typedef struct Ctm Ctm;
typedef struct Cstatvfs Cstatvfs;

#pragma pack on

/* 16 bytes: the nanoseconds are a 32-bit long, then padding */
struct Ctimespec
{
	vlong	sec;
	long	nsec;
	long	pad;
};

/* glibc struct stat64 (time64): 108 bytes */
struct Cstat
{
	uvlong	dev;		/* 0 */
	uvlong	ino;		/* 8 */
	uint	mode;		/* 16 */
	uint	nlink;		/* 20 */
	uint	uid;		/* 24 */
	uint	gid;		/* 28 */
	uvlong	rdev;		/* 32 */
	vlong	size;		/* 40 */
	int	blksize;	/* 48 */
	vlong	blocks;		/* 52 */
	Ctimespec	atim;	/* 60 */
	Ctimespec	mtim;	/* 76 */
	Ctimespec	ctim;	/* 92 */
};

/* glibc struct dirent64: d_name at offset 19, 276 bytes */
struct Cdirent
{
	uvlong	ino;
	vlong	off;
	ushort	reclen;
	uchar	type;
	char	name[256];
	uchar	pad[1];
};

/* glibc struct tm: 44 bytes */
struct Ctm
{
	int	sec;
	int	min;
	int	hour;
	int	mday;
	int	mon;
	int	year;
	int	wday;
	int	yday;
	int	isdst;
	long	gmtoff;		/* 36 */
	char	*zone;		/* 40 */
};

/* glibc struct statvfs64: 96 bytes */
struct Cstatvfs
{
	ulong	bsize;		/* 0 */
	ulong	frsize;		/* 4 */
	uvlong	blocks;		/* 8 */
	uvlong	bfree;
	uvlong	bavail;
	uvlong	files;
	uvlong	ffree;
	uvlong	favail;		/* 48 */
	ulong	fsid;		/* 56 */
	int	unused;
	ulong	flag;		/* 64 */
	ulong	namemax;	/* 68 */
	int	spare[6];
};

#pragma pack off

/*
 * what main (libc_p9.c) sets up first for the architecture: the x87 in
 * double precision (fpdouble_p9.c, 386/fpdouble_goken.s), so doubles
 * round as amd64's and every Plan 9's do
 */
void	p9fpdouble(void);
#define p9archinit()	p9fpdouble()

/*
 * thread9f.c's first frame for a thread: longjmp returns to the pc it
 * finds at j[JMPBUFSP], which leaves the stack a word higher, at the
 * first argument's word: the stack pointer to give it is this many
 * words below the frame
 */
#define Launchwords	2
