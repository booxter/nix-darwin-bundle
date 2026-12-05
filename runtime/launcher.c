#include <err.h>
#include <errno.h>
#include <libgen.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static const char store_path[] = {
#embed <program-path>
};

static int names_launcher(const char *arg0, const char *launcher)
{
    const char *name = strrchr(launcher, '/') + 1;
    const char *slash = strrchr(arg0, '/');
    if (!slash) {
        return strcmp(arg0, name) == 0;
    }
    if (strcmp(slash + 1, name) != 0) {
        return 0;
    }

    char resolved[PATH_MAX];
    return realpath(arg0, resolved) && strcmp(resolved, launcher) == 0;
}

int main(int argc, char **argv, char **envp)
{
    char image[PATH_MAX], resolved[PATH_MAX], bin[PATH_MAX], program[PATH_MAX];
    uint32_t size = sizeof(image);
    if (_NSGetExecutablePath(image, &size) != 0) {
        errx(126, "launcher path too long");
    }
    // Select the bundled program even when NIX_REDIRECTS overrides its runtime mappings.
    if (!realpath(image, resolved) || !dirname_r(resolved, bin) || !dirname_r(bin, program)) {
        err(126, "locate bundle root");
    }
    if (strlcat(program, store_path, sizeof(program)) >= sizeof(program)) {
        errx(126, "bundled program path too long");
    }
    // Programs such as groff find sibling helpers through argv[0]. Keep an
    // explicit alias for programs that dispatch on the caller's chosen name.
    if (argc && names_launcher(argv[0], resolved)) {
        argv[0] = program;
    }
    execve(program, argv, envp);
    err(errno == ENOENT ? 127 : 126, "%s", program);
}
