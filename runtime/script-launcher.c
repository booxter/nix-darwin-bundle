#include <err.h>
#include <errno.h>
#include <unistd.h>

static const char script_path[] = {
#embed <script-path>
};

int main(int argc, char **argv, char **envp)
{
    // libredirect maps both the script and its shebang interpreter at exec time.
    execve(script_path, argv, envp);
    err(errno == ENOENT ? 127 : 126, "%s", script_path);
}
