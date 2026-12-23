package main

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/gabriel-vasile/mimetype"
)

const usage = "usage: unpaxer-bridge detect [flags] INPUT | plan [flags] INPUT | unpack [flags] INPUT"

func main() {
	if err := run(os.Args[1:]); err != nil && !errors.Is(err, flag.ErrHelp) {
		fmt.Fprintln(os.Stderr, "unpaxer-bridge:", err)
		os.Exit(1)
	}
}

type nativeOptions struct {
	stego   bool
	binwalk bool
}

func run(args []string) error {
	if len(args) == 1 && (args[0] == "-h" || args[0] == "--help") {
		fmt.Fprintln(os.Stdout, usage)
		return nil
	}
	if len(args) == 0 || (args[0] != "detect" && args[0] != "plan" && args[0] != "unpack") {
		return errors.New(usage)
	}

	action := args[0]
	flags := flag.NewFlagSet(action, flag.ContinueOnError)
	timeout := flags.Duration("timeout", 60*time.Second, "backend time limit")
	var backend, output, engine string
	var maxBytes uint64
	var scan nativeOptions
	if action == "detect" {
		flags.StringVar(&backend, "backend", "mimetype", "detector: mimetype or file")
	} else {
		flags.StringVar(&engine, "engine", "unpaxer", "path or command name of the native unpacker")
		flags.Uint64Var(&maxBytes, "max-output-bytes", 1<<30, "maximum output bytes")
		flags.BoolVar(&scan.stego, "stego", false, "enable image and PCM sample analysis in the native engine")
		flags.BoolVar(&scan.binwalk, "binwalk", false, "include Binwalk 3 signature observations")
	}
	if action == "unpack" {
		flags.StringVar(&backend, "backend", "native", "unpacker: auto, native, 7z, or zstd")
		flags.StringVar(&output, "output", "", "new directory for artifacts")
	}
	if err := flags.Parse(args[1:]); err != nil {
		return err
	}
	if flags.NArg() != 1 || *timeout <= 0 {
		return errors.New("provide one input file and a positive timeout")
	}
	input, err := filepath.Abs(flags.Arg(0))
	if err != nil {
		return err
	}
	info, err := os.Stat(input)
	if err != nil {
		return err
	}
	if !info.Mode().IsRegular() {
		return errors.New("input must be a regular file")
	}

	ctx, cancel := context.WithTimeout(context.Background(), *timeout)
	defer cancel()
	switch action {
	case "detect":
		return detect(ctx, backend, input)
	case "plan":
		plan, err := planExtraction(ctx, engine, input, maxBytes, scan)
		if err != nil {
			return err
		}
		return json.NewEncoder(os.Stdout).Encode(plan)
	}
	if output == "" {
		return errors.New("unpack requires -output")
	}
	if backend != "auto" {
		if scan.binwalk && backend != "native" {
			return errors.New("-binwalk requires the native or auto backend")
		}
		return unpack(ctx, backend, engine, input, output, maxBytes, scan)
	}
	if _, err := os.Lstat(output); err == nil {
		return fmt.Errorf("output directory already exists: %s", output)
	} else if !errors.Is(err, os.ErrNotExist) {
		return err
	}
	plan, err := planExtraction(ctx, engine, input, maxBytes, scan)
	if err != nil {
		return err
	}
	if len(plan.Steps) == 0 {
		return errors.New("no extraction route found; run plan to inspect probe results")
	}
	if err := unpack(ctx, plan.Steps[0].Backend, engine, input, output, maxBytes, scan); err != nil {
		return err
	}
	return writeRecipe(output, plan)
}

func nativeCommand(ctx context.Context, engine, input, output string, maxBytes uint64, scan nativeOptions) *exec.Cmd {
	args := []string{input, "--output", output, "--json", "--max-output-bytes", strconv.FormatUint(maxBytes, 10)}
	if scan.stego {
		args = append(args, "--stego")
	}
	if scan.binwalk {
		args = append(args, "--binwalk")
	}
	return exec.CommandContext(ctx, engine, args...)
}

func unpack(ctx context.Context, backend, engine, input, output string, maxBytes uint64, scan nativeOptions) error {
	switch backend {
	case "native":
		cmd := nativeCommand(ctx, engine, input, output, maxBytes, scan)
		cmd.Stdout = os.Stdout
		cmd.Stderr = os.Stderr
		return backendError(ctx, "native", cmd.Run())
	case "7z":
		return unpackSevenZip(ctx, input, output, maxBytes)
	case "zstd":
		return unpackZstd(ctx, input, output, maxBytes)
	default:
		return fmt.Errorf("unknown unpack backend %q", backend)
	}
}

func detect(ctx context.Context, backend, input string) error {
	var kind string
	switch backend {
	case "mimetype":
		result, err := mimetype.DetectFile(input)
		if err != nil {
			return backendError(ctx, backend, err)
		}
		kind = result.String()
	case "file":
		cmd := exec.CommandContext(ctx, "file", "--brief", "--mime-type", "--", input)
		cmd.Stderr = os.Stderr
		result, err := cmd.Output()
		if err != nil {
			return backendError(ctx, backend, err)
		}
		kind = strings.TrimSpace(string(result))
	default:
		return fmt.Errorf("unknown detector %q", backend)
	}
	if err := ctx.Err(); err != nil {
		return err
	}
	return json.NewEncoder(os.Stdout).Encode(struct {
		Backend  string `json:"backend"`
		MIMEType string `json:"mime_type"`
	}{backend, kind})
}

func zstdCommand(ctx context.Context, input string) *exec.Cmd {
	return exec.CommandContext(ctx, "zstd", "--decompress", "--stdout", "--quiet",
		"-M128MB", "--", input)
}

func unpackZstd(ctx context.Context, input, directory string, maxBytes uint64) error {
	if err := os.Mkdir(directory, 0700); err != nil {
		return err
	}
	published := false
	defer func() {
		if !published {
			os.Remove(directory)
		}
	}()

	temp, err := os.CreateTemp(directory, ".decoding-*")
	if err != nil {
		return err
	}
	defer os.Remove(temp.Name())
	defer temp.Close()

	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	writer := outputLimit{target: temp, remaining: maxBytes, cancel: cancel}
	cmd := zstdCommand(ctx, input)
	cmd.Stdout = &writer
	cmd.Stderr = os.Stderr
	err = cmd.Run()
	if writer.exceeded {
		return fmt.Errorf("zstd output exceeded %d bytes", maxBytes)
	}
	if err != nil {
		return backendError(ctx, "zstd", err)
	}
	if err := temp.Close(); err != nil {
		return err
	}
	const artifact = "000001.bin"
	if err := os.Rename(temp.Name(), filepath.Join(directory, artifact)); err != nil {
		return err
	}
	published = true
	return json.NewEncoder(os.Stdout).Encode(struct {
		Backend string `json:"backend"`
		Path    string `json:"path"`
		Size    uint64 `json:"size"`
	}{"zstd", artifact, maxBytes - writer.remaining})
}

func backendError(ctx context.Context, backend string, err error) error {
	if err == nil {
		return nil
	}
	if ctx.Err() != nil {
		err = ctx.Err()
	}
	return fmt.Errorf("%s: %w", backend, err)
}

type outputLimit struct {
	target    io.Writer
	remaining uint64
	cancel    context.CancelFunc
	exceeded  bool
}

func (limit *outputLimit) Write(data []byte) (int, error) {
	if uint64(len(data)) > limit.remaining {
		limit.exceeded = true
		limit.cancel()
		return 0, errors.New("output limit exceeded")
	}
	n, err := limit.target.Write(data)
	limit.remaining -= uint64(n)
	return n, err
}
