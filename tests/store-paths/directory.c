#include <dirent.h>
#include <err.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>

int main(void)
{
    DIR *dir = opendir(STORE_DIR "/new");
    if (!dir) {
        err(1, "opendir");
    }
    struct dirent *entry;
    while ((entry = readdir(dir))) {
        if (strcmp(entry->d_name, ".") == 0 || strcmp(entry->d_name, "..") == 0) {
            continue;
        }
        struct stat st;
        if (fstatat(dirfd(dir), entry->d_name, &st, 0) < 0) {
            err(1, "fstatat");
        }
        if (S_ISREG(st.st_mode)) {
            puts(entry->d_name);
        }
    }
    closedir(dir);
    return 0;
}
