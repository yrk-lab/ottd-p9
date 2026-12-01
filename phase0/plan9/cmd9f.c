/*
 * The game's console in /srv, as hjfs and gefs post their command
 * files: `echo save x >>/srv/ottd.cmd`, or `con -C /srv/ottd.cmd`.
 *
 * One end of a pipe is posted (ORCLOSE, its descriptor kept: the
 * kernel removes the file however the program ends).  A process
 * ([cmd]) reads the other end a line at a time and hands each line to
 * the game, which runs it in its own thread (OpenTTD's console is not
 * thread-safe): p9cmdtake, then p9cmddone.  What the console prints
 * in between is the answer, which [cmd] writes back down the pipe.
 * While a line is with the game [cmd] reads no further: the pipe
 * holds the rest, and the game never waits for a client.
 *
 * The name is /srv/ottd.cmd, or /srv/ottd.$user.$pid.cmd when that
 * is taken (another game).
 */
#include <u.h>
#include <libc.h>
#include <bio.h>

int	p9proc(void (*)(void*), void*);	/* thread9f.c */
void	tsetname(char*);

static int	fd = -1;	/* the game's end */
static Biobuf	bin;
static char	name[64];

static Lock	lk;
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
		lock(&lk);
		line = s;
		unlock(&lk);
		semacquire(&ran, 1);
		free(s);
		if(nout > 0)
			write(fd, out, nout);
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
	Binit(&bin, fd, OREAD);
	if(p9proc(cmdproc, nil) < 0)
		return nil;
	return name;
}

/* the line a client wrote, for the game to run; nil if none waits */
char*
p9cmdtake(void)
{
	char *s;

	lock(&lk);
	s = nil;
	if(line != nil && !taken){
		s = line;
		taken = 1;
	}
	unlock(&lk);
	return s;
}

/* the game has run the line it took; what it printed goes back */
void
p9cmddone(void)
{
	lock(&lk);
	if(!taken){
		unlock(&lk);
		return;
	}
	taken = 0;
	line = nil;
	unlock(&lk);
	semrelease(&ran, 1);
}

/* the console's output: while a line runs, part of its answer */
void
p9cmdout(char *s, long n)
{
	char *p;

	lock(&lk);
	if(taken && (p = realloc(out, nout+n)) != nil){
		memmove(p+nout, s, n);
		out = p;
		nout += n;
	}
	unlock(&lk);
}
