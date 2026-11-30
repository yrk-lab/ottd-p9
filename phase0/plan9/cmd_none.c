/*
 * The console in /srv where there is none (goken, plan9port, the
 * native Linux builds): nothing is posted, no line ever waits, the
 * output goes nowhere.  cmd9f.c has it on 9front and 9legacy.  No
 * includes: the native builds compile it with the system's compiler.
 */

char*
p9cmdpost(void)
{
	return 0;
}

int
p9cmdline(char *buf, int n)
{
	(void)buf;
	(void)n;
	return -1;
}

void
p9cmdout(char *s, long n)
{
	(void)s;
	(void)n;
}
