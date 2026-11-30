/*
 * The POSIX/Linux operating-system calls OpenTTD (and libc++) make, on
 * Plan 9: files with POSIX flags, process, time, user and system
 * information, randomness, sleeping.  Signals, backtraces and dynamic
 * loading are accepted and fail cleanly.  Sockets, and close and
 * ioctl, which take sockets, are in net_p9.c (9front) or net_none.c
 * (goken).  Structures are glibc's x86-64
 * layouts and error numbers Linux's, as the translated code was
 * compiled against.
 * Names that Plan 9 libc also has, with another meaning or ABI, are
 * renamed by lower.py --libc to c_<name>.
 */
#include <u.h>
#include <libc.h>

int	*__errno_location(void);	/* libc_p9.c */
void	c_seterrno(void);
char	*strerror_r(int, char*, uvlong);
void	netflush(void);		/* net_p9.c, net_none.c */

enum
{
	/* Linux open(2) flags */
	Oaccmode	= 03,
	Ocreat		= 0100,
	Oexcl		= 0200,
	Otrunc		= 01000,
	Oappend		= 02000,

	/* Linux errno */
	Eexist		= 17,
	Einval		= 22,
	Enosys		= 38,

	/* the *at calls */
	Atfdcwd		= -100,

	/* sysconf */
	Scclktck	= 2,
	Scpagesize	= 30,
	Scnprocconf	= 83,
	Scnproconln	= 84,
	Scphyspages	= 85,
	Scavphyspages	= 86,
	Pagesize	= 4096,	/* sysconf's */
};

static void
seterr(int e)
{
	*__errno_location() = e;
}

/*
 * getuser, sysname and truerand as 9front's libc has them, from the
 * same /dev files, with fallbacks: goken's Linux-hosted libc (the fast
 * test loop) has none of them.
 */
static char*
devfile(char *path, char *env, char *dflt, char *buf, int n)
{
	int fd, r;
	char *e;

	fd = open(path, OREAD);
	if(fd >= 0){
		r = read(fd, buf, n - 1);
		close(fd);
		if(r > 0){
			buf[r] = 0;
			return buf;
		}
	}
	e = getenv(env);
	strecpy(buf, buf + n, e != nil ? e : dflt);
	free(e);
	return buf;
}

static char*
user(void)
{
	static char buf[64];

	return devfile("/dev/user", "user", "none", buf, sizeof buf);
}

static char*
sysnam(void)
{
	static char buf[64];

	return devfile("/dev/sysname", "sysname", "plan9", buf, sizeof buf);
}

static ulong
random32(void)
{
	static int fd = -2;
	ulong r;

	if(fd == -2)
		fd = open("/dev/random", OREAD);
	if(fd >= 0 && read(fd, &r, sizeof r) == sizeof r)
		return r;
	return nsec() * 1103515245 + 12345;
}

/*
 * Files.  Plan 9's read and write return a 32-bit long; these return
 * the LP64 ssize_t.  POSIX open flags are mapped to Plan 9 modes; a new
 * file is made with create.
 */

int
c_open(char *path, int flags, ...)
{
	va_list arg;
	int fd, mode, perm;
	Dir *d;

	perm = 0666;
	if(flags & Ocreat){
		va_start(arg, flags);
		perm = va_arg(arg, int);
		va_end(arg);
	}
	mode = flags & Oaccmode;	/* 0 1 2 are OREAD OWRITE ORDWR */
	if(flags & Otrunc)
		mode |= OTRUNC;
	fd = -1;
	if(flags & Ocreat){
		d = dirstat(path);
		if(d != nil){
			free(d);
			if(flags & Oexcl){
				seterr(Eexist);
				return -1;
			}
			fd = open(path, mode);
		}else
			fd = create(path, mode, perm & 0777);
	}else
		fd = open(path, mode);
	if(fd < 0){
		c_seterrno();
		return -1;
	}
	if(flags & Oappend)
		seek(fd, 0, 2);
	return fd;
}

vlong
c_read(int fd, void *buf, uvlong n)
{
	long r;

	r = read(fd, buf, n);
	if(r < 0)
		c_seterrno();
	return r;
}

vlong
c_write(int fd, void *buf, uvlong n)
{
	long r;

	r = write(fd, buf, n);
	if(r < 0)
		c_seterrno();
	return r;
}

vlong
c_lseek(int fd, vlong off, int whence)
{
	vlong r;

	r = seek(fd, off, whence);	/* SEEK_SET, CUR, END are 0, 1, 2 too */
	if(r < 0)
		c_seterrno();
	return r;
}

/* POSIX dup(fd): the lowest free descriptor */
int
c_dup(int fd)
{
	return dup(fd, -1);
}

int
dup2(int old, int new)
{
	return dup(old, new);
}

/*
 * File calls std::filesystem links but OpenTTD does not make: sizes can
 * be set (a Plan 9 wstat), the rest has no Plan 9 meaning or is not
 * needed (permissions, links, times, the *at forms) and fails.
 */

static void
setlength(Dir *d, vlong len)
{
	nulldir(d);
	d->length = len;
}

int
ftruncate(int fd, vlong len)
{
	Dir d;

	setlength(&d, len);
	if(dirfwstat(fd, &d) < 0){
		c_seterrno();
		return -1;
	}
	return 0;
}

int
truncate(char *path, vlong len)
{
	Dir d;

	setlength(&d, len);
	if(dirwstat(path, &d) < 0){
		c_seterrno();
		return -1;
	}
	return 0;
}

static int
nosys(void)
{
	seterr(Enosys);
	return -1;
}

int
fchmod(int, uint)
{
	return nosys();
}

int
fchmodat(int, char*, uint, int)
{
	return nosys();
}

int
link(char*, char*)
{
	return nosys();
}

int
symlink(char*, char*)
{
	return nosys();
}

/* no symbolic links: nothing is one */
vlong
readlink(char*, char*, uvlong)
{
	seterr(Einval);
	return -1;
}

vlong
sendfile(int, int, vlong*, uvlong)
{
	return nosys();
}

int
utimensat(int, char*, void*, int)
{
	return nosys();
}

/* AT_FDCWD only */
int
unlinkat(int dirfd, char *path, int)
{
	if(dirfd != Atfdcwd)
		return nosys();
	if(remove(path) < 0){
		c_seterrno();
		return -1;
	}
	return 0;
}

void*
fdopen(int, char*)
{
	seterr(Enosys);
	return nil;
}

void*
fdopendir(int)
{
	seterr(Enosys);
	return nil;
}

int
fdatasync(int)
{
	return 0;
}

/*
 * glibc's x86-64 struct statvfs.  9P has no call for a file server's
 * free space (fossil, cwfs, hjfs and gefs tell it only on their own
 * consoles), so statvfs answers with fixed sane values, as
 * Emscripten's does (OpenTTD's web build): 4 KB blocks, 2 GB free of
 * 4 GB.  OpenTTD's load/save dialog shows the free space under the
 * path, and "Unable to read drive" when statvfs fails (issue #38).
 */
typedef struct Statvfs Statvfs;
struct Statvfs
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

enum
{
	Vfsbsize	= 4096,
	Vfsblocks	= 1024*1024,	/* 4 GB */
	Vfsfree		= 512*1024,	/* 2 GB */
	Vfsfiles	= 1000000,
	Vfsnamemax	= 255,
};

int
statvfs(char *path, void *v)
{
	Statvfs *s;
	Dir *d;

	d = dirstat(path);
	if(d == nil){
		c_seterrno();
		return -1;
	}
	free(d);
	s = v;
	memset(s, 0, sizeof *s);
	s->bsize = Vfsbsize;
	s->frsize = Vfsbsize;
	s->blocks = Vfsblocks;
	s->bfree = Vfsfree;
	s->bavail = Vfsfree;
	s->files = Vfsfiles;
	s->ffree = Vfsfiles/2;
	s->favail = Vfsfiles/2;
	s->namemax = Vfsnamemax;
	return 0;
}

/* a terminal is the console */
int
c_isatty(int fd)
{
	Dir *d;
	int r;

	d = dirfstat(fd);
	if(d == nil)
		return 0;
	r = strcmp(d->name, "cons") == 0;
	free(d);
	return r;
}

char*
c_strerror(int e)
{
	static char buf[64];

	return strerror_r(e, buf, sizeof buf);
}

/*
 * Process.
 */

void	p9killkin(void);	/* thread9f.c; thread_none.c */

void
_exit(int status)
{
	char buf[16];

	p9killkin();
	if(status == 0)
		_exits(nil);
	snprint(buf, sizeof buf, "%d", status);
	_exits(buf);
}

int
execvp(char *file, char **argv)
{
	char buf[256];

	if(strchr(file, '/') == nil){
		snprint(buf, sizeof buf, "/bin/%s", file);
		file = buf;
	}
	exec(file, argv);
	c_seterrno();
	return -1;
}

/* Plan 9 has no numeric user ids */
uint
getuid(void)
{
	return 0;
}

/* glibc struct passwd */
typedef struct Cpasswd Cpasswd;
struct Cpasswd
{
	char	*name;
	char	*passwd;
	uint	uid;
	uint	gid;
	char	*gecos;
	char	*dir;
	char	*shell;
};

Cpasswd*
getpwuid(uint)
{
	static Cpasswd pw;
	static char home[256];
	char *h;

	h = getenv("home");
	strecpy(home, home + sizeof home, h != nil ? h : "/");
	free(h);
	pw.name = user();
	pw.passwd = "";
	pw.gecos = pw.name;
	pw.dir = home;
	pw.shell = "/bin/rc";
	return &pw;
}

/* glibc struct utsname: six 65-byte strings */
int
uname(char *u)
{
	char *s;

	memset(u, 0, 6*65);
	strecpy(u, u + 65, "Plan 9");
	s = sysnam();
	strecpy(u + 65, u + 2*65, s);
	strecpy(u + 2*65, u + 3*65, "9front");
	strecpy(u + 4*65, u + 5*65, "amd64");
	return 0;
}

/*
 * The machine's memory in pages (avail: the pages free for programs),
 * from 9front's /dev/swap: "bytes memory", and "used/total user" in
 * its pages; -1 where there is none (goken).
 */
static vlong
mempages(int avail)
{
	char buf[512], *ln[16], *f[2], *p;
	uvlong mem, psz, used, tot;
	int fd, n, i;

	fd = open("/dev/swap", OREAD);
	if(fd < 0)
		return -1;
	n = read(fd, buf, sizeof buf - 1);
	close(fd);
	if(n <= 0)
		return -1;
	buf[n] = 0;
	mem = psz = used = tot = 0;
	n = getfields(buf, ln, nelem(ln), 1, "\n");
	for(i = 0; i < n; i++){
		if(tokenize(ln[i], f, nelem(f)) != 2)
			continue;
		if(strcmp(f[1], "memory") == 0)
			mem = strtoull(f[0], nil, 10);
		else if(strcmp(f[1], "pagesize") == 0)
			psz = strtoull(f[0], nil, 10);
		else if(strcmp(f[1], "user") == 0){
			used = strtoull(f[0], &p, 10);
			if(*p == '/')
				tot = strtoull(p + 1, nil, 10);
		}
	}
	if(mem == 0)
		return -1;
	if(avail)
		return psz != 0 && tot >= used ? (tot - used) * psz / Pagesize : -1;
	return mem / Pagesize;
}

vlong
sysconf(int name)
{
	vlong n;

	switch(name){
	case Scnprocconf:
	case Scnproconln:
		return 1;
	case Scpagesize:
		return Pagesize;
	case Scphyspages:
	case Scavphyspages:
		if((n = mempages(name == Scavphyspages)) >= 0)
			return n;
		break;
	case Scclktck:
		return 100;
	}
	seterr(Einval);
	return -1;
}

vlong
getrandom(void *buf, uvlong n, uint)
{
	uchar *p;
	ulong r;
	uvlong i;

	p = buf;
	for(i = 0; i < n; i++){
		if(i % 4 == 0)
			r = random32();
		p[i] = r;
		r >>= 8;
	}
	return n;
}

/*
 * Time.  Plan 9's time() returns a 32-bit long: this one is the LP64
 * time_t.
 */

typedef struct Ctimespec Ctimespec;
struct Ctimespec
{
	vlong	sec;
	vlong	nsec;
};

vlong
c_time(vlong *t)
{
	vlong now;

	now = nsec() / 1000000000LL;
	if(t != nil)
		*t = now;
	return now;
}

/* sending a batch of packets ends here, if not at a select: write them (net_p9.c) */
int
nanosleep(Ctimespec *req, Ctimespec *rem)
{
	netflush();
	sleep(req->sec*1000 + req->nsec/1000000);
	if(rem != nil){
		rem->sec = 0;
		rem->nsec = 0;
	}
	return 0;
}

/* glibc struct tm (libc_p9.c has the same) */
typedef struct Ctm Ctm;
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

static Ctm*
fromtm(Tm *t, Ctm *c)
{
	static char zone[16];

	c->sec = t->sec;
	c->min = t->min;
	c->hour = t->hour;
	c->mday = t->mday;
	c->mon = t->mon;
	c->year = t->year;
	c->wday = t->wday;
	c->yday = t->yday;
	c->isdst = 0;
	c->gmtoff = t->tzoff;
	strecpy(zone, zone + sizeof zone, t->zone);
	c->zone = zone;
	return c;
}

Ctm*
gmtime_r(vlong *t, Ctm *c)
{
	return fromtm(gmtime(*t), c);
}

Ctm*
localtime_r(vlong *t, Ctm *c)
{
	return fromtm(localtime(*t), c);
}

/*
 * Signals: signal() is sig9f.c's on 9front (notes), sig_none.c's on
 * goken; the rest are accepted and do nothing.
 */

/* the external MIDI player's: no process is ever started (execvp fails) */
int
kill(int, int)
{
	seterr(Enosys);
	return -1;
}

int
sigaction(int, void*, void *old)
{
	if(old != nil)
		memset(old, 0, 152);	/* glibc struct sigaction */
	return 0;
}

int
sigprocmask(int, void*, void *old)
{
	if(old != nil)
		memset(old, 0, 128);	/* sigset_t */
	return 0;
}

int
sigemptyset(void *set)
{
	memset(set, 0, 128);
	return 0;
}

int
sigaddset(void*, int)
{
	return 0;
}

char*
strsignal(int sig)
{
	static char buf[32];

	snprint(buf, sizeof buf, "Signal %d", sig);
	return buf;
}

/*
 * No backtraces, no dynamic loading.
 */

int
backtrace(void**, int)
{
	return 0;
}

char**
backtrace_symbols(void**, int)
{
	return nil;
}

void*
dlopen(char*, int)
{
	return nil;
}

char*
dlerror(void)
{
	return "dynamic loading is not supported";
}

void*
dlsym(void*, char*)
{
	return nil;
}

int
dlclose(void*)
{
	return 0;
}
