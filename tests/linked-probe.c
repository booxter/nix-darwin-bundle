#include <dlfcn.h>
#include <stdio.h>
#include <zstd.h>

int main(void)
{
    Dl_info image;
    if (ZSTD_versionNumber() == 0 || !dladdr(ZSTD_versionNumber, &image)) {
        return 1;
    }
    puts(image.dli_fname);
    return 0;
}
