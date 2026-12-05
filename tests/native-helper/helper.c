#include <dlfcn.h>
#include <err.h>
#include <stdio.h>

extern const char *zstd_path(void);

int main(void)
{
    FILE *file = fopen(MESSAGE, "r");
    if (!file) {
        err(1, "fopen");
    }
    char message[64];
    if (!fgets(message, sizeof(message), file)) {
        errx(1, "expected a message");
    }
    fclose(file);

    Dl_info bridge;
    const char *leaf = zstd_path();
    if (!leaf || !dladdr(zstd_path, &bridge)) {
        errx(1, "could not locate loaded libraries");
    }
    puts(message);
    puts(bridge.dli_fname);
    puts(leaf);
    return 0;
}
