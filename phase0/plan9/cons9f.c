/*
 * The dedicated server's console on 9front: OpenTTD polls standard
 * input with select and then reads a line through std::cin.  A read
 * of fd 0 would block the game, and Plan 9 cannot ask whether one
 * would: as for the sockets, a helper process (thread9f.c's p9proc,
 * ended with the program) reads it into a ring in shared memory, from
 * the first time select is asked about it on.  Then select's answer
 * is the ring's (stdinready, net_p9.c), and stdin's buffer is filled
 * from the ring (c_stdinread, libc_p9.c's cgetc), not from fd 0.
 *
 * The console posted in /srv (cmd9f.c) is a second source, from the
 * same first ask on: its lines join the ring, and standard output
 * (where the dedicated server prints its console) goes back to its
 * clients too (c_stdoutcopy, libc_p9.c's cflush).  The ring takes
 * whole lines only, from either, so the two never mix within a line.
 * With the console posted, the end of standard input is not the
 * end: a server started with no input (rc's </dev/null for a
 * background job) still takes the posted console's commands.
 */
#include <u.h>
#include <libc.h>

enum
{
	Nring	= 8192,
};

int	p9proc(void (*)(void*), void*);	/* thread9f.c */
void	tsetname(char*);
extern long	(*c_stdinread)(void*, long);	/* libc_p9.c */
extern void	(*c_stdoutcopy)(char*, long);
char	*p9cmdpost(void);			/* cmd9f.c, cmd_none.c */
int	p9cmdline(char*, int);
void	p9cmdout(char*, long);

enum
{
	Nline	= 1024,		/* a console line, as OpenTTD's (ICON_CMDLN_SIZE) */
};

static Lock	lk;
static uchar	ring[Nring];
static int	r, cnt;
static int	eof;
static int	started;
static char	*cmd;		/* the console's name in /srv, or nil */

/* add a line to the ring, whole; 0 if it does not fit now */
static int
putline(char *s, int n)
{
	int i;

	lock(&lk);
	if(Nring - cnt < n){
		unlock(&lk);
		return 0;
	}
	for(i = 0; i < n; i++)
		ring[(r + cnt + i) % Nring] = s[i];
	cnt += n;
	unlock(&lk);
	return 1;
}

static void
reader(void*)
{
	char buf[512], line[Nline];
	int n, i, len;

	tsetname("cons");
	len = 0;
	for(;;){
		n = read(0, buf, sizeof buf);
		if(n <= 0)
			break;
		for(i = 0; i < n; i++){
			if(buf[i] != '\n'){
				if(len < Nline-1)
					line[len++] = buf[i];
				continue;
			}
			line[len++] = '\n';
			while(!putline(line, len))
				sleep(10);	/* full: the game takes a line a tick */
			len = 0;
		}
	}
	if(len > 0){		/* a last line with no newline */
		line[len++] = '\n';
		while(!putline(line, len))
			sleep(10);
	}
	if(cmd != nil)
		return;		/* the posted console goes on */
	lock(&lk);
	eof = 1;
	unlock(&lk);
}

/*
 * like read(0, ...), a line at a time: the ring's next line, waiting
 * for one; 0 at the end.  One line, so that what select says stays
 * true: cin's buffer never holds a line the ring no longer counts
 * (two lines written at once would leave the second there unseen)
 */
static long
ringread(void *a, long n)
{
	uchar *p;
	long m;

	p = a;
	for(;;){
		lock(&lk);
		if(cnt > 0 || eof)
			break;
		unlock(&lk);
		sleep(10);
	}
	for(m = 0; m < n && cnt > 0; ){
		p[m] = ring[r];
		r = (r + 1) % Nring;
		cnt--;
		if(p[m++] == '\n')
			break;
	}
	unlock(&lk);
	return m;
}

/*
 * would a read of standard input not block?  The first call posts the
 * console and starts the reader; each moves the posted console's
 * waiting lines into the ring, as far as they fit
 */
int
stdinready(void)
{
	static char line[Nline+1];
	static int n;		/* a line taken that did not fit yet */
	int y;

	if(!started){
		started = 1;
		cmd = p9cmdpost();
		if(cmd != nil){
			fprint(2, "console in %s\n", cmd);
			c_stdoutcopy = p9cmdout;
		}
		c_stdinread = ringread;
		if(p9proc(reader, nil) < 0){
			c_stdinread = nil;
			return 0;
		}
	}
	for(;;){
		if(n == 0){
			n = p9cmdline(line, Nline);
			if(n < 0){
				n = 0;
				break;
			}
			line[n++] = '\n';
		}
		if(!putline(line, n))
			break;
		n = 0;
	}
	lock(&lk);
	y = cnt > 0 || eof;
	unlock(&lk);
	return y;
}
