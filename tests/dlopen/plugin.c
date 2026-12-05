#include <dlfcn.h>
#include <err.h>
#include <stdio.h>

const char *zstd_path(void);

void probe(const char *path)
{
    void *handle = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    if (!handle) {
        errx(1, "dlopen(%s): %s", path, dlerror());
    }

    int (*sibling)(void) = dlsym(handle, "sibling");
    Dl_info image;
    if (!sibling || sibling() != 42 || !dladdr(sibling, &image)) {
        errx(1, "cannot call or locate sibling");
    }
    puts(image.dli_fname);

    const char *dependency = zstd_path();
    if (!dependency) {
        errx(1, "cannot locate linked zstd");
    }
    puts(dependency);
}
