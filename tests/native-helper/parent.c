#include <err.h>
#include <unistd.h>

int main(void)
{
    char *args[] = {"helper", NULL};
    execv(HELPER, args);
    err(1, "execv");
}
