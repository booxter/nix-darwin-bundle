#include <dlfcn.h>
#include <zstd.h>

const char *zstd_path(void)
{
    Dl_info image;
    if (ZSTD_versionNumber() == 0 || !dladdr(ZSTD_versionNumber, &image)) {
        return NULL;
    }
    return image.dli_fname;
}
