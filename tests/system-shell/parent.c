#include <err.h>
#include <stdlib.h>
#include <sys/wait.h>

int main(int argc, char **argv)
{
    if (argc != 2 || !system(NULL)) {
        errx(1, "expected a command and an available shell");
    }

    int status = system(argv[1]);
    if (status == -1) {
        err(1, "system");
    }
    if (!WIFEXITED(status)) {
        errx(1, "shell did not exit normally");
    }
    return WEXITSTATUS(status);
}
