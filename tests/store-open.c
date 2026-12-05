#include <fcntl.h>
#include <stdio.h>
#include <unistd.h>

int main(void)
{
    int fd = open(MESSAGE_PATH, O_RDONLY);
    if (fd == -1) {
        perror(MESSAGE_PATH);
        return 1;
    }

    char buffer[64];
    ssize_t size = read(fd, buffer, sizeof(buffer));
    close(fd);
    if (size < 0) {
        perror("read");
        return 1;
    }
    return fwrite(buffer, 1, size, stdout) != (size_t)size;
}
