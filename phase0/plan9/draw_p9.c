/*
 * The draw shim under OpenTTD's Plan 9 video driver: the window,
 * showing the game's 32 bpp screen in it (the rectangles that changed),
 * the mouse, resizes, and
 * the cursor (Plan 9's is hidden: the game draws its own).  The game's
 * pixels are little-endian B G R x words, which is XRGB32.  The
 * keyboard is a system part: kbd9f.c on 9front, kbdp9p.c on
 * plan9port; so is the window's state (win9f.c, winp9p.c): while the
 * window is not current (rio sends it no mouse), Plan 9's cursor is
 * shown over it, and the game is told so that it takes its own away.
 * See p9draw.h.
 *
 * For tests: with $p9drawshot set to a path prefix, the shim writes
 * prefix.ready when the window is up, and the window as shown, read
 * back, as prefix.t.ppm at each t of $p9drawshotat (seconds after
 * that, a list; default 20).  With $p9drawstats set to a file, the
 * shim writes there, each second, what the flushes took: frames,
 * rectangles, kilobytes loaded, and the milliseconds spent loading
 * them (loadimage) and drawing them on the window (draw and
 * flushimage).
 */
#include <u.h>
#include <libc.h>
#include <draw.h>
#include <cursor.h>
#include <event.h>
#include "p9draw.h"

enum
{
	Nshot	= 16,
};

static Image	*img;		/* the game's screen, window-sized, if the window's pixels are not as the game's */
static uchar	*pack;		/* a rectangle's rows, together */
static int	npack;
static int	resized;
static int	gone;
static Cursor	blank;
static char	*shot;		/* $p9drawshot */
static int	shotat[Nshot];	/* $p9drawshotat, ascending */
static int	nshot;
static int	shotnext;
static vlong	t0;		/* when the window was up */
static int	statfd = -1;	/* $p9drawstats */
static vlong	statt0;		/* this second's start */
static vlong	statload;	/* ns in loadimage */
static vlong	statdraw;	/* ns in draw and flushimage */
static vlong	statbytes;
static int	statframes;
static int	statrects;

void
eresized(int new)
{
	if(new && getwindow(display, Refnone) < 0){
		gone = 1;
		return;
	}
	resized = 1;
}

static int
newimage(void)
{
	if(img != nil)
		freeimage(img);
	img = nil;
	/* the game's pixels go straight to the window when they are its own */
	if(screen->chan == XRGB32)
		return 0;
	img = allocimage(display, Rect(0, 0, Dx(screen->r), Dy(screen->r)), XRGB32, 0, DBlack);
	return img != nil ? 0 : -1;
}

static void
shotinit(void)
{
	char *s, *f[Nshot], buf[256];
	int i, fd;

	shot = getenv("p9drawshot");
	if(shot == nil)
		return;
	s = getenv("p9drawshotat");
	nshot = s != nil ? tokenize(s, f, Nshot) : 0;
	for(i = 0; i < nshot; i++)
		shotat[i] = atoi(f[i]);
	free(s);
	if(nshot == 0)
		shotat[nshot++] = 20;
	t0 = nsec();
	snprint(buf, sizeof buf, "%s.ready", shot);
	fd = create(buf, OWRITE, 0644);
	if(fd >= 0)
		close(fd);
}

static void
statsinit(void)
{
	char *s;

	s = getenv("p9drawstats");
	if(s == nil)
		return;
	statfd = create(s, OWRITE, 0644);
	free(s);
	statt0 = nsec();
}

/* a frame was shown: each second, a line */
static void
stats(void)
{
	vlong t;

	statframes++;
	t = nsec();
	if(t - statt0 < 1000000000LL)
		return;
	fprint(statfd, "%lld ms: %d frames, %d rects, %lld KB, load %lld ms, draw %lld ms\n",
		(t - statt0)/1000000, statframes, statrects, statbytes/1024,
		statload/1000000, statdraw/1000000);
	statt0 = t;
	statframes = 0;
	statrects = 0;
	statbytes = 0;
	statload = 0;
	statdraw = 0;
}

int
p9draw_init(char *label, int *w, int *h)
{
	static char *ev[] = {"mouse", "kbd"};
	static char *kb[] = {"kbd"};
	static char *wc[] = {"wctl"};
	int old[64], n;

	if(initdraw(nil, nil, label) < 0)
		return -1;
	/* libdraw's event readers, named in ps -a after what they read */
	n = p9children(old, nelem(old));
	einit(Emouse | kbdevents());
	p9namechildren(old, n, ev, kbdevents() ? 2 : 1);
	n = p9children(old, nelem(old));
	kbdinit();
	p9namechildren(old, n, kb, 1);
	n = p9children(old, nelem(old));
	wininit();
	p9namechildren(old, n, wc, 1);
	esetcursor(&blank);
	if(newimage() < 0)
		return -1;
	shotinit();
	statsinit();
	*w = Dx(screen->r);
	*h = Dy(screen->r);
	return 0;
}

void
p9draw_exit(void)
{
	esetcursor(nil);
	if(img != nil)
		freeimage(img);
	img = nil;
	free(pack);
	pack = nil;
	npack = 0;
}

/* the window as shown, as a PPM */
static void
writeshot(int at)
{
	Rectangle r;
	uchar *b, *p, *q, c;
	int w, h, n, fd, i;
	Image *t;
	char name[256];

	r = screen->r;
	w = Dx(r);
	h = Dy(r);
	t = allocimage(display, Rect(0, 0, w, h), XRGB32, 0, DNofill);
	if(t == nil)
		return;
	draw(t, t->r, screen, nil, r.min);
	n = w * h * 4;
	b = malloc(n);
	if(b == nil || unloadimage(t, t->r, b, n) != n){
		free(b);
		freeimage(t);
		return;
	}
	freeimage(t);
	/* B G R x to R G B */
	for(i = 0, p = b, q = b; i < w*h; i++, p += 4, q += 3){
		c = p[0];
		q[1] = p[1];
		q[0] = p[2];
		q[2] = c;
	}
	/* a write to a file server may be short (u9fs): write it all */
	snprint(name, sizeof name, "%s.%d.ppm", shot, at);
	fd = create(name, OWRITE, 0644);
	if(fd >= 0){
		fprint(fd, "P6\n%d %d\n255\n", w, h);
		for(p = b, n = w*h*3; n > 0; p += i, n -= i)
			if((i = write(fd, p, n)) <= 0)
				break;
		close(fd);
	}
	free(b);
}

/*
 * Show the rectangle x y w h of the game's screen (pitch pixels a
 * row): its pixels only, its rows put together unless they are whole.
 * Into the window if its pixels are the game's, else into img and
 * drawn from there.  Shown at the next p9draw_flush.
 */
void
p9draw_rect(u32int *buf, int pitch, int x, int y, int w, int h)
{
	Rectangle r;
	uchar *p;
	int i, n;
	vlong t;

	if(pitch != Dx(screen->r) || w <= 0 || h <= 0)
		return;
	n = w*h*4;
	p = (uchar*)(buf + y*pitch + x);
	t = nsec();
	if(w != pitch){
		if(n > npack){
			free(pack);
			npack = 0;
			pack = malloc(n);
			if(pack == nil)
				return;
			npack = n;
		}
		for(i = 0; i < h; i++)
			memmove(pack + i*w*4, buf + (y+i)*pitch + x, w*4);
		p = pack;
	}
	r = Rect(x, y, x + w, y + h);
	if(img == nil){
		if(loadimage(screen, rectaddpt(r, screen->r.min), p, n) < 0)
			return;
	}else{
		if(loadimage(img, r, p, n) < 0)
			return;
		draw(screen, rectaddpt(r, screen->r.min), img, nil, r.min);
	}
	statload += nsec() - t;
	statbytes += n;
	statrects++;
}

/* show what was loaded and drawn since the last flush */
void
p9draw_flush(void)
{
	vlong t;

	t = nsec();
	flushimage(display, 1);
	statdraw += nsec() - t;
	if(statfd >= 0)
		stats();
	if(shot != nil && shotnext < nshot && nsec() - t0 >= shotat[shotnext]*1000000000LL)
		writeshot(shotat[shotnext++]);
}

int
p9draw_event(P9Event *e)
{
	Mouse m;

	memset(e, 0, sizeof *e);
	if(gone){
		e->type = P9Eexit;
		return 1;
	}
	if(!resized && ecanmouse()){
		m = emouse();	/* may resize */
		if(!resized){
			e->type = P9Emouse;
			e->x = m.xy.x - screen->r.min.x;
			e->y = m.xy.y - screen->r.min.y;
			e->buttons = m.buttons;
			return 1;
		}
	}
	if(resized){
		resized = 0;
		if(newimage() < 0){
			e->type = P9Eexit;
			return 1;
		}
		e->type = P9Eresize;
		e->x = Dx(screen->r);
		e->y = Dy(screen->r);
		return 1;
	}
	if(winevent(e)){
		esetcursor(e->x ? &blank : nil);
		return 1;
	}
	return kbdevent(e);
}

void
p9draw_warp(int x, int y)
{
	emoveto(addpt(screen->r.min, Pt(x, y)));
}
