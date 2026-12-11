/*
 * The user's home: getpwuid gives $home (ottd/rt).
 */
#ifndef __OTTD_PWD_H
#define __OTTD_PWD_H
#include <sys/types.h>
struct passwd {
	char	*pw_name;
	char	*pw_passwd;
	uid_t	pw_uid;
	gid_t	pw_gid;
	char	*pw_gecos;
	char	*pw_dir;
	char	*pw_shell;
};
extern "C" {
struct passwd*	getpwuid(uid_t);
uid_t	getuid(void);
}
#endif
