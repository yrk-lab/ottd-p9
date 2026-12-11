/*
 * uname: the system's name and $cputype (ottd/rt).  Fields are
 * glibc's size.
 */
#ifndef __OTTD_SYS_UTSNAME_H
#define __OTTD_SYS_UTSNAME_H
struct utsname {
	char	sysname[65];
	char	nodename[65];
	char	release[65];
	char	version[65];
	char	machine[65];
	char	domainname[65];
};
extern "C" int	uname(struct utsname*);
#endif
