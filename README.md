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

| Tool | What it copies |
| --- | --- |
| nix-darwin-bundle | The command, its libraries, helper programs, and data files go in one movable folder. |
| [nix-bundle-exe](https://github.com/3noch/nix-bundle-exe) | Executables and their shared libraries go in a movable folder on macOS or Linux. |
| [nix copy](https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-copy.html) | The package and its dependencies go into another Nix store. |

## License

[MIT](LICENSE)
