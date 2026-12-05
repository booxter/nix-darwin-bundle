#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <libgen.h>
#include <limits.h>
#include <pthread.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static char bundle_root[PATH_MAX];
static pthread_once_t root_once = PTHREAD_ONCE_INIT;

static void locate_bundle(void)
{
    Dl_info image;
    char path[PATH_MAX];
    if (!dladdr(locate_bundle, &image) || !realpath(image.dli_fname, path)) {
        return;
    }

    // The interposer lives one directory below the bundle root.
    char libexec[PATH_MAX];
    if (dirname_r(path, libexec)) {
        dirname_r(libexec, bundle_root);
    }
}

static const char *redirect_path(const char *path, char relocated[PATH_MAX])
{
    if (!path) {
        errno = EFAULT;
        return NULL;
    }
    if (strncmp(path, "/nix/store/", sizeof("/nix/store/") - 1) != 0) {
        return path;
    }

    pthread_once(&root_once, locate_bundle);
    if (!bundle_root[0]) {
        errno = ENOENT;
        return NULL;
    }

    // When running directly from a Nix output the bundle is itself in the store.
    size_t length = strlen(bundle_root);
    if (strncmp(path, bundle_root, length) == 0 &&
        (path[length] == '/' || path[length] == '\0')) {
        return path;
    }
    if (snprintf(relocated, PATH_MAX, "%s%s", bundle_root, path) >= PATH_MAX) {
        errno = ENAMETOOLONG;
        return NULL;
    }
    return relocated;
}

static int bundle_open(const char *path, int flags, ...)
{
    char relocated[PATH_MAX];
    path = redirect_path(path, relocated);
    if (!path) {
        return -1;
    }
    if (flags & O_CREAT) {
        va_list args;
        va_start(args, flags);
        int mode = va_arg(args, int);
        va_end(args);
        return open(path, flags, mode);
    }
    return open(path, flags);
}

// dyld binds open in other images to bundle_open. Our own calls reach libc.
__attribute__((used, section("__DATA,__interpose")))
static const struct {
    __typeof__(&open) replacement;
    __typeof__(&open) original;
} interpose_open = {bundle_open, open};
