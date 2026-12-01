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
 * The console posted in /srv (cmd9f.c) is a second source, posted
 * at the same first ask: its line, when one waits, is cin's next, and
 * what the server then prints on standard output (its console) is
 * the answer (c_stdoutcopy, libc_p9.c's cflush); the line has run
 * when the loop asks again.  cin gets a line at a time, so that what
 * select says stays true.  With the console posted, the end of
 * standard input is not the end (a background server's </dev/null).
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
char	*p9cmdtake(void);
void	p9cmddone(void);
void	p9cmdout(char*, long);

static Lock	lk;
static uchar	ring[Nring];
static int	r, cnt;
static int	eof;
static int	started;
static char	*cmd;		/* the console's name in /srv, or nil */
static char	*cmdline;	/* its line, taken for cin */
static int	cmdgiven;	/* in cin: it runs before the next ask */

static void
reader(void*)
{
	uchar buf[512];
	int n, i, room;

	tsetname("cons");
	for(;;){
		n = read(0, buf, sizeof buf);
		if(n <= 0)
			break;
		for(i = 0; i < n; ){
			lock(&lk);
			room = Nring - cnt;
			while(room > 0 && i < n){
				ring[(r + cnt) % Nring] = buf[i++];
				cnt++;
				room--;
			}
			unlock(&lk);
			if(i < n)
				sleep(10);	/* full: the game takes it a line a tick */
		}
	}
	if(cmd != nil)
		return;		/* the console in /srv goes on */
	lock(&lk);
	eof = 1;
	unlock(&lk);
}

/* like read(0, ...), a line at a time: the console's line, else the ring's; 0 at the end */
static long
ringread(void *a, long n)
{
	uchar *p;
	long m;

	p = a;
	if(cmdline != nil){
		m = snprint(a, n, "%s\n", cmdline);
		cmdline = nil;
		cmdgiven = 1;
		return m;
	}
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

/* would a read of standard input not block?  The first call starts the reader */
int
stdinready(void)
{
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
	if(cmdgiven){
		cmdgiven = 0;
		p9cmddone();
	}
	if(cmdline == nil)
		cmdline = p9cmdtake();
	if(cmdline != nil)
		return 1;
	lock(&lk);
	y = cnt > 0 || eof;
	unlock(&lk);
	return y;
}
