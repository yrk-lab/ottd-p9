/*
 * Address conversion, IPv4 only (rt: ottd/rt/inet.c).
 */
#ifndef __OTTD_ARPA_INET_H
#define __OTTD_ARPA_INET_H
#include <netinet/in.h>
extern "C" {
in_addr_t	inet_addr(const char*);
const char*	inet_ntop(int, const void*, char*, socklen_t);
int	inet_pton(int, const char*, void*);
}
#endif
