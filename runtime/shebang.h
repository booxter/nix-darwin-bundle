#include <errno.h>
#include <sys/mman.h>

// XNU's IMG_SHSIZE is private. The kernel looks for a newline or comment
// in the first 512 bytes and splits the interpreter and flags on spaces or tabs.
enum { shebang_limit = 512 };

struct script_call {
    const char *path;
    char *const *argv;
    char line[shebang_limit + 1];
    char interpreter[PATH_MAX];
    char **script_argv;
    size_t argv_bytes;
};

static int read_store_shebang(const char *path, char *line)
{
    struct stat st;
    if (stat(path, &st) < 0 || !S_ISREG(st.st_mode) || (st.st_mode & (S_ISUID | S_ISGID))) {
        return 0;
    }
    int fd = open(path, O_RDONLY | O_CLOEXEC | O_NONBLOCK);
    if (fd < 0) {
        return 0;
    }
    ssize_t size;
    do {
        size = read(fd, line, shebang_limit);
    } while (size < 0 && errno == EINTR);
    close(fd);
    if (size < 3 || line[0] != '#' || line[1] != '!') {
        return 0;
    }
    line[size] = '\0';
    char *end = strpbrk(line + 2, "#\n");
    if (!end) {
        return 0;
    }
    *end = '\0';
    const char *interpreter = line + 2 + strspn(line + 2, " \t");
    return strncmp(interpreter, "/nix/store/", sizeof("/nix/store/") - 1) == 0;
}

static int set_interpreter_argv(struct script_call *call)
{
    char *words[shebang_limit / 2];
    size_t count = 0;
    char *next;
    for (char *word = strtok_r(call->line + 2, " \t", &next); word;
         word = strtok_r(NULL, " \t", &next)) {
        words[count++] = word;
    }
    size_t argc = 0;
    while (call->argv && call->argv[argc]) {
        argc++;
    }

    // execve can run in a forked child. Keep the argv off the heap and avoid
    // allocating an unbounded array on the caller's stack.
    size_t tail = argc ? argc - 1 : 0;
    call->argv_bytes = (count + 1 + tail + 1) * sizeof(char *);
    char **args = mmap(NULL, call->argv_bytes, PROT_READ | PROT_WRITE,
                       MAP_PRIVATE | MAP_ANON, -1, 0);
    if (args == MAP_FAILED) {
        return errno;
    }
    call->script_argv = args;
    memcpy(args, words, count * sizeof(char *));
    args[count++] = (char *)call->path;
    if (tail) {
        memcpy(args + count, call->argv + 1, tail * sizeof(char *));
    }
    args[count + tail] = NULL;
    call->path = rewrite(words[0], call->interpreter);
    args[0] = (char *)call->path;
    call->argv = args;
    return 0;
}

static int prepare_script_call(struct script_call *call, const char *path, char *const argv[])
{
    call->path = path;
    call->argv = argv;
    // Relative paths can depend on spawn file actions. Only handle absolute
    // paths inside the bundled store under the default redirect.
    if (!path || !bundle_root[0] || strncmp(path, to[0], strlen(to[0])) != 0 ||
        !read_store_shebang(path, call->line)) {
        return 0;
    }
    // Let the kernel handle credential transitions, including spawn RESETIDS.
    if (getuid() != geteuid() || getgid() != getegid()) {
        return 0;
    }
    if (faccessat(AT_FDCWD, path, X_OK, AT_EACCESS) < 0) {
        return errno;
    }
    return set_interpreter_argv(call);
}

static void release_script_call(struct script_call *call)
{
    if (call->script_argv) {
        munmap(call->script_argv, call->argv_bytes);
    }
}
