/*
 * amd64's glibc names are the usual ones (../386/names.h): none to map.
 */

/* __THREW__ (../rename.h): pointer-sized, as llvm-cbe declares it */
extern unsigned long long *eh_self(void);
