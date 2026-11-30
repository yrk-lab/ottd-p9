/*
 * The game's console in /srv, as a file server posts its command
 * file (cwfs's /srv/cwfs.cmd): `echo save x >>/srv/ottd.cmd`, or
 * `con -C /srv/ottd.cmd` for a session, from any window or machine
 * that sees the game's /srv.
 *
 * One end of a pipe is posted; the other is the game's.  A helper
 * process (thread9f.c's p9proc, [cmd], ended with the program) reads
 * what the clients write into a ring of whole lines, which the game's
 * loop takes as console commands in its own thread (p9cmdline): the
 * dedicated server beside standard input (cons9f.c), the GUI game
 * from the Plan 9 video driver's loop.  The console's output comes
 * back (p9cmdout) through a second helper ([cmdout]), so the game
 * never waits for a client: with nobody reading, the pipe and then
 * the ring fill, and what does not fit is dropped.
 *
 * The name is /srv/ottd.cmd, or /srv/ottd.$user.$pid.cmd when that is
 * taken (another game).  The file is made with ORCLOSE and its
 * descriptor kept: when the program's processes are gone, however
 * they ended, the kernel removes it.
 */
#include <u.h>
#include <libc.h>

enum
{
	Nline	= 1024,		/* a console line, as OpenTTD's (ICON_CMDLN_SIZE) */
	Nin	= 8192,
	Nout	= 64*1024,
};

int	p9proc(void (*)(void*), void*);	/* thread9f.c */
void	tsetname(char*);

static Lock	lk;
static int	posted;		/* 1 posted, -1 could not */
static int	fd = -1;	/* the game's end */
static char	name[64];

static char	in[Nin];	/* whole lines, each with its newline */
static int	inr, incnt;

static char	out[Nout];
static int	outr, outcnt;
static long	outsem;		/* bytes waiting, for the writer */

static void
reader(void*)
{
	char buf[512], line[Nline];
	int n, i, j, len, put;

	tsetname("cmd");
	len = 0;
	for(;;){
		n = read(fd, buf, sizeof buf);
		if(n <= 0)
			break;
		for(i = 0; i < n; i++){
			if(buf[i] != '\n'){
				if(len < Nline-1)
					line[len++] = buf[i];
				continue;
			}
			line[len++] = '\n';
			for(;;){
				lock(&lk);
				put = Nin - incnt >= len;
				if(put){
					for(j = 0; j < len; j++)
						in[(inr + incnt + j) % Nin] = line[j];
					incnt += len;
				}
				unlock(&lk);
				if(put)
					break;
				sleep(10);	/* full: the game takes a line a tick */
			}
			len = 0;
		}
	}
}

static void
writer(void*)
{
	char buf[1024];
	int n;

	tsetname("cmdout");
	for(;;){
		semacquire(&outsem, 1);
		for(;;){
			lock(&lk);
			for(n = 0; n < sizeof buf && outcnt > 0; n++){
				buf[n] = out[outr];
				outr = (outr + 1) % Nout;
				outcnt--;
			}
			unlock(&lk);
			if(n == 0)
				break;
			if(write(fd, buf, n) != n)
				return;
		}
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

/* post the console in /srv, once; its name, or nil */
char*
p9cmdpost(void)
{
	int p[2];

	if(posted)
		return posted > 0 ? name : nil;
	posted = -1;
	if(pipe(p) < 0)
		return nil;
	strcpy(name, "/srv/ottd.cmd");
	if(post(name, p[1]) < 0){
		snprint(name, sizeof name, "/srv/ottd.%s.%d.cmd", getuser(), getpid());
		if(post(name, p[1]) < 0){
			close(p[0]);
			close(p[1]);
			return nil;
		}
	}
	close(p[1]);
	fd = p[0];
	if(p9proc(reader, nil) < 0 || p9proc(writer, nil) < 0)
		return nil;	/* the file stays, and is removed at exit */
	posted = 1;
	return name;
}

/* a line written to the console, with no newline: its length, or -1 if none waits */
int
p9cmdline(char *buf, int n)
{
	int m;
	char c;

	if(posted <= 0)
		return -1;
	lock(&lk);
	if(incnt == 0){
		unlock(&lk);
		return -1;
	}
	m = 0;
	for(;;){
		c = in[inr];
		inr = (inr + 1) % Nin;
		incnt--;
		if(c == '\n')
			break;
		if(m < n-1)
			buf[m++] = c;
	}
	unlock(&lk);
	buf[m] = 0;
	return m;
}

/* the console's output, back to the clients; what does not fit is dropped */
void
p9cmdout(char *s, long n)
{
	long i;

	if(posted <= 0 || n <= 0)
		return;
	lock(&lk);
	for(i = 0; i < n && outcnt < Nout; i++){
		out[(outr + outcnt) % Nout] = s[i];
		outcnt++;
	}
	unlock(&lk);
	if(i > 0)
		semrelease(&outsem, 1);
}
