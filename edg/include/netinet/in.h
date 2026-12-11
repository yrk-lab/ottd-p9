/*
 * IPv4 and IPv6 addresses as glibc has them; only IPv4 is served.
 */
#ifndef __OTTD_NETINET_IN_H
#define __OTTD_NETINET_IN_H
#include <stdint.h>
#include <sys/socket.h>

typedef uint32_t	in_addr_t;
typedef uint16_t	in_port_t;
struct in_addr {
	in_addr_t	s_addr;
};
struct sockaddr_in {
	sa_family_t	sin_family;
	in_port_t	sin_port;
	struct in_addr	sin_addr;
	unsigned char	sin_zero[8];
};
struct in6_addr {
	unsigned char	s6_addr[16];
};
struct sockaddr_in6 {
	sa_family_t	sin6_family;
	in_port_t	sin6_port;
	uint32_t	sin6_flowinfo;
	struct in6_addr	sin6_addr;
	uint32_t	sin6_scope_id;
};
struct ipv6_mreq {
	struct in6_addr	ipv6mr_multiaddr;
	unsigned int	ipv6mr_interface;
};

#define IPPROTO_IP	0
#define IPPROTO_TCP	6
#define IPPROTO_UDP	17
#define IPPROTO_IPV6	41
#define IPV6_V6ONLY	26
#define INADDR_ANY	((in_addr_t)0)
#define INADDR_BROADCAST	((in_addr_t)0xffffffff)
#define INADDR_NONE	((in_addr_t)0xffffffff)
#define INADDR_LOOPBACK	((in_addr_t)0x7f000001)
#define INET_ADDRSTRLEN	16
#define INET6_ADDRSTRLEN	46

extern "C++" {
inline uint16_t htons(uint16_t x) { return (uint16_t)(x<<8 | x>>8); }
inline uint16_t ntohs(uint16_t x) { return htons(x); }
inline uint32_t htonl(uint32_t x) { return x<<24 | (x&0xff00)<<8 | (x>>8&0xff00) | x>>24; }
inline uint32_t ntohl(uint32_t x) { return htonl(x); }
}
extern const struct in6_addr	in6addr_any;
#endif
