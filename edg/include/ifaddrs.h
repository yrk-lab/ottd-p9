/*
 * getifaddrs: net_p9.c reports no interfaces.
 */
#ifndef __OTTD_IFADDRS_H
#define __OTTD_IFADDRS_H
#include <sys/socket.h>
struct ifaddrs {
	struct ifaddrs	*ifa_next;
	char	*ifa_name;
	unsigned int	ifa_flags;
	struct sockaddr	*ifa_addr;
	struct sockaddr	*ifa_netmask;
	struct sockaddr	*ifa_broadaddr;
	void	*ifa_data;
};
extern "C" {
int	c_getifaddrs(void*);
void	c_freeifaddrs(void*);
}
inline int getifaddrs(struct ifaddrs **p) { return c_getifaddrs(p); }
inline void freeifaddrs(struct ifaddrs *p) { c_freeifaddrs(p); }
#endif
