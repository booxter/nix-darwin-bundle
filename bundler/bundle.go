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

func isSystemLibrary(path string) bool {
	return strings.HasPrefix(path, "/usr/lib/") || strings.HasPrefix(path, "/System/Library/")
}

func bundle(executable, output string) error {
	source, err := filepath.EvalSymlinks(executable)
	if err != nil {
		return err
	}
	source, err = filepath.Abs(source)
	if err != nil {
		return err
	}
	writer := bundleWriter{
		executableDir: filepath.Dir(source),
		libDir:        filepath.Join(output, "lib"),
		copied:        make(map[string]string),
	}
	target := filepath.Join(output, "bin", filepath.Base(executable))
	return writer.copyImage(source, target, macho.TypeExec, nil)
}

type bundleWriter struct {
	executableDir string
	libDir        string
	copied        map[string]string // resolved source path to bundled path
}

func (b *bundleWriter) copyLibrary(path string, runPaths []string) (string, error) {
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
	return target, b.copyImage(source, target, macho.TypeDylib, runPaths)
}

func (b *bundleWriter) copyImage(source, target string, kind macho.Type, inherited []string) error {
	imports, err := b.readImports(source, kind, inherited)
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
	for _, library := range imports.libraries {
		name, err := b.bundledName(library, source, target, imports)
		if err != nil {
			return err
		}
		if name != library {
			changes = append(changes, "-change", library, name)
		}
	}
	if len(changes) == 0 {
		return nil
	}
	return editLoadCommands(target, changes...)
}

func (b *bundleWriter) bundledName(name, source, target string, imports *imageImports) (string, error) {
	path := b.expandPath(name, source)
	if suffix, ok := strings.CutPrefix(name, "@rpath/"); ok {
		var err error
		path, err = imports.findDylib(suffix)
		if err != nil {
			return "", fmt.Errorf("resolve %s in %s: %w", name, source, err)
		}
	}
	if !filepath.IsAbs(path) || isSystemLibrary(path) {
		return path, nil
	}

	dst, err := b.copyLibrary(path, imports.runPaths)
	if err != nil {
		return "", err
	}
	relative, err := filepath.Rel(filepath.Dir(target), dst)
	if err != nil {
		return "", err
	}
	return "@loader_path/" + relative, nil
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
