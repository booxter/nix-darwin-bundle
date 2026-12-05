#include <err.h>
#include <limits.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    if (argc != 2) {
        errx(1, "expected a symlink path");
    }

    struct stat st;
    if (lstat(argv[1], &st) < 0) {
        err(1, "lstat %s", argv[1]);
    }
    if (!S_ISLNK(st.st_mode)) {
        errx(1, "%s is not a symlink", argv[1]);
    }

    char target[PATH_MAX];
    ssize_t length = readlink(argv[1], target, sizeof(target));
    if (length < 0) {
        err(1, "readlink %s", argv[1]);
    }
    printf("%.*s\n", (int)length, target);
    return 0;
}
