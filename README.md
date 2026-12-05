# nix-darwin-bundle

Package a Nix command-line tool in a folder you can move or copy to another
Apple Silicon Mac. You need Nix to build the bundle. The Mac that runs it
doesn't need Nix. macOS application bundles (`.app`) are not supported yet.

## Usage

With Nix flakes enabled, build and run GNU Hello:

```sh
nix bundle --bundler github:booxter/nix-darwin-bundle --out-link result 'nixpkgs#hello'
cp -RH result hello-bundle
./hello-bundle/bin/hello
```

`result` is a link into the Nix store. Copy the whole `hello-bundle` folder
when you move the program.

## Alternatives

| Tool | Runs directly from a folder you can move | Finds data at hard-coded `/nix/store` paths | What you can ship on macOS |
| --- | --- | --- | --- |
| **nix-darwin-bundle** | ✅ | ✅ Redirects file access to the bundled copy | A command with its libraries, helpers, and data. No `.app` yet. |
| [nix-bundle-exe](https://github.com/3noch/nix-bundle-exe) | ✅ | ❌ | A smaller bundle when executables and their linked libraries are all you need. |
| [nix-bundle-dir](https://github.com/logos-co/nix-bundle-dir) | ✅ | ❌ Flags embedded paths by default | A folder of commands or libraries. Can also preserve an existing signed, self-contained `.app`. |
| [nix-bundle-darwin](https://tangled.org/niklaskorz.eu/nix-bundle-darwin) | ✅ | ❌ Handles library links and symlinks only | A movable `.app`. The project lists Zed and VSCodium as working. |
| [nix-bundle-macos](https://github.com/ariutta/nix-bundle-macos) | ❌ Fixed install location | ✅ If the new path fits in the binary | An `.app` for `/Applications` or a command for `/usr/local`. |
| [nix-rootless-bundler](https://github.com/bigolu/nix-rootless-bundler) | ❌ Extracts before running | ✅ Rewrites paths on extraction | A single executable you can move. It uses a short path under `/tmp` for the store. |
| [nix-bundle-app](https://github.com/SergioRibera/nix-bundle-app) | ✅ With its `.app` output | ❌ Rewrites library paths only | An `.app`, `.dmg`, or `.pkg`, with optional signing tools. |
| [nix copy](https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-copy.html) | ❌ Runs from the destination's Nix store | ✅ Uses the original paths | The original package, including any `.app`. Installed packages can share dependencies. |

## License

[MIT](LICENSE)
