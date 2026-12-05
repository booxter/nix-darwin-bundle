#include <err.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static void check_long_path(void)
{
    char path[PATH_MAX] = STORE_DIR "/";
    size_t prefix = strlen(path);
    memset(path + prefix, 'x', sizeof(path) - prefix - 1);
    path[sizeof(path) - 1] = '\0';
    if (open(path, O_RDONLY) != -1 || errno != ENAMETOOLONG) {
        errx(1, "expected ENAMETOOLONG after relocating the path");
    }
}

int main(void)
{
    check_long_path();
    if (mkdir(STORE_DIR "/new/scratch", 0700) < 0) {
        err(1, "mkdir");
    }
    if (chdir(STORE_DIR "/new/scratch") < 0) {
        err(1, "chdir");
    }

    umask(0);
    int fd = openat(AT_FDCWD, STORE_DIR "/new/created", O_CREAT | O_EXCL | O_WRONLY, 0640);
    if (fd < 0) {
        err(1, "openat");
    }
    struct stat st;
    if (fstat(fd, &st) < 0 || (st.st_mode & 0777) != 0640) {
        errx(1, "unexpected creation mode");
    }
    if (write(fd, "relocated", 9) != 9 || close(fd) < 0) {
        err(1, "write");
    }

    if (chdir("..") < 0 || rmdir(STORE_DIR "/new/scratch") < 0) {
        err(1, "remove scratch directory");
    }
    return 0;
}
