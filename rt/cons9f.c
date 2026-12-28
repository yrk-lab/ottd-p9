/*
 * The game's console: standard input (the dedicated server's, read
 * ahead by [cons] so select can answer), and /srv/ottd.cmd, as hjfs
 * posts its own: [cmd] hands the game a line at a time, and [cmdout]
 * writes what the console prints back down the pipe (what does not fit
 * while nobody reads is dropped: the game never waits).
 */
#include <u.h>
#include <libc.h>
#include <bio.h>

enum
{
	Nring	= 8192,
	Nout	= 16*1024,
};

int	p9proc(void (*)(void*), void*);	/* ottd9.c */
void	tsetname(char*);
extern long	(*__cxx_stdinread)(void*, long);	/* cxx9's rt/stdio.c */
extern void	(*__cxx_stdoutcopy)(char*, long);

/* the console in /srv */

static int	cmdfd = -1;	/* the game's end */
static Biobuf	bin;
static char	cmdname[64];

static Lock	cmdlk;
static char	*line;		/* read, not yet taken by the game */
static int	taken;		/* the game is running it */
static long	ran;		/* semaphore: it has run */
static char	out[Nout];	/* the console's output, not yet written */
static int	nout;
static long	outsem;		/* semaphore: output waits */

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
	}
}

static void
outproc(void*)
{
	static char buf[Nout];
	int n;

	tsetname("cmdout");
	for(;;){
		semacquire(&outsem, 1);
		lock(&cmdlk);
		n = nout;
		memmove(buf, out, n);
		nout = 0;
		unlock(&cmdlk);
		if(n > 0 && write(cmdfd, buf, n) != n)
			return;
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
	if(p9proc(cmdproc, nil) < 0 || p9proc(outproc, nil) < 0)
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

/* the game has run the line it took */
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

/* the console's output, back to the clients */
void
p9cmdout(char *s, long n)
{
	lock(&cmdlk);
	if(cmdfd >= 0 && n <= Nout - nout){
		memmove(out+nout, s, n);
		if(nout == 0)
			semrelease(&outsem, 1);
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
static char	*srvline;	/* its line, taken for cin */
static int	srvgiven;	/* in cin: it runs before the next ask */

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
	if(srvline != nil){
		m = snprint(a, n, "%s\n", srvline);
		srvline = nil;
		srvgiven = 1;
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
			__cxx_stdoutcopy = p9cmdout;
		}
		__cxx_stdinread = ringread;
		if(p9proc(reader, nil) < 0){
			__cxx_stdinread = nil;
			return 0;
		}
	}
	if(srvgiven){
		srvgiven = 0;
		p9cmddone();
	}
	if(srvline == nil)
		srvline = p9cmdtake();
	if(srvline != nil)
		return 1;
	lock(&lk);
	y = cnt > 0 || eof;
	unlock(&lk);
	return y;
}
