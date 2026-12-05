package main

import (
	"debug/macho"
	"fmt"
	"io"
	"os"
	"path/filepath"
)

func bundle(executable, output string) error {
	source, err := os.Open(executable)
	if err != nil {
		return err
	}
	defer source.Close()

	image, err := macho.NewFile(source)
	if err != nil {
		return fmt.Errorf("read Mach-O executable %s: %w", executable, err)
	}
	if image.Type != macho.TypeExec {
		return fmt.Errorf("%s is not a Mach-O executable", executable)
	}

	bin := filepath.Join(output, "bin")
	if err := os.MkdirAll(bin, 0755); err != nil {
		return err
	}

	path := filepath.Join(bin, filepath.Base(executable))
	target, err := os.OpenFile(path, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0755)
	if err != nil {
		return err
	}
	if _, err := io.Copy(target, source); err != nil {
		target.Close()
		return fmt.Errorf("copy %s to %s: %w", executable, path, err)
	}
	return target.Close()
}

func main() {
	if len(os.Args) != 3 {
		fmt.Fprintln(os.Stderr, "usage: nix-darwin-bundle EXECUTABLE OUTPUT")
		os.Exit(2)
	}
	if err := bundle(os.Args[1], os.Args[2]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
