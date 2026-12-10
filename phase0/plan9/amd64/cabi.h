/*
 * The C ABI the translated code was compiled for, x86-64 Linux (LP64),
 * where u.h does not describe it: the runtime's copies of glibc's
 * structures and sizes.  Its long and size_t are Clong (below) and
 * u.h's uintptr (../libc_p9.c).  The runtime (../libc_p9.c, ../os_p9.c, ...)
 * is written in these, so that it serves every architecture;
 * ../386/cabi.h is i386's.  The build puts this directory in the include path
 * (../../tu/build.sh: -I$P0/plan9/$ARCH).
 */

/*
 * The program's long and ssize_t: signed and pointer-sized, as u.h's
 * uintptr is its size_t (u.h's intptr would do, but 9legacy's older
 * u.h's have none).
 */
typedef vlong	Clong;

enum
{
	Glibcfile	= 216,	/* sizeof(FILE) */
	Sigactsize	= 152,	/* sizeof(struct sigaction) */
};

/* uname's machine */
static char	Cmachine[] = "amd64";

/*
 * A va_list as the translated code passes it to vprintf and the like:
 * x86-64's is a pointer to a 24-byte __va_list_tag, whose first word
 * the translated va_start (../shim/stdarg.h) makes the Plan 9 va_list.
 */
#define	cva(ap)	(*(va_list*)(ap))

typedef struct Ctimespec Ctimespec;
typedef struct Cstat Cstat;
typedef struct Cdirent Cdirent;
typedef struct Ctm Ctm;
typedef struct Cstatvfs Cstatvfs;

struct Ctimespec
{
	vlong	sec;
	vlong	nsec;
};

/* glibc struct stat: 144 bytes */
struct Cstat
{
	uvlong	dev;
	uvlong	ino;
	uvlong	nlink;
	uint	mode;
	uint	uid;
	uint	gid;
	int	pad0;
	uvlong	rdev;
	vlong	size;
	vlong	blksize;
	vlong	blocks;
	Ctimespec	atim;
	Ctimespec	mtim;
	Ctimespec	ctim;
	vlong	reserved[3];
};

/* glibc struct dirent: d_name at offset 19, 280 bytes */
#pragma pack on
struct Cdirent
{
	uvlong	ino;
	vlong	off;
	ushort	reclen;
	uchar	type;
	char	name[256];
	uchar	pad[5];
};
#pragma pack off

/* glibc struct tm */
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
	int	pad;
	vlong	gmtoff;
	char	*zone;
};

/* glibc struct statvfs */
struct Cstatvfs
{
	uvlong	bsize;
	uvlong	frsize;
	uvlong	blocks;
	uvlong	bfree;
	uvlong	bavail;
	uvlong	files;
	uvlong	ffree;
	uvlong	favail;
	uvlong	fsid;
	uvlong	flag;
	uvlong	namemax;
	int	spare[6];
};

/* what main (libc_p9.c) sets up first for the architecture: nothing */
#define p9archinit()

/*
 * thread9f.c's first frame for a thread: longjmp returns to the pc it
 * finds at j[JMPBUFSP], which leaves the stack a word higher, at the
 * first argument's word: the stack pointer to give it is this many
 * words below the frame
 */
#define Launchwords	2
