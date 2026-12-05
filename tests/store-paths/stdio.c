#include <err.h>
#include <stdio.h>
#include <sys/stat.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    const char *path = argc > 1 ? argv[1] : STORE_DIR "/new/message";
    struct stat st;
    if (access(path, R_OK) < 0 || stat(path, &st) < 0) {
        err(1, "%s", path);
    }
    if (!S_ISREG(st.st_mode)) {
        errx(1, "%s is not a regular file", path);
    }

    FILE *file = fopen(path, "r");
    if (!file) {
        err(1, "fopen");
    }
    char message[64];
    if (!fgets(message, sizeof(message), file)) {
        errx(1, "expected a message");
    }
    fclose(file);
    puts(message);
    return 0;
}
