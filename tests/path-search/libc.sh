set -eu

# Both probes see the same files outside the store. Their outputs can be
# compared verbatim, including the path of the helper each one selected.
mkdir first second native bundled
cat > first/helper <<'SH'
#!/bin/sh
printf '%s\n' "$0" "${PARENT_MARK-unset}" "$@"
if [ "$1" = spawn ]; then
    printf 'spawn file action\n' >&9
fi
SH
chmod +x first/helper
cp first/helper second/helper
printf 'echo "plain $0"; exit 23\n' > plain
chmod +x plain
ln -s loop loop
printf -v long_dir '%01100d' 0

capture() {
    local probe=$1 result=$2 status=0
    shift 2
    env -i LC_ALL=C PARENT_MARK=passed "$probe" "$method" "$@" \
        > "$result/stdout" 2> "$result/stderr" || status=$?
    printf '%d\n' "$status" > "$result/status"
}

compare() {
    local scenario=$1
    shift
    capture "$nativeProbe" native "$@"
    capture "$bundledProbe" bundled "$@"
    if ! diff -ru native bundled; then
        echo "$method differs from Darwin libc for $scenario" >&2
        exit 1
    fi
}

for method in exec spawn; do
    compare 'search order' first:second helper "$method" 'two words' ""
    compare 'reversed order' second:first helper "$method"
    compare 'name containing a slash' first ./second/helper "$method"
    compare 'missing and non-directory entries' absent:plain:second helper "$method"
    compare 'symlink loop' loop:second helper "$method"
    compare 'missing helper' first:second missing
    compare 'empty name' first:second ""

    chmod a-x first/helper
    compare 'non-executable first match' first:second helper "$method"
    compare 'permission denied then missing' first:absent helper "$method"
    chmod u+x first/helper

    compare 'empty PATH' "" plain
    compare 'empty PATH component' absent::first plain
    compare 'explicit shell fallback' absent ./plain
    compare 'unset PATH' @unset sh -c 'echo default-path'
    compare 'overlong PATH component' "$long_dir:second" helper "$method"
done
