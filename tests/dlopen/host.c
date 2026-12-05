#include <dlfcn.h>
#include <err.h>
#include <stdio.h>

int *shared_value(void);

int main(int argc, char **argv)
{
    if (argc != 2) {
        errx(1, "expected a sibling library path");
    }
    if (!dlopen(NULL, RTLD_NOW)) {
        errx(1, "dlopen(NULL): %s", dlerror());
    }

    *shared_value() = 37;
    void *plugin = dlopen(PLUGIN, RTLD_NOW | RTLD_LOCAL);
    if (!plugin) {
        errx(1, "dlopen(%s): %s", PLUGIN, dlerror());
    }

    void (*probe)(const char *) = dlsym(plugin, "probe");
    Dl_info image;
    if (!probe || !dladdr(probe, &image)) {
        errx(1, "cannot locate probe in plugin");
    }
    puts(image.dli_fname);
    probe(argv[1]);
    return 0;
}
