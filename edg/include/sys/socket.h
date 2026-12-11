/*
 * BSD sockets over ottd-p9's net_p9.c: TCP and UDP over IPv4.  The
 * structures are glibc's on x86-64, as net_p9.c reads them; the calls
 * are inline functions over its c_<name>, so members of the same names
 * keep theirs.
 */
#ifndef __OTTD_SYS_SOCKET_H
#define __OTTD_SYS_SOCKET_H
#include <sys/types.h>

typedef unsigned int	socklen_t;
typedef unsigned short	sa_family_t;

struct sockaddr {
	sa_family_t	sa_family;
	char	sa_data[14];
};

struct sockaddr_storage {
	sa_family_t	ss_family;
	char	__ss_padding[118];
	unsigned long long	__ss_align;
};

#define AF_UNSPEC	0
#define AF_INET	2
#define AF_INET6	10
#define PF_UNSPEC	AF_UNSPEC
#define PF_INET	AF_INET
#define PF_INET6	AF_INET6
#define SOCK_STREAM	1
#define SOCK_DGRAM	2
#define SOL_SOCKET	1
#define SO_REUSEADDR	2
#define SO_ERROR	4
#define SO_BROADCAST	6
#define SO_SNDBUF	7
#define SO_RCVBUF	8
#define SO_KEEPALIVE	9
#define SO_LINGER	13
#define SO_REUSEPORT	15
#define MSG_NOSIGNAL	0x4000
#define SHUT_RD	0
#define SHUT_WR	1
#define SHUT_RDWR	2

extern "C" {
int	c_socket(int, int, int);
int	c_bind(int, const void*, unsigned int);
int	c_listen(int, int);
int	c_accept(int, void*, void*);
int	c_connect(int, const void*, unsigned int);
long long	c_send(int, const void*, size_t, int);
long long	c_recv(int, void*, size_t, int);
long long	c_sendto(int, const void*, size_t, int, const void*, unsigned int);
long long	c_recvfrom(int, void*, size_t, int, void*, void*);
int	c_setsockopt(int, int, int, const void*, unsigned int);
int	c_getsockopt(int, int, int, void*, void*);
int	c_getsockname(int, void*, void*);
int	c_getpeername(int, void*, void*);
int	c_close(int);
}

inline int socket(int d, int t, int p) { return c_socket(d, t, p); }
inline int bind(int s, const struct sockaddr *a, socklen_t n) { return c_bind(s, a, n); }
inline int listen(int s, int n) { return c_listen(s, n); }
inline int accept(int s, struct sockaddr *a, socklen_t *n) { return c_accept(s, a, n); }
inline int connect(int s, const struct sockaddr *a, socklen_t n) { return c_connect(s, a, n); }
inline ssize_t send(int s, const void *b, size_t n, int f) { return c_send(s, b, n, f); }
inline ssize_t recv(int s, void *b, size_t n, int f) { return c_recv(s, b, n, f); }
inline ssize_t sendto(int s, const void *b, size_t n, int f, const struct sockaddr *a, socklen_t l) { return c_sendto(s, b, n, f, a, l); }
inline ssize_t recvfrom(int s, void *b, size_t n, int f, struct sockaddr *a, socklen_t *l) { return c_recvfrom(s, b, n, f, a, l); }
inline int setsockopt(int s, int l, int o, const void *v, socklen_t n) { return c_setsockopt(s, l, o, v, n); }
inline int getsockopt(int s, int l, int o, void *v, socklen_t *n) { return c_getsockopt(s, l, o, v, n); }
inline int getsockname(int s, struct sockaddr *a, socklen_t *n) { return c_getsockname(s, a, n); }
inline int getpeername(int s, struct sockaddr *a, socklen_t *n) { return c_getpeername(s, a, n); }
inline int shutdown(int, int) { return 0; }

#include <sys/select.h>
#endif
