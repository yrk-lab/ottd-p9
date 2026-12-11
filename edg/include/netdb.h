/*
 * Names over /net/cs (net_p9.c): glibc's addrinfo and numbers.
 */
#ifndef __OTTD_NETDB_H
#define __OTTD_NETDB_H
#include <netinet/in.h>

struct addrinfo {
	int	ai_flags;
	int	ai_family;
	int	ai_socktype;
	int	ai_protocol;
	socklen_t	ai_addrlen;
	struct sockaddr	*ai_addr;
	char	*ai_canonname;
	struct addrinfo	*ai_next;
};
#define AI_PASSIVE	0x1
#define AI_CANONNAME	0x2
#define AI_NUMERICHOST	0x4
#define AI_ADDRCONFIG	0x20
#define AI_NUMERICSERV	0x400
#define NI_NUMERICHOST	1
#define NI_NUMERICSERV	2
#define NI_MAXHOST	1025
#define NI_MAXSERV	32
#define EAI_NONAME	-2
#define EAI_FAIL	-4
#define EAI_FAMILY	-6
#define EAI_SERVICE	-8
#define EAI_MEMORY	-10

extern "C" {
int	c_getaddrinfo(const char*, const char*, const void*, void*);
void	c_freeaddrinfo(void*);
int	c_getnameinfo(const void*, unsigned int, char*, unsigned int, char*, unsigned int, int);
const char*	c_gai_strerror(int);
}
inline int getaddrinfo(const char *n, const char *s, const struct addrinfo *h, struct addrinfo **r) { return c_getaddrinfo(n, s, h, r); }
inline void freeaddrinfo(struct addrinfo *a) { c_freeaddrinfo(a); }
inline int getnameinfo(const struct sockaddr *a, socklen_t l, char *h, socklen_t hl, char *s, socklen_t sl, int f) { return c_getnameinfo(a, l, h, hl, s, sl, f); }
inline const char *gai_strerror(int e) { return c_gai_strerror(e); }
#endif
