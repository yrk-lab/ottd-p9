/*
 * No shared libraries on Plan 9: dlopen fails (ottd/rt).
 */
#ifndef __OTTD_DLFCN_H
#define __OTTD_DLFCN_H
#define RTLD_LAZY	1
#define RTLD_NOW	2
#define RTLD_GLOBAL	0x100
#define RTLD_LOCAL	0
extern "C" {
void*	dlopen(const char*, int);
void*	dlsym(void*, const char*);
int	dlclose(void*);
char*	dlerror(void);
}
#endif
