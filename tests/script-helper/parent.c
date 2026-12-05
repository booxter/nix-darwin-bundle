#include <err.h>
#include <errno.h>
#include <fcntl.h>
#include <spawn.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

static int spawn_helper(const char *path, char *const args[], char *const env[])
{
    posix_spawn_file_actions_t actions;
    int error = posix_spawn_file_actions_init(&actions);
    if (error) {
        errx(1, "spawn actions: %s", strerror(error));
    }
    error = posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, "spawned",
                                              O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (error) {
        errx(1, "redirect stdout: %s", strerror(error));
    }
    pid_t child;
    error = posix_spawn(&child, path, &actions, NULL, args, env);
    posix_spawn_file_actions_destroy(&actions);
    if (!error) {
        int status;
        if (waitpid(child, &status, 0) < 0 || !WIFEXITED(status) || WEXITSTATUS(status)) {
            errx(1, "spawned helper failed");
        }
    }
    return error;
}

int main(int argc, char **argv)
{
    char *args[] = {"caller argv0", "two words", "", NULL};
    char *env[] = {argc == 3 ? "MARK=denied" : "MARK=passed", NULL};
    const char *path = getenv("HELPER_PATH");
    if (!path) {
        path = HELPER;
    }
    int error;
    if (argc >= 2 && strcmp(argv[1], "spawn") == 0) {
        error = spawn_helper(path, args, env);
    } else if (argc >= 2 && strcmp(argv[1], "exec") == 0) {
        execve(path, args, env);
        error = errno;
    } else {
        errx(1, "expected spawn or exec");
    }
    if (error != (argc == 3 ? EACCES : 0)) {
        errx(1, "%s: unexpected result %d", argv[1], error);
    }
    return 0;
}
