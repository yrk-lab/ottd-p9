/*
 * What the Plan 9 glue (draw.c, audio9f.c, cons9f.c...) and OpenTTD ask
 * of the C++ runtime (cxx9) in their own way: helper processes and
 * their names, and what OpenTTD's network code and dedicated server
 * need of sockets and standard input.
 */
#include <u.h>
#include <libc.h>

extern int	__cxx_netproc(void (*)(void*), void*);	/* cxx9's rt/netproc.c */

/*
 * cxx9's hooks (rt/cxx.h, rt/net.c), which have no value there.
 *
 * OpenTTD sends a packet a call: a frame and its sync, sent apart, could
 * arrive apart, and a client that saw one before the other missed every
 * sync and was dropped (issue #7).  So what a tick sends goes in one
 * write, before the program selects, receives or sleeps.  And the
 * dedicated server selects on standard input for its console.
 */
extern void	__cxx_netflush(void);
extern int	stdinready(void);	/* cons9f.c */

int	__cxx_netbatch = 1;
void	(*__cxx_presleep)(void) = __cxx_netflush;
int	(*__cxx_stdinready)(void) = stdinready;

/* a process sharing memory, running fn(arg); it ends with the program */
int
p9proc(void (*fn)(void*), void *arg)
{
	return __cxx_netproc(fn, arg);
}

/* a process's args, as libthread's threadsetname: ps -a shows them */
static void
setname(int pid, char *name)
{
	char buf[32];
	int fd;

	snprint(buf, sizeof buf, "/proc/%d/args", pid);
	if((fd = open(buf, OWRITE|OCEXEC)) < 0)
		return;
	write(fd, name, strlen(name)+1);
	close(fd);
}

void
tsetname(char *name)
{
	setname(getpid(), name);
}

/*
 * draw.c names libdraw's event readers by these, which it makes with
 * rfork and keeps to itself.  p9children lists this process's children
 * (9front's /proc/n/ppid; on 9legacy there is none, and nothing is
 * named); p9namechildren names, in the order they were made, those not
 * in old.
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
		setname(p, name[k++]);
		for(i = 0; i < n; i++)
			if(now[i] == p)
				now[i] = -1;
	}
}
