#include <err.h>
#include <libgen.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    if (argc == 2 && strcmp(argv[1], "--argv0") == 0) {
        puts(argv[0]);
        return 0;
    }

    char path[PATH_MAX], resolved[PATH_MAX];
    uint32_t size = sizeof(path);
    if (_NSGetExecutablePath(path, &size) || !realpath(path, resolved)) {
        errx(1, "cannot locate executable");
    }
    if (chdir(dirname(resolved)) < 0) {
        err(1, "executable directory");
    }
    FILE *file = fopen("../share/message", "r");
    if (!file) {
        err(1, "../share/message");
    }
    char message[64];
    if (!fgets(message, sizeof(message), file)) {
        errx(1, "empty message");
    }
    fputs(message, stdout);
    return 0;
}
