/*
 * What OpenTTD and ottd-p9's Plan 9 glue (net_p9.c, cons9f.c, ...)
 * call beyond edg9's runtime: POSIX calls over Plan 9's, failing
 * where Plan 9 has nothing (dlopen), and the glue's hooks.
 */
#include <u.h>
#include <libc.h>

extern int *__errno(void);
typedef void (*Sigfn)(int);
extern Sigfn signal(int, Sigfn);	/* edg9's rt/misc.c */
extern void __edg9_killkin(void);	/* edg9's rt/proc.c */

enum
{
	Einval = 22,
	Enosys = 38,
};

/* net_p9.c sets errno through glibc's name */
int*
__errno_location(void)
{
	return __errno();
}

/* the glue names its helper processes; nothing to do here */
void
tsetname(char *name)
{
	USED(name);
}

extern int	__edg9_procstart(void*, void (*)(void*), void*);

/* net9f.c: a helper process sharing memory, running fn(arg) on a stack
   in it (rt/proc.c); its thread state is zeroed, as it runs only C */
int
p9proc(void (*fn)(void*), void *arg)
{
	void *self;
	int pid;

	self = mallocz(4096, 1);
	if(self == nil)
		return -1;
	pid = __edg9_procstart(self, fn, arg);
	if(pid < 0)
		free(self);
	return pid;
}

/*
 * draw.c names libdraw's event readers by these, which it makes with
 * rfork and keeps to itself: as ../../rt/thread9f.c.  p9children lists
 * this process's children (9front's /proc/n/ppid); p9namechildren
 * names, in the order they were made, those not in old.
 */
int
p9children(int *pid, int max)
{
	Dir *d;
	char buf[32];
	int fd, n, i, k, me, p;

	me = getpid();
	fd = open("/proc", OREAD);
	if(fd < 0)
		return 0;
	n = dirreadall(fd, &d);
	close(fd);
	k = 0;
	for(i = 0; i < n && k < max; i++){
		p = atoi(d[i].name);
		if(p <= 0)
			continue;
		snprint(buf, sizeof buf, "/proc/%d/ppid", p);
		fd = open(buf, OREAD);
		if(fd < 0)
			continue;
		memset(buf, 0, sizeof buf);
		read(fd, buf, sizeof buf - 1);
		close(fd);
		if(atoi(buf) == me)
			pid[k++] = p;
	}
	free(d);
	return k;
}

void
p9namechildren(int *old, int nold, char **name, int nname)
{
	int now[64], n, i, j, k, p;
	char buf[32];

	n = p9children(now, nelem(now));
	k = 0;
	for(;;){
		/* the oldest child not named yet */
		p = 0;
		for(i = 0; i < n; i++){
			for(j = 0; j < nold; j++)
				if(old[j] == now[i])
					break;
			if(j == nold && now[i] > 0 && (p == 0 || now[i] < p))
				p = now[i];
		}
		if(p == 0 || k == nname)
			break;
		snprint(buf, sizeof buf, "/proc/%d/args", p);
		if((i = open(buf, OWRITE|OCEXEC)) >= 0){
			write(i, name[k], strlen(name[k])+1);
			close(i);
		}
		k++;
		for(i = 0; i < n; i++)
			if(now[i] == p)
				now[i] = -1;
	}
}

/* net9f.c: end a helper process */
void
p9stopproc(int pid)
{
	postnote(PNPROC, pid, "kill");
}

/* cons9f.c's hooks into ottd-p9's stdio: unused by edg9's stdio */
long	(*c_stdinread)(void*, long);
void	(*c_stdoutcopy)(char*, long);

/* no shared libraries */
void*
dlopen(char *name, int mode)
{
	USED(name, mode);
	return nil;
}

void*
dlsym(void *h, char *name)
{
	USED(h, name);
	return nil;
}

int
dlclose(void *h)
{
	USED(h);
	return 0;
}

char*
dlerror(void)
{
	return "no shared libraries on Plan 9";
}

/* struct passwd, as ottd/include/pwd.h */
typedef struct Passwd Passwd;
struct Passwd
{
	char	*name;
	char	*passwd;
	uint	uid;
	uint	gid;
	char	*gecos;
	char	*dir;
	char	*shell;
};

uint
getuid(void)
{
	return 0;
}

/* the user, with $home as the home directory */
Passwd*
getpwuid(uint uid)
{
	static Passwd pw;
	static char home[256];
	char *h;

	USED(uid);
	h = getenv("home");
	if(h == nil)
		return nil;
	strecpy(home, home+sizeof home, h);
	free(h);
	pw.name = getuser();
	pw.passwd = "";
	pw.dir = home;
	pw.shell = "/bin/rc";
	pw.gecos = "";
	return &pw;
}

/* struct utsname, as ottd/include/sys/utsname.h */
typedef struct Uts Uts;
struct Uts
{
	char	sysname[65];
	char	nodename[65];
	char	release[65];
	char	version[65];
	char	machine[65];
	char	domainname[65];
};

int
uname(Uts *u)
{
	char *s;

	memset(u, 0, sizeof *u);
	strecpy(u->sysname, u->sysname+65, "Plan 9");
	strecpy(u->nodename, u->nodename+65, sysname());
	strecpy(u->release, u->release+65, "4");
	strecpy(u->version, u->version+65, "4");
	s = getenv("cputype");
	strecpy(u->machine, u->machine+65, s != nil ? s : "amd64");
	free(s);
	return 0;
}

/* POSIX dup and dup2 over Plan 9's dup(old, new); C++ calls dup(fd)
   by this name (ottd/include/ottd9.h) */
int
__ottd_dup(int fd)
{
	return dup(fd, -1);
}

int
dup2(int fd, int nfd)
{
	return dup(fd, nfd);
}

void
_exit(int status)
{
	_exits(status ? "error" : nil);
}

/* infinity and NaN for cpfe's generated code, which declares them
   double (zz-ottd-inf.diff): Plan 9's compilers make neither as constants.
   DUPOK: both edg9's runtime and a program's may define them */
#pragma dupok __edg9_inf
#pragma dupok __edg9_nan
uvlong	__edg9_inf = 0x7ff0000000000000ULL;
uvlong	__edg9_nan = 0x7ff8000000000000ULL;

/* __builtin_addcll: x+y+carry, the carry out in *out */
uvlong
__ottd_addcll(uvlong x, uvlong y, uvlong c, uvlong *out)
{
	uvlong s, t;

	s = x + y;
	t = s + c;
	*out = (s < x) | (t < s);
	return t;
}

/* the sign bit, as __builtin_signbit (ottd/include/ottd9.h) */
int
__ottd_signbit(double d)
{
	union { double d; uvlong u; } x;

	x.d = d;
	return (x.u >> 63) != 0;
}

int
setsid(void)
{
	return getpid();
}

/* signals: a mask blocks nothing; sigaction sets the handler as
   signal does (rt/misc.c) */
typedef struct Sigset Sigset;
struct Sigset
{
	uvlong	val[16];
};
typedef struct Sigaction Sigaction;
#pragma pack on
struct Sigaction
{
	void	(*handler)(int);	/* 0 */
	Sigset	mask;			/* 8 */
	int	flags;			/* 136 */
	int	pad;
	void	(*restorer)(void);	/* 144 */
};
#pragma pack off

int
sigemptyset(Sigset *s)
{
	memset(s, 0, sizeof *s);
	return 0;
}

int
sigfillset(Sigset *s)
{
	memset(s, 0xff, sizeof *s);
	return 0;
}

int
sigaddset(Sigset *s, int n)
{
	if(n <= 0 || n >= 1024){
		*__errno() = Einval;
		return -1;
	}
	s->val[(n-1)/64] |= 1ULL << ((n-1)%64);
	return 0;
}

int
sigdelset(Sigset *s, int n)
{
	if(n <= 0 || n >= 1024){
		*__errno() = Einval;
		return -1;
	}
	s->val[(n-1)/64] &= ~(1ULL << ((n-1)%64));
	return 0;
}

int
sigprocmask(int how, Sigset *s, Sigset *old)
{
	USED(how, s);
	if(old != nil)
		memset(old, 0, sizeof *old);
	return 0;
}

int
sigaction(int sig, Sigaction *sa, Sigaction *old)
{
	Sigfn prev;

	if(old != nil)
		memset(old, 0, sizeof *old);
	if(sa == nil)
		return 0;
	prev = signal(sig, sa->handler);
	if(old != nil)
		old->handler = prev;
	return 0;
}

char*
strsignal(int sig)
{
	static char buf[32];

	switch(sig){
	case 2:	return "Interrupt";
	case 4:	return "Illegal instruction";
	case 6:	return "Aborted";
	case 7:	return "Bus error";
	case 8:	return "Floating point exception";
	case 11:	return "Segmentation fault";
	case 13:	return "Broken pipe";
	case 15:	return "Terminated";
	}
	snprint(buf, sizeof buf, "Signal %d", sig);
	return buf;
}

/* IPv4 text: dotted quads only */
uint
inet_addr(char *s)
{
	uchar a[4];
	int i;
	long v;
	char *e;

	for(i = 0; i < 4; i++){
		v = strtol(s, &e, 10);
		if(e == s || v < 0 || v > 255)
			return ~0;
		a[i] = v;
		s = e;
		if(i < 3){
			if(*s != '.')
				return ~0;
			s++;
		}
	}
	if(*s != 0)
		return ~0;
	return a[0] | a[1]<<8 | a[2]<<16 | (uint)a[3]<<24;	/* network order in memory */
}

int
inet_pton(int af, char *s, void *dst)
{
	uint a;

	if(af != 2)
		return -1;
	if(strcmp(s, "255.255.255.255") == 0)
		a = ~0;
	else if((a = inet_addr(s)) == ~0)
		return 0;
	memmove(dst, &a, 4);
	return 1;
}

char*
inet_ntop(int af, void *src, char *dst, uint n)
{
	uchar *a;

	if(af != 2){
		*__errno() = Enosys;
		return nil;
	}
	a = src;
	snprint(dst, n, "%d.%d.%d.%d", a[0], a[1], a[2], a[3]);
	return dst;
}

uchar	in6addr_any[16];

/*
 * Notes as signals, as ../../rt/sig9f.c has them for the cbe runtime:
 * an interrupt note (or with a newline) is SIGINT, a hangup SIGHUP, a
 * write on a closed pipe SIGPIPE, and the handler OpenTTD set runs
 * from the note handler (the dedicated server quits, the video driver
 * asks to quit); SIG_IGN ignores the note.  With neither, or for any
 * other note, the note does what it always does, and the program's
 * other processes are killed first (edg9's __edg9_killkin), but not
 * for kill, the note killkin sends them.  Set before main by munch's
 * table (plan9/mkfile: ctors), so every process forked has it.
 */
enum
{
	Sighup	= 1,
	Sigint	= 2,
	Sigpipe	= 13,
};

#define	SIGDFL	((Sigfn)0)
#define	SIGIGN	((Sigfn)1)

/* note is name, or name and a newline */
static int
noteis(char *note, char *name)
{
	int n;

	n = strlen(name);
	return strncmp(note, name, n) == 0 && (note[n] == 0 || strcmp(note+n, "\n") == 0);
}

static int
notesig(void*, char *note)
{
	int sig;
	Sigfn f;

	if(noteis(note, "kill"))
		return 0;
	if(noteis(note, "interrupt"))
		sig = Sigint;
	else if(strncmp(note, "hangup", 6) == 0)
		sig = Sighup;
	else if(strncmp(note, "sys: write on closed pipe", 25) == 0)
		sig = Sigpipe;
	else{
		__edg9_killkin();
		return 0;
	}
	f = signal(sig, SIGDFL);	/* edg9's table, read back */
	signal(sig, f);
	if(f == SIGDFL){
		__edg9_killkin();
		return 0;
	}
	if(f != SIGIGN)
		f(sig);
	return 1;
}

void
__sti__ottd9notes(void)
{
	atnotify(notesig, 1);
}
