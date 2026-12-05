#include <err.h>
#include <errno.h>
#include <spawn.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>

int main(void)
{
    if (system("test -z \"$DYLD_INSERT_LIBRARIES\"") != 0) {
        errx(1, "unexpected preload environment in the shell");
    }

    const char *helper = STORE_DIR "/new/helper";
    char *args[] = {"helper", "spawn", NULL};
    char *env[] = {NULL};
    pid_t child;
    int error = posix_spawn(&child, helper, NULL, NULL, args, env);
    if (error) {
        errno = error;
        err(1, "posix_spawn");
    }
    int status;
    if (waitpid(child, &status, 0) < 0 || !WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        errx(1, "spawned helper failed");
    }

    args[1] = "exec";
    execve(helper, args, env);
    err(1, "execve");
}
