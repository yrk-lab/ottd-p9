/*
 * The game's console.
 *
 * The dedicated server's, on standard input (#22): OpenTTD polls it
 * with select and then reads a line through std::cin.  A read of
 * fd 0 would block the game, and Plan 9 cannot ask whether one
 * would: as for the sockets, a helper process (thread9f.c's p9proc,
 * [cons], ended with the program) reads it into a ring in shared
 * memory, from the first time select is asked about it on.  Then
 * select's answer is the ring's (stdinready, net_p9.c), and stdin's
 * buffer is filled from the ring (c_stdinread, libc_p9.c's cgetc), a
 * line at a time, so that what select says stays true.
 *
 * The console in /srv (#26), as hjfs and gefs post their command
 * files: `echo save x >>/srv/ottd.cmd`, or `con -C /srv/ottd.cmd`.
 * One end of a pipe is posted (ORCLOSE, its descriptor kept: the
 * kernel removes the file however the program ends), as
 * /srv/ottd.cmd, or /srv/ottd.$user.$pid.cmd when that is taken.
 * [cmd] reads the other end a line at a time and hands each line to
 * the game, which runs it in its own thread (OpenTTD's console is not
 * thread-safe): p9cmdtake, then p9cmddone.  What the console prints
 * in between (p9cmdout) is the answer, which [cmd] writes back.
 * While a line is with the game [cmd] reads no further: the pipe
 * holds the rest, and the game never waits for a client.  The GUI
 * game posts it and runs the lines from the Plan 9 video driver; the
 * dedicated server posts it with the first select on standard input,
 * takes its line as cin's next, and its standard output (where it
 * prints its console) is the answer (c_stdoutcopy, libc_p9.c's
 * cflush); the line has run when the loop asks again.  With the
 * console posted, the end of standard input is not the end (a
 * background server's </dev/null).
 */
#include <u.h>
#include <libc.h>
#include <bio.h>

enum
{
	Nring	= 8192,
};

int	p9proc(void (*)(void*), void*);	/* thread9f.c */
void	tsetname(char*);
extern long	(*c_stdinread)(void*, long);	/* libc_p9.c */
extern void	(*c_stdoutcopy)(char*, long);

/* the console in /srv */

static int	cmdfd = -1;	/* the game's end */
static Biobuf	bin;
static char	cmdname[64];

static Lock	cmdlk;
static char	*line;		/* read, not yet taken by the game */
static int	taken;		/* the game is running it */
static long	ran;		/* semaphore: it has run */
static char	*out;		/* its answer */
static long	nout;

static void
cmdproc(void*)
{
	char *s;

	tsetname("cmd");
	while((s = Brdstr(&bin, '\n', 1)) != nil){
		lock(&cmdlk);
		line = s;
		unlock(&cmdlk);
		semacquire(&ran, 1);
		free(s);
		if(nout > 0)
			write(cmdfd, out, nout);
		free(out);
		out = nil;
		nout = 0;
	}
}

static int
post(char *srv, int end)
{
	int f;

	f = create(srv, OWRITE|OEXCL|ORCLOSE|OCEXEC, 0600);
	if(f < 0)
		return -1;
	if(fprint(f, "%d", end) < 0){
		close(f);
		return -1;
	}
	return f;	/* kept open: the file goes with the program */
}

/* post the console in /srv; its name, or nil */
char*
p9cmdpost(void)
{
	int p[2];

	if(pipe(p) < 0)
		return nil;
	strcpy(cmdname, "/srv/ottd.cmd");
	if(post(cmdname, p[1]) < 0){
		snprint(cmdname, sizeof cmdname, "/srv/ottd.%s.%d.cmd", getuser(), getpid());
		if(post(cmdname, p[1]) < 0){
			close(p[0]);
			close(p[1]);
			return nil;
		}
	}
	close(p[1]);
	cmdfd = p[0];
	Binit(&bin, cmdfd, OREAD);
	if(p9proc(cmdproc, nil) < 0)
		return nil;
	return cmdname;
}

/* the line a client wrote, for the game to run; nil if none waits */
char*
p9cmdtake(void)
{
	char *s;

	lock(&cmdlk);
	s = nil;
	if(line != nil && !taken){
		s = line;
		taken = 1;
	}
	unlock(&cmdlk);
	return s;
}

/* the game has run the line it took; what it printed goes back */
void
p9cmddone(void)
{
	lock(&cmdlk);
	if(!taken){
		unlock(&cmdlk);
		return;
	}
	taken = 0;
	line = nil;
	unlock(&cmdlk);
	semrelease(&ran, 1);
}

/* the console's output: while a line runs, part of its answer */
void
p9cmdout(char *s, long n)
{
	char *p;

	lock(&cmdlk);
	if(taken && (p = realloc(out, nout+n)) != nil){
		memmove(p+nout, s, n);
		out = p;
		nout += n;
	}
	unlock(&cmdlk);
}

/* standard input */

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
