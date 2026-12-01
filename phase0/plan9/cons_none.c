/*
 * The console in /srv where there is none (goken, plan9port, the
 * native Linux builds): nothing is posted, no line ever waits.
 * cons9f.c has it on 9front and 9legacy.  No includes: the native
 * builds compile it with the system's compiler.
 */

char*
p9cmdpost(void)
{
	return 0;
}

char*
p9cmdtake(void)
{
	return 0;
}

void
p9cmddone(void)
{
}

void
p9cmdout(char *s, long n)
{
	(void)s;
	(void)n;
}
