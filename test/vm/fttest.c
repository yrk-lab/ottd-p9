/*
 * fttest: load every glyph of the fonts named with FreeType, as the game
 * is linked: over cxx9's stdio.  Before each call the stack is filled
 * with junk, so an argument passed narrower than it is read (fread's
 * counts were, by libstdio's stdio.h) is wrong each time, not now and then.
 */
#include <ft2build.h>
#include FT_FREETYPE_H

static void
junk(void)
{
	volatile uvlong a[4096];
	int i;

	for(i = 0; i < nelem(a); i++)
		a[i] = 0x0000020000000200ULL;
}

void
main(int argc, char **argv)
{
	FT_Library l;
	FT_Face f;
	int i, g, e;

	junk();
	e = FT_Init_FreeType(&l);
	if(e != 0)
		sysfatal("FT_Init_FreeType: error %d", e);
	for(i = 1; i < argc; i++){
		junk();
		e = FT_New_Face(l, argv[i], 0, &f);
		if(e != 0)
			sysfatal("%s: error %d", argv[i], e);
		FT_Set_Pixel_Sizes(f, 0, 20);
		for(g = 0; g < f->num_glyphs; g++){
			junk();
			e = FT_Load_Glyph(f, g, FT_LOAD_RENDER);
			if(e != 0)
				sysfatal("%s: glyph %d: error %d", argv[i], g, e);
		}
		print("%s: %d glyphs\n", argv[i], g);
		FT_Done_Face(f);
	}
	exits(nil);
}
