/*
 * ioctl: FIONBIO on a socket only (net_p9.c's c_ioctl; sockets never block).
 */
#ifndef __OTTD_SYS_IOCTL_H
#define __OTTD_SYS_IOCTL_H
#define FIONBIO	0x5421
extern "C" int	c_ioctl(int, unsigned long long, ...);
inline int
ioctl(int fd, unsigned long long req, void *arg)
{
	return c_ioctl(fd, req, arg);
}
#endif
