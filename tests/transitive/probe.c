#include <dlfcn.h>
#include <stdio.h>

extern const char *zstd_path(void);

int main(void)
{
    Dl_info bridge;
    const char *zstd = zstd_path();
    if (!zstd || !dladdr(zstd_path, &bridge)) {
        return 1;
    }
    puts(bridge.dli_fname);
    puts(zstd);
    return 0;
}
