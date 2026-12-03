package main

import (
	"crypto/sha1"
	"encoding/hex"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"syscall"
	"time"
)

// wait attempts and interval before the SPIRE server must answer. Variables so
// tests do not have to wait a real 30 seconds.
var (
	healthAttempts = 30
	healthInterval = time.Second
)

// registration is one declared entry: the identity a process must receive and
// the attributes that prove which process it is.
type registration struct {
	ParentID  string   `json:"parentID"`
	SpiffeID  string   `json:"spiffeID"`
	Selectors []string `json:"selectors"`
}

// manifest is the declarative set produced by mod/realm.nix: node -> entry name.
type manifest map[string]map[string]registration

type plannedRegistration struct {
	id, node, name string
	registration
}

// spireRegisterCommand reconciles the SPIRE server with the declared entries.
// The state file tracks IDs for replay across interrupted runs. Only IDs in
// that file are eligible for pruning.
func spireRegisterCommand(args []string) error {
	flags := flag.NewFlagSet("spire-register", flag.ContinueOnError)
	server := flags.String("spire-server", "", "Path to the spire-server binary")
	socket := flags.String("socket", "", "SPIRE server admin API socket")
	manifestPath := flags.String("manifest", "", "JSON manifest of declared entries")
	statePath := flags.String("state", "", "JSON file tracking managed entry IDs")
	if err := flags.Parse(args); err != nil {
		return err
	}
	if err := requireFlags(map[string]string{
		"spire-server": *server,
		"socket":       *socket,
		"manifest":     *manifestPath,
		"state":        *statePath,
	}); err != nil {
		return err
	}

	reconciler := &spireReconciler{server: *server, socket: *socket}
	return reconciler.reconcile(*manifestPath, *statePath)
}

type spireReconciler struct {
	server string
	socket string
}

// wait blocks until the server answers its health check. The unit starts with
// the server, so an immediate first attempt would always fail.
func (r *spireReconciler) wait() error {
	var last error
	for attempt := 0; attempt < healthAttempts; attempt++ {
		_, last = r.execute("healthcheck", "-socketPath", r.socket)
		if last == nil {
			return nil
		}
		time.Sleep(healthInterval)
	}
	return fmt.Errorf("SPIRE server did not become healthy: %w", last)
}

// reconcile validates both inputs, prunes stale entries, updates existing
// entries, and creates new entries after those steps succeed.
func (r *spireReconciler) reconcile(manifestPath, statePath string) error {
	desired, err := readManifest(manifestPath)
	if err != nil {
		return err
	}

	// Lock the state directory across reads, SPIRE calls, and atomic replacement.
	directory, err := os.Open(filepath.Dir(statePath))
	if err != nil {
		return fmt.Errorf("open registration state directory: %w", err)
	}
	defer directory.Close()
	if err := syscall.Flock(int(directory.Fd()), syscall.LOCK_EX); err != nil {
		return fmt.Errorf("lock registration state directory: %w", err)
	}
	previous, err := readState(statePath)
	if err != nil {
		return err
	}
	if err := r.wait(); err != nil {
		return err
	}

	keep := make(map[string]bool, len(desired))
	for _, entry := range desired {
		keep[entry.id] = true
	}

	tracked := make(map[string]bool, len(previous))
	remaining := make([]string, 0, len(previous))
	var revokeErrors []error
	for _, id := range previous {
		if _, seen := tracked[id]; seen {
			continue
		}
		tracked[id] = false
		if !keep[id] {
			err := r.revoke(id)
			if err == nil {
				continue
			}
			revokeErrors = append(revokeErrors, fmt.Errorf("delete stale entry %s: %w", id, err))
		}
		tracked[id] = true
		remaining = append(remaining, id)
	}
	if err := writeState(directory, statePath, remaining); err != nil {
		revokeErrors = append(revokeErrors, err)
	}
	if err := errors.Join(revokeErrors...); err != nil {
		return err
	}

	applyTracked := func(verb string, entry plannedRegistration) error {
		if !tracked[entry.id] {
			// Record the ID before a CLI call can commit a grant. A failed call
			// may have reached the server, so keep its ID for replay as well.
			withEntry := append(remaining, entry.id)
			if err := writeState(directory, statePath, withEntry); err != nil {
				return fmt.Errorf("track entry %s (%s/%s): %w", entry.id, entry.node, entry.name, err)
			}
			remaining = withEntry
		}
		return r.apply(verb, entry)
	}

	// An update may narrow selectors or change the parent. Attempt all
	// existing updates before a new creation can fail and interrupt the run.
	var creates []plannedRegistration
	var updateErrors []error
	for _, entry := range desired {
		verb, err := r.entryVerb(entry.id)
		switch {
		case err != nil:
			updateErrors = append(updateErrors, err)
		case verb == "create":
			creates = append(creates, entry)
		default:
			if err := applyTracked(verb, entry); err != nil {
				updateErrors = append(updateErrors, err)
			}
		}
	}
	if err := errors.Join(updateErrors...); err != nil {
		return err
	}
	for _, entry := range creates {
		if err := applyTracked("create", entry); err != nil {
			return err
		}
	}
	return nil
}

func (r *spireReconciler) revoke(id string) error {
	output, err := r.execute("entry", "delete", "-socketPath", r.socket, "-entryID", id, "-output", "json")
	if err != nil {
		return err
	}

	// SPIRE's JSON printer exits successfully for per-entry failures. Inspect
	// the single result from BatchDeleteEntry to confirm deletion or absence.
	var response struct {
		Results []struct {
			ID     string `json:"id"`
			Status struct {
				Code    *int   `json:"code"`
				Message string `json:"message"`
			} `json:"status"`
		} `json:"results"`
	}
	if err := json.Unmarshal([]byte(output), &response); err != nil {
		return fmt.Errorf("parse SPIRE delete response: %w", err)
	}
	if len(response.Results) != 1 || response.Results[0].ID != id || response.Results[0].Status.Code == nil {
		return fmt.Errorf("unexpected SPIRE delete response: %s", output)
	}
	status := response.Results[0].Status
	const grpcOK, grpcNotFound = 0, 5
	switch *status.Code {
	case grpcOK:
		fmt.Fprintf(os.Stderr, "realm-helper spire-register: deleted %s\n", id)
	case grpcNotFound:
		fmt.Fprintf(os.Stderr, "realm-helper spire-register: already absent %s\n", id)
	default:
		return fmt.Errorf("SPIRE delete status %d: %s", *status.Code, status.Message)
	}
	return nil
}

func (r *spireReconciler) entryVerb(id string) (string, error) {
	output, err := r.execute("entry", "show", "-socketPath", r.socket, "-entryID", id)
	if err == nil {
		return "update", nil
	}
	// SPIRE reports the GetEntry RPC error on stderr. Match the exit status
	// and entry-specific error exactly.
	var exit *exec.ExitError
	notFound := fmt.Sprintf("Error: error fetching entry ID %s: rpc error: code = NotFound desc = entry not found", id)
	if errors.As(err, &exit) && exit.ExitCode() == 1 && output == notFound {
		return "create", nil
	}
	return "", fmt.Errorf("show entry %s: %w", id, err)
}

func (r *spireReconciler) apply(verb string, entry plannedRegistration) error {
	args := []string{
		"entry", verb,
		"-socketPath", r.socket,
		"-entryID", entry.id,
		"-parentID", entry.ParentID,
		"-spiffeID", entry.SpiffeID,
		"-x509SVIDTTL", "3600",
	}
	for _, selector := range entry.Selectors {
		args = append(args, "-selector", selector)
	}
	if _, err := r.execute(args...); err != nil {
		return fmt.Errorf("%s entry %s (%s/%s): %w", verb, entry.id, entry.node, entry.name, err)
	}
	fmt.Fprintf(os.Stderr, "realm-helper spire-register: %s %s %s (%s/%s)\n", verb, entry.id, entry.SpiffeID, entry.node, entry.name)
	return nil
}

// execute runs the server CLI and retains its output for status checks and errors.
func (r *spireReconciler) execute(args ...string) (string, error) {
	output, err := exec.Command(r.server, args...).CombinedOutput()
	message := strings.TrimSpace(string(output))
	if err != nil && message != "" {
		err = fmt.Errorf("%w: %s", err, message)
	}
	return message, err
}

// spireEntryID derives the entry ID from the manifest key.
//
// The namespace and name string are unchanged from the Python implementation
// this replaced, so existing entries keep their IDs and a deployment does not
// create a second set of registrations.
func spireEntryID(node, name string) string {
	namespace, err := hex.DecodeString("6ba7b8119dad11d180b400c04fd430c8")
	if err != nil {
		panic(err)
	}
	digest := sha1.New()
	digest.Write(namespace)
	digest.Write([]byte("nyaw-realm:" + node + ":" + name))
	sum := digest.Sum(nil)

	var id [16]byte
	copy(id[:], sum[:16])
	id[6] = id[6]&0x0f | 0x50 // RFC 4122 version 5, name based
	id[8] = id[8]&0x3f | 0x80 // RFC 4122 variant
	return fmt.Sprintf("%x-%x-%x-%x-%x", id[0:4], id[4:6], id[6:8], id[8:10], id[10:16])
}

func readManifest(manifestPath string) ([]plannedRegistration, error) {
	raw, err := os.ReadFile(manifestPath)
	if err != nil {
		return nil, fmt.Errorf("read manifest: %w", err)
	}
	var declared manifest
	if err := json.Unmarshal(raw, &declared); err != nil {
		return nil, fmt.Errorf("parse manifest %s: %w", manifestPath, err)
	}
	if declared == nil {
		return nil, fmt.Errorf("manifest %s must be a JSON object", manifestPath)
	}

	var plan []plannedRegistration
	seen := make(map[string]plannedRegistration)
	for _, node := range sortedKeys(declared) {
		entries := declared[node]
		if entries == nil {
			return nil, fmt.Errorf("%s: entries must be a JSON object", node)
		}
		for _, name := range sortedKeys(entries) {
			entry := plannedRegistration{spireEntryID(node, name), node, name, entries[name]}
			if err := entry.validate(); err != nil {
				return nil, fmt.Errorf("%s/%s: %w", node, name, err)
			}
			if other, ok := seen[entry.id]; ok {
				return nil, fmt.Errorf("%s/%s and %s/%s use the same SPIRE entry ID %s", other.node, other.name, node, name, entry.id)
			}
			seen[entry.id] = entry
			plan = append(plan, entry)
		}
	}
	return plan, nil
}

// Parent and workload SPIFFE IDs both require a non-empty path.
var registrationIDPattern = regexp.MustCompile(`^spiffe://([a-z0-9._-]+)((?:/[a-zA-Z0-9._-]+)+)$`)

func (entry registration) validate() error {
	parent := registrationIDPattern.FindStringSubmatch(entry.ParentID)
	if parent == nil || path.Clean(parent[2]) != parent[2] {
		return fmt.Errorf("invalid parentID %q", entry.ParentID)
	}
	workload := registrationIDPattern.FindStringSubmatch(entry.SpiffeID)
	if workload == nil || path.Clean(workload[2]) != workload[2] {
		return fmt.Errorf("invalid spiffeID %q", entry.SpiffeID)
	}
	if workload[1] != parent[1] {
		return errors.New("parentID and spiffeID must have the same trust domain")
	}
	if workload[2] == "/spire" || strings.HasPrefix(workload[2], "/spire/") {
		return fmt.Errorf("spiffeID %q uses the SPIRE reserved path", entry.SpiffeID)
	}
	if len(entry.Selectors) == 0 {
		return errors.New("at least one selector is required")
	}
	for _, selector := range entry.Selectors {
		kind, value, _ := strings.Cut(selector, ":")
		if kind == "" || value == "" || strings.ContainsRune(selector, 0) {
			return fmt.Errorf("invalid selector %q: expected type:value", selector)
		}
	}
	return nil
}

func readState(path string) ([]string, error) {
	raw, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("read state: %w", err)
	}
	var ids []string
	if err := json.Unmarshal(raw, &ids); err != nil {
		return nil, fmt.Errorf("parse state %s: %w", path, err)
	}
	if ids == nil {
		return nil, fmt.Errorf("state %s must be a JSON array", path)
	}
	for i, id := range ids {
		if strings.TrimSpace(id) == "" || strings.ContainsRune(id, 0) {
			return nil, fmt.Errorf("state %s has an invalid entry ID at index %d", path, i)
		}
	}
	return ids, nil
}

// writeState makes the replacement durable before the caller issues a grant.
func writeState(directory *os.File, statePath string, ids []string) error {
	temporary, err := os.CreateTemp(directory.Name(), filepath.Base(statePath)+".*.tmp")
	if err != nil {
		return fmt.Errorf("create registration state: %w", err)
	}
	defer os.Remove(temporary.Name())
	defer temporary.Close()
	if err := json.NewEncoder(temporary).Encode(ids); err != nil {
		return fmt.Errorf("write registration state: %w", err)
	}
	if err := temporary.Sync(); err != nil {
		return fmt.Errorf("sync registration state: %w", err)
	}
	if err := temporary.Close(); err != nil {
		return fmt.Errorf("close registration state: %w", err)
	}
	if err := os.Rename(temporary.Name(), statePath); err != nil {
		return fmt.Errorf("replace registration state: %w", err)
	}
	if err := directory.Sync(); err != nil {
		return fmt.Errorf("sync registration state directory: %w", err)
	}
	return nil
}

func sortedKeys[K string, V any](values map[K]V) []K {
	keys := make([]K, 0, len(values))
	for key := range values {
		keys = append(keys, key)
	}
	sort.Slice(keys, func(i, j int) bool { return keys[i] < keys[j] })
	return keys
}
