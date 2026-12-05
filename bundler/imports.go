package main

import (
	"debug/macho"
	"fmt"
	"path/filepath"
	"strings"
)

type imageImports struct {
	libraries []string
	runPaths  []string
	cpu       macho.Cpu
}

func (b *bundleWriter) readImports(source string, want macho.Type, inherited []string) (*imageImports, error) {
	image, err := macho.Open(source)
	if err != nil {
		return nil, fmt.Errorf("read Mach-O image %s: %w", source, err)
	}
	defer image.Close()
	if image.Type != want {
		return nil, fmt.Errorf("%s: expected Mach-O type %s, got %s", source, want, image.Type)
	}
	libraries, err := image.ImportedLibraries()
	if err != nil {
		return nil, err
	}

	// Expand each run path at its declaring image. dyld searches these entries
	// in load-command order before trying the importing ancestors' entries.
	var paths []string
	for _, load := range image.Loads {
		if rpath, ok := load.(*macho.Rpath); ok {
			dir := b.expandPath(rpath.Path, source)
			if filepath.IsAbs(dir) {
				paths = append(paths, dir)
			}
		}
	}
	return &imageImports{libraries: libraries, runPaths: append(paths, inherited...), cpu: image.Cpu}, nil
}

func (b *bundleWriter) expandPath(path, source string) string {
	prefix, suffix, _ := strings.Cut(path, "/")
	switch prefix {
	case "@loader_path":
		return filepath.Join(filepath.Dir(source), suffix)
	case "@executable_path":
		return filepath.Join(b.executableDir, suffix)
	default:
		return path
	}
}

func (imports *imageImports) findDylib(suffix string) (string, error) {
	for _, dir := range imports.runPaths {
		path := filepath.Join(dir, suffix)
		image, err := macho.Open(path)
		if err != nil {
			continue
		}
		matches := image.Type == macho.TypeDylib && image.Cpu == imports.cpu
		image.Close()
		if matches {
			return path, nil
		}
	}
	return "", fmt.Errorf("no matching dylib in run paths %q", imports.runPaths)
}
