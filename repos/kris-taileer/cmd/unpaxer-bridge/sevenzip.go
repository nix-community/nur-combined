package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"hash/crc32"
	"io"
	"os"
	"path/filepath"

	"github.com/bodgit/sevenzip"
)

const maxArchiveOutputs = 1024

type archiveArtifact struct {
	member *sevenzip.File
	Name   string `json:"name"`
	Path   string `json:"path"`
	Size   uint64 `json:"size"`
}

func readSevenZip(ctx context.Context, source *os.File) (*sevenzip.Reader, error) {
	info, err := source.Stat()
	if err != nil {
		return nil, err
	}
	return sevenzip.NewReader(archiveInput{ctx, source}, info.Size())
}

func unpackSevenZip(ctx context.Context, input, directory string, maxBytes uint64) error {
	source, err := os.Open(input)
	if err != nil {
		return err
	}
	defer source.Close()
	archive, err := readSevenZip(ctx, source)
	if err != nil {
		return backendError(ctx, "7z", err)
	}

	artifacts, err := archiveArtifacts(ctx, archive, maxBytes)
	if err != nil {
		return err
	}

	if err := os.Mkdir(directory, 0700); err != nil {
		return err
	}
	written := 0
	success := false
	defer func() {
		if !success {
			for _, artifact := range artifacts[:written] {
				os.Remove(filepath.Join(directory, artifact.Path))
			}
			os.Remove(directory)
		}
	}()

	for _, artifact := range artifacts {
		if err := ctx.Err(); err != nil {
			return err
		}
		if err := extractSevenZipMember(ctx, artifact.member, directory, artifact.Path); err != nil {
			return fmt.Errorf("7z member %q: %w", artifact.Name, err)
		}
		written++
	}
	success = true
	return json.NewEncoder(os.Stdout).Encode(struct {
		Backend   string            `json:"backend"`
		Artifacts []archiveArtifact `json:"artifacts"`
	}{"7z", artifacts})
}

func archiveArtifacts(ctx context.Context, archive *sevenzip.Reader, maxBytes uint64) ([]archiveArtifact, error) {
	artifacts := make([]archiveArtifact, 0)
	var total uint64
	for _, member := range archive.File {
		if err := ctx.Err(); err != nil {
			return nil, err
		}
		if !member.Mode().IsRegular() {
			continue
		}
		if len(artifacts) == maxArchiveOutputs {
			return nil, fmt.Errorf("7z archive exceeds %d output files", maxArchiveOutputs)
		}
		if member.UncompressedSize > maxBytes-total || member.UncompressedSize > 1<<63-1 {
			return nil, fmt.Errorf("7z archive exceeds %d output bytes", maxBytes)
		}
		total += member.UncompressedSize
		artifacts = append(artifacts, archiveArtifact{
			member: member,
			Name:   member.Name,
			Path:   fmt.Sprintf("%06d.bin", len(artifacts)+1),
			Size:   member.UncompressedSize,
		})
	}

	return artifacts, nil
}

func extractSevenZipMember(ctx context.Context, member *sevenzip.File, directory, path string) error {
	reader, err := member.Open()
	if err != nil {
		return err
	}
	temp, err := os.CreateTemp(directory, ".decoding-*")
	if err != nil {
		reader.Close()
		return err
	}
	defer os.Remove(temp.Name())

	hash := crc32.NewIEEE()
	size, copyErr := io.Copy(io.MultiWriter(temp, hash), archiveMember{ctx, reader})
	if err := errors.Join(copyErr, reader.Close(), temp.Close()); err != nil {
		return err
	}
	if uint64(size) != member.UncompressedSize {
		return errors.New("decoded size differs from archive header")
	}
	// The upstream reader exposes zero for an absent member CRC.
	if member.CRC32 != 0 && member.CRC32 != hash.Sum32() {
		return errors.New("member CRC32 mismatch")
	}
	if err := ctx.Err(); err != nil {
		return err
	}
	return os.Rename(temp.Name(), filepath.Join(directory, path))
}

type archiveInput struct {
	ctx context.Context
	io.ReaderAt
}

func (source archiveInput) ReadAt(data []byte, offset int64) (int, error) {
	if err := source.ctx.Err(); err != nil {
		return 0, err
	}
	return source.ReaderAt.ReadAt(data, offset)
}

type archiveMember struct {
	ctx context.Context
	io.Reader
}

func (member archiveMember) Read(data []byte) (int, error) {
	if err := member.ctx.Err(); err != nil {
		return 0, err
	}
	return member.Reader.Read(data)
}
