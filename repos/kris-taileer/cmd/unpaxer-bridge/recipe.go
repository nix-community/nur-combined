package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"

	"github.com/gabriel-vasile/mimetype"
)

type recipe struct {
	SchemaVersion   int               `json:"schema_version"`
	Binwalk         bool              `json:"binwalk,omitempty"`
	BinwalkFindings []json.RawMessage `json:"binwalk_findings,omitempty"`
	Stego           bool              `json:"stego,omitempty"`
	Observations    []prediction      `json:"observations"`
	Steps           []recipeStep      `json:"steps"`
}

type prediction struct {
	Tool   string `json:"tool"`
	Status string `json:"status"`
	Detail string `json:"detail"`
}

type recipeStep struct {
	Operation string            `json:"operation"`
	Backend   string            `json:"backend"`
	Reason    string            `json:"reason"`
	Layers    []json.RawMessage `json:"layers,omitempty"`
}

func planExtraction(ctx context.Context, engine, input string, maxBytes uint64, scan nativeOptions) (recipe, error) {
	plan := recipe{SchemaVersion: 1, Stego: scan.stego, Binwalk: scan.binwalk, Steps: make([]recipeStep, 0, 1)}
	format, err := mimetype.DetectFile(input)
	mime := ""
	if err != nil {
		plan.Observations = append(plan.Observations, prediction{"mimetype", "error", err.Error()})
	} else {
		mime = format.String()
		plan.Observations = append(plan.Observations, prediction{"mimetype", "hint", mime})
	}

	archive := predictSevenZip(ctx, input, maxBytes)
	plan.Observations = append(plan.Observations, archive)

	stream := prediction{"zstd", "skipped", "MIME probe did not suggest a Zstandard stream"}
	if mime == "application/zstd" {
		probeCtx, cancel := context.WithCancel(ctx)
		defer cancel()
		sink := outputLimit{target: io.Discard, remaining: maxBytes, cancel: cancel}
		probe := zstdCommand(probeCtx, input)
		probe.Stdout = &sink
		err := probe.Run()
		switch {
		case sink.exceeded:
			stream = prediction{"zstd", "limited", fmt.Sprintf("decoded output exceeds %d bytes", maxBytes)}
		case err != nil:
			stream = prediction{"zstd", "unconfirmed", err.Error()}
		default:
			stream = prediction{"zstd", "verified", "stream decoded successfully within the output budget"}
		}
	}
	plan.Observations = append(plan.Observations, stream)

	layers, native := predictNative(ctx, engine, input, maxBytes, scan, &plan.BinwalkFindings)
	plan.Observations = append(plan.Observations, native)
	if err := ctx.Err(); err != nil {
		return recipe{}, err
	}

	switch {
	case archive.Status == "matched":
		plan.Steps = append(plan.Steps, recipeStep{
			Operation: "extract-archive", Backend: "7z", Reason: archive.Detail,
		})
	case stream.Status == "verified":
		plan.Steps = append(plan.Steps, recipeStep{
			Operation: "decompress", Backend: "zstd", Reason: stream.Detail,
		})
	case native.Status == "verified" || native.Status == "heuristic":
		plan.Steps = append(plan.Steps, recipeStep{
			Operation: "extract-recursively", Backend: "native", Reason: native.Detail, Layers: layers,
		})
	}
	return plan, nil
}

func predictSevenZip(ctx context.Context, input string, maxBytes uint64) prediction {
	source, err := os.Open(input)
	if err != nil {
		return prediction{"sevenzip", "error", err.Error()}
	}
	defer source.Close()
	archive, err := readSevenZip(ctx, source)
	if err != nil {
		return prediction{"sevenzip", "unconfirmed", err.Error()}
	}
	artifacts, err := archiveArtifacts(ctx, archive, maxBytes)
	if err != nil {
		return prediction{"sevenzip", "limited", err.Error()}
	}
	return prediction{"sevenzip", "matched", fmt.Sprintf("archive header validated with %d regular members", len(artifacts))}
}

func predictNative(ctx context.Context, engine, input string, maxBytes uint64, scan nativeOptions, binwalk *[]json.RawMessage) ([]json.RawMessage, prediction) {
	scratch, err := os.MkdirTemp("", "unpaxer-plan-*")
	if err != nil {
		return nil, prediction{"native", "error", err.Error()}
	}
	defer os.RemoveAll(scratch)
	output := filepath.Join(scratch, "probe")
	if err := nativeCommand(ctx, engine, input, output, maxBytes, scan).Run(); err != nil {
		return nil, prediction{"native", "error", err.Error()}
	}
	report, err := os.Open(filepath.Join(output, "report.json"))
	if err != nil {
		return nil, prediction{"native", "error", err.Error()}
	}
	defer report.Close()
	var result struct {
		Findings []json.RawMessage `json:"findings"`
	}
	if err := json.NewDecoder(report).Decode(&result); err != nil {
		return nil, prediction{"native", "error", err.Error()}
	}
	var layers []json.RawMessage
	verified := 0
	for _, raw := range result.Findings {
		var finding struct {
			Format string `json:"format"`
			Status string `json:"status"`
			Output *int   `json:"output"`
		}
		if err := json.Unmarshal(raw, &finding); err != nil {
			return nil, prediction{"native", "error", err.Error()}
		}
		if scan.binwalk && finding.Format == "binwalk" {
			*binwalk = append(*binwalk, raw)
		}
		if finding.Output == nil {
			continue
		}
		if finding.Status == "complete" {
			verified++
		}
		if finding.Status == "complete" || (scan.stego && finding.Status == "heuristic") {
			layers = append(layers, raw)
		}
	}
	if len(layers) == 0 {
		return nil, prediction{"native", "unconfirmed", "no extraction produced a verified artifact"}
	}
	if verified == 0 {
		return layers, prediction{"native", "heuristic", fmt.Sprintf("%d candidate findings require review", len(layers))}
	}
	return layers, prediction{"native", "verified", fmt.Sprintf("%d verified extraction findings, %d candidates", verified, len(layers)-verified)}
}

func writeRecipe(output string, plan recipe) error {
	file, err := os.OpenFile(filepath.Join(output, "recipe.json"), os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0600)
	if err != nil {
		return err
	}
	encoder := json.NewEncoder(file)
	encoder.SetIndent("", "  ")
	return errors.Join(encoder.Encode(plan), file.Close())
}
