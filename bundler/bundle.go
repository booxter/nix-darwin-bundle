package main

import (
	"debug/macho"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

func executableLibraries(executable string) ([]string, error) {
	image, err := macho.Open(executable)
	if err != nil {
		return nil, fmt.Errorf("read Mach-O executable %s: %w", executable, err)
	}
	defer image.Close()
	if image.Type != macho.TypeExec {
		return nil, fmt.Errorf("%s is not a Mach-O executable", executable)
	}
	return image.ImportedLibraries()
}

func isSystemLibrary(path string) bool {
	return strings.HasPrefix(path, "/usr/lib/") || strings.HasPrefix(path, "/System/Library/")
}

func bundle(executable, output string) error {
	libraries, err := executableLibraries(executable)
	if err != nil {
		return err
	}

	target := filepath.Join(output, "bin", filepath.Base(executable))
	if err := copyFile(executable, target); err != nil {
		return err
	}

	var changes []string
	for _, library := range libraries {
		if !filepath.IsAbs(library) || isSystemLibrary(library) {
			continue
		}

		name := filepath.Base(library)
		dst := filepath.Join(output, "lib", name)
		if err := copyFile(library, dst); err != nil {
			return err
		}
		if err := editLoadCommands(dst, "-id", "@rpath/"+name); err != nil {
			return err
		}
		changes = append(changes, "-change", library, "@loader_path/../lib/"+name)
	}
	if len(changes) == 0 {
		return nil
	}
	return editLoadCommands(target, changes...)
}

func copyFile(src, dst string) error {
	source, err := os.Open(src)
	if err != nil {
		return err
	}
	defer source.Close()

	if err := os.MkdirAll(filepath.Dir(dst), 0755); err != nil {
		return err
	}
	target, err := os.OpenFile(dst, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0755)
	if err != nil {
		return err
	}
	if _, err := io.Copy(target, source); err != nil {
		target.Close()
		return fmt.Errorf("copy %s to %s: %w", src, dst, err)
	}
	return target.Close()
}

func editLoadCommands(path string, changes ...string) error {
	if output, err := exec.Command("install_name_tool", append(changes, path)...).CombinedOutput(); err != nil {
		return fmt.Errorf("edit load commands in %s: %w: %s", path, err, output)
	}
	// Editing a Mach-O image invalidates its signature on Apple Silicon.
	if output, err := exec.Command("rcodesign", "sign", path).CombinedOutput(); err != nil {
		return fmt.Errorf("sign %s: %w: %s", path, err, output)
	}
	return nil
}
