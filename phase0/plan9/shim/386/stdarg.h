/* va_list for translated code on Plan 9 386, as in 9front's /386/include/u.h.
 * i386's va_list is this char* itself (amd64's, ../stdarg.h, is a
 * __va_list_tag that holds it). */
typedef	char*	va_list;
#define va_start(list, start) list =\
	(sizeof(start) < 4?\
		(char*)((int*)&(start)+1):\
		(char*)(&(start)+1))
#define va_end(list)\
	((void)0)
#define va_copy(dst, src)\
	((dst) = (src))
#define va_arg(list, mode)\
	((sizeof(mode) == 1)?\
		((list += 4), (mode*)list)[-4]:\
	(sizeof(mode) == 2)?\
		((list += 4), (mode*)list)[-2]:\
		((list += sizeof(mode)), (mode*)list)[-1])
