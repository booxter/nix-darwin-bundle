#include <err.h>
#include <errno.h>
#include <fcntl.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

static int launch_error(int error)
{
    // A helper can exit with the same number as an errno.
    fprintf(stderr, "launch error %d\n", error);
    return error;
}

static void set_spawn_directory(posix_spawn_file_actions_t *actions)
{
    const char *dir = getenv("SPAWN_DIR");
    if (!dir || !*dir) {
        return;
    }

    const char *use_fd = getenv("SPAWN_FD");
    int error;
    if (use_fd && *use_fd) {
        int fd = open(dir, O_RDONLY | O_DIRECTORY | O_CLOEXEC);
        if (fd < 0) {
            err(1, "open spawn directory");
        }
        error = posix_spawn_file_actions_addfchdir_np(actions, fd);
    } else {
        error = posix_spawn_file_actions_addchdir_np(actions, dir);
    }
    if (!error) {
        error = posix_spawn_file_actions_addchdir_np(actions, "bin");
    }
    if (error) {
        errx(1, "spawn directory: %s", strerror(error));
    }
}

int main(int argc, char **argv)
{
    if (argc < 4) {
        errx(1, "usage: parent exec|spawn search-path file [args...]");
    }
    const char *path = strcmp(argv[2], "@helpers") == 0 ? HELPER_PATH : argv[2];
    if (strcmp(path, "@unset") != 0 &&
        (setenv("PATH", path, 1) || setenv("EXPECTED_PATH", path, 1))) {
        err(1, "setenv");
    }

    char **args = argv + 3;
    if (strcmp(argv[1], "exec") == 0) {
        execvp(args[0], args);
        return launch_error(errno);
    }
    char *empty_env[] = {NULL};
    posix_spawn_file_actions_t actions;
    int error = posix_spawn_file_actions_init(&actions);
    if (error) {
        errx(1, "spawn file actions: %s", strerror(error));
    }
    error = posix_spawn_file_actions_adddup2(&actions, STDOUT_FILENO, 9);
    if (error) {
        errx(1, "redirect fd 9: %s", strerror(error));
    }
    pid_t child;
    set_spawn_directory(&actions);
    error = posix_spawnp(&child, args[0], &actions, NULL, args, empty_env);
    posix_spawn_file_actions_destroy(&actions);
    if (error) {
        return launch_error(error);
    }
    int status;
    if (waitpid(child, &status, 0) < 0 || !WIFEXITED(status)) {
        errx(1, "helper did not exit normally");
    }
    return WEXITSTATUS(status);
}
