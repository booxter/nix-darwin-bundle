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

func importedLibraries(path string, want macho.Type) ([]string, error) {
	image, err := macho.Open(path)
	if err != nil {
		return nil, fmt.Errorf("read Mach-O image %s: %w", path, err)
	}
	defer image.Close()
	if image.Type != want {
		return nil, fmt.Errorf("%s: expected Mach-O type %s, got %s", path, want, image.Type)
	}
	return image.ImportedLibraries()
}

func isSystemLibrary(path string) bool {
	return strings.HasPrefix(path, "/usr/lib/") || strings.HasPrefix(path, "/System/Library/")
}

func bundle(executable, output string) error {
	source, err := filepath.EvalSymlinks(executable)
	if err != nil {
		return err
	}
	writer := bundleWriter{
		executableDir: filepath.Dir(source),
		libDir:        filepath.Join(output, "lib"),
		copied:        make(map[string]string),
	}
	target := filepath.Join(output, "bin", filepath.Base(executable))
	return writer.copyImage(source, target, macho.TypeExec)
}

type bundleWriter struct {
	executableDir string
	libDir        string
	copied        map[string]string // resolved source path to bundled path
}

func (b *bundleWriter) copyLibrary(path string) (string, error) {
	source, err := filepath.EvalSymlinks(path)
	if err != nil {
		return "", err
	}
	if target, ok := b.copied[source]; ok {
		return target, nil
	}

	target := filepath.Join(b.libDir, filepath.Base(path))
	// Record the destination before following imports so a cycle can link back to it.
	b.copied[source] = target
	return target, b.copyImage(source, target, macho.TypeDylib)
}

func (b *bundleWriter) copyImage(source, target string, kind macho.Type) error {
	libraries, err := importedLibraries(source, kind)
	if err != nil {
		return err
	}
	if err := copyFile(source, target); err != nil {
		return err
	}

	var changes []string
	if kind == macho.TypeDylib {
		changes = append(changes, "-id", "@rpath/"+filepath.Base(target))
	}
	for _, library := range libraries {
		path := library
		if suffix, ok := strings.CutPrefix(library, "@loader_path/"); ok {
			path = filepath.Join(filepath.Dir(source), suffix)
		} else if suffix, ok := strings.CutPrefix(library, "@executable_path/"); ok {
			path = filepath.Join(b.executableDir, suffix)
		} else if !filepath.IsAbs(library) || isSystemLibrary(library) {
			continue
		}

		dst, err := b.copyLibrary(path)
		if err != nil {
			return err
		}
		relative, err := filepath.Rel(filepath.Dir(target), dst)
		if err != nil {
			return err
		}
		changes = append(changes, "-change", library, "@loader_path/"+relative)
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
