package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

// fakeServer models the SPIRE 1.15.3 CLI responses and keeps its entries on disk.
// A file named <verb>.<id> supplies a shell fragment to run before that call.
func fakeServer(t *testing.T, existing []string, healthy bool) (serverPath, logPath string) {
	t.Helper()
	directory := t.TempDir()
	serverPath = filepath.Join(directory, "spire-server")
	logPath = filepath.Join(directory, "calls.log")

	existingFile := filepath.Join(directory, "existing")
	if err := os.WriteFile(existingFile, []byte(strings.Join(existing, "\n")+"\n"), 0o644); err != nil {
		t.Fatalf("write existing: %v", err)
	}

	health := "exit 0"
	if !healthy {
		health = "exit 1"
	}
	script := `#!/bin/sh
set -eu
directory=${0%/*}
existing=$directory/existing
printf '%s\n' "$*" >> "$directory/calls.log"
if [ "$1" = healthcheck ]; then ` + health + `; fi
verb=$2
id=
output=
shift 2
while [ $# -gt 1 ]; do
  case "$1" in
    -entryID) id=$2 ;;
    -output) output=$2 ;;
  esac
  shift 2
done
[ -n "$id" ]
if [ -f "$directory/$verb.$id" ]; then . "$directory/$verb.$id"; fi
case "$verb" in
  show)
    if grep -Fxq -- "$id" "$existing"; then exit 0; fi
    printf 'Error: error fetching entry ID %s: rpc error: code = NotFound desc = entry not found\n' "$id" >&2
    exit 1
    ;;
  delete)
    [ "$output" = json ]
    if grep -Fxq -- "$id" "$existing"; then
      grep -Fxv -- "$id" "$existing" > "$existing.tmp" || [ "$?" -eq 1 ]
      mv "$existing.tmp" "$existing"
      printf '{"results":[{"id":"%s","status":{"code":0,"message":"OK"}}]}\n' "$id"
    else
      printf '{"results":[{"id":"%s","status":{"code":5,"message":"entry not found"}}]}\n' "$id"
    fi
    ;;
  create)
    if grep -Fxq -- "$id" "$existing"; then exit 1; fi
    printf '%s\n' "$id" >> "$existing"
    ;;
  update) grep -Fxq -- "$id" "$existing" ;;
  *) exit 2 ;;
esac
`
	if err := os.WriteFile(serverPath, []byte(script), 0o755); err != nil {
		t.Fatalf("write fake server: %v", err)
	}
	return serverPath, logPath
}

func calls(t *testing.T, logPath string) []string {
	t.Helper()
	raw, err := os.ReadFile(logPath)
	if os.IsNotExist(err) {
		return nil
	}
	if err != nil {
		t.Fatalf("read calls: %v", err)
	}
	return strings.Split(strings.TrimSpace(string(raw)), "\n")
}

func TestSpireEntryIDIsStable(t *testing.T) {
	// These values were produced by the Python implementation this replaced
	// (uuid.uuid5(NAMESPACE_URL, "nyaw-realm:<node>:<name>")). Matching them is
	// what keeps existing registrations from being recreated on deployment.
	cases := map[[2]string]string{
		{"eihort", "realm-egress-loki-s3"}:       "5c19bb69-5b52-5298-b1d5-e50bd94a2c94",
		{"abhoth", "realm-ingress-http"}:         "66331c22-22b5-52c2-b0c0-1188aae08528",
		{"eihort", "realm-helper-observability"}: "a970f0bd-4d2c-543a-98a1-4474395a92a1",
	}
	for key, want := range cases {
		if got := spireEntryID(key[0], key[1]); got != want {
			t.Errorf("spireEntryID(%q, %q) = %s, want %s", key[0], key[1], got, want)
		}
	}
}

func TestReconcileCreatesUpdatesAndPrunesOnlyItsOwnEntries(t *testing.T) {
	existingID := spireEntryID("node-a", "realm-egress-a")
	staleID := "11111111-2222-4333-8444-555555555555"
	handAddedID := "66666666-7777-4888-8999-aaaaaaaaaaaa"
	server, logPath := fakeServer(t, []string{existingID, staleID, handAddedID}, true)

	directory := t.TempDir()
	manifestPath := filepath.Join(directory, "registrations.json")
	statePath := filepath.Join(directory, "entries.json")

	declared := manifest{
		"node-a": {
			"realm-egress-a": {
				ParentID:  "spiffe://nyaw.xyz/agent/node-a",
				SpiffeID:  "spiffe://nyaw.xyz/service/a",
				Selectors: []string{"systemd:id:realm-egress-a.service", "unix:user:realm-a"},
			},
			"realm-egress-b": {
				ParentID:  "spiffe://nyaw.xyz/agent/node-a",
				SpiffeID:  "spiffe://nyaw.xyz/service/b",
				Selectors: []string{"systemd:id:realm-egress-b.service", "unix:user:realm-b"},
			},
		},
	}
	writeJSONFixture(t, manifestPath, declared)
	// The existing declarative UUID should be adopted even when only the
	// stale registration is present in the tracking file.
	writeJSONFixture(t, statePath, []string{staleID})

	reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
	if err := reconciler.reconcile(manifestPath, statePath); err != nil {
		t.Fatalf("reconcile: %v", err)
	}

	log := calls(t, logPath)
	joined := strings.Join(log, "\n")
	if !strings.Contains(joined, "entry update -socketPath /run/spire.sock -entryID "+existingID) {
		t.Errorf("existing entry was not updated:\n%s", joined)
	}
	if !strings.Contains(joined, "entry create -socketPath /run/spire.sock -entryID "+spireEntryID("node-a", "realm-egress-b")) {
		t.Errorf("new entry was not created:\n%s", joined)
	}
	if !strings.Contains(joined, "-selector systemd:id:realm-egress-b.service -selector unix:user:realm-b") {
		t.Errorf("selectors were not passed through:\n%s", joined)
	}
	if len(log) < 2 || log[1] != "entry delete -socketPath /run/spire.sock -entryID "+staleID+" -output json" {
		t.Errorf("stale entry was not deleted before lookup and grants:\n%s", joined)
	}
	deletes := 0
	for _, call := range log {
		if strings.HasPrefix(call, "entry delete ") {
			deletes++
		}
	}
	if deletes != 1 {
		t.Errorf("expected exactly one delete, got %d:\n%s", deletes, joined)
	}
	if strings.Contains(joined, handAddedID) {
		t.Errorf("an entry outside the managed set was touched:\n%s", joined)
	}

	assertTracked(t, statePath, []string{existingID, spireEntryID("node-a", "realm-egress-b")})
}

func writeJSONFixture(t *testing.T, path string, value any) {
	t.Helper()
	raw, err := json.Marshal(value)
	if err != nil {
		t.Fatalf("marshal %s: %v", path, err)
	}
	if err := os.WriteFile(path, raw, 0o600); err != nil {
		t.Fatalf("write %s: %v", path, err)
	}
}

func assertTracked(t *testing.T, statePath string, want []string) {
	t.Helper()
	got, err := readState(statePath)
	if err != nil || got == nil || !slices.Equal(got, want) {
		t.Fatalf("state holds %v, want %v (read error: %v)", got, want, err)
	}
}

func testRegistration(name string) registration {
	return registration{
		ParentID:  "spiffe://nyaw.xyz/agent/node-a",
		SpiffeID:  "spiffe://nyaw.xyz/service/" + name,
		Selectors: []string{"unix:user:" + name},
	}
}

func TestReconcilePrevalidatesBeforeSPIRECalls(t *testing.T) {
	valid := testRegistration("valid")
	staleID := spireEntryID("node-a", "stale")
	cases := []struct {
		name     string
		declared manifest
		state    []string
		want     string
	}{
		{"missing parent", manifest{"node-a": {"a": valid, "z": {SpiffeID: valid.SpiffeID}}}, []string{staleID}, "node-a/z: invalid parentID"},
		{"malformed ID", manifest{"node-a": {"z": testRegistration("../invalid")}}, []string{staleID}, "invalid spiffeID"},
		{"malformed selector", manifest{"node-a": {"z": {valid.ParentID, valid.SpiffeID, []string{"unix:"}}}}, []string{staleID}, "invalid selector"},
		{"colliding keys", manifest{"node-a": {"x:y": valid}, "node-a:x": {"y": valid}}, []string{staleID}, "same SPIRE entry ID"},
		{"null manifest", nil, []string{staleID}, "must be a JSON object"},
		{"null entries", manifest{"node-a": nil}, []string{staleID}, "entries must be a JSON object"},
		{"invalid state ID", manifest{}, []string{staleID, ""}, "invalid entry ID at index 1"},
		{"null state", manifest{}, nil, "must be a JSON array"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			server, logPath := fakeServer(t, []string{staleID}, true)
			directory := filepath.Dir(server)
			manifestPath := filepath.Join(directory, "registrations.json")
			statePath := filepath.Join(directory, "entries.json")
			writeJSONFixture(t, manifestPath, tc.declared)
			writeJSONFixture(t, statePath, tc.state)
			originalState, err := os.ReadFile(statePath)
			if err != nil {
				t.Fatal(err)
			}

			err = spireRegisterCommand([]string{"--spire-server", server, "--socket", "/run/spire.sock", "--manifest", manifestPath, "--state", statePath})
			if err == nil || !strings.Contains(err.Error(), tc.want) {
				t.Fatalf("reconcile = %v, want error containing %q", err, tc.want)
			}
			if log := calls(t, logPath); len(log) != 0 {
				t.Errorf("SPIRE was called before validation completed: %v", log)
			}
			if state, err := os.ReadFile(statePath); err != nil || string(state) != string(originalState) {
				t.Errorf("state changed from %s to %s (read error: %v)", originalState, state, err)
			}
		})
	}
}

func overrideSpireCall(t *testing.T, server, verb, id, script string) string {
	t.Helper()
	path := filepath.Join(filepath.Dir(server), verb+"."+id)
	if err := os.WriteFile(path, []byte(script+"\n"), 0o600); err != nil {
		t.Fatalf("override %s for %s: %v", verb, id, err)
	}
	return path
}

func TestReconcileContinuesRevokingAfterDeleteFailures(t *testing.T) {
	retainedID := spireEntryID("node-a", "retained")
	failedID := spireEntryID("node-a", "failed")
	deletedID := spireEntryID("node-a", "deleted")
	missingID := spireEntryID("node-a", "missing")
	unreachableID := spireEntryID("node-a", "unreachable")
	server, logPath := fakeServer(t, []string{retainedID, failedID, deletedID, unreachableID}, true)
	directory := filepath.Dir(server)
	manifestPath := filepath.Join(directory, "registrations.json")
	statePath := filepath.Join(directory, "entries.json")
	writeJSONFixture(t, manifestPath, manifest{"node-a": {"retained": testRegistration("retained"), "new": testRegistration("new")}})
	writeJSONFixture(t, statePath, []string{retainedID, failedID, deletedID, missingID, unreachableID})

	// Exercise a failed per-entry status and a separate transport failure.
	failed := overrideSpireCall(t, server, "delete", failedID, `
		printf '{"results":[{"id":"%s","status":{"code":13,"message":"entry not found in storage"}}]}\n' "$id"
		exit 0`)
	unreachable := overrideSpireCall(t, server, "delete", unreachableID, `
		printf 'Error: rpc error: code = Unavailable desc = connection failed\n' >&2
		exit 1`)

	reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
	err := reconciler.reconcile(manifestPath, statePath)
	if err == nil || !strings.Contains(err.Error(), failedID+": SPIRE delete status 13") || !strings.Contains(err.Error(), unreachableID+": exit status 1") {
		t.Fatalf("expected both delete failures, got %v", err)
	}
	want := []string{
		"healthcheck -socketPath /run/spire.sock",
		"entry delete -socketPath /run/spire.sock -entryID " + failedID + " -output json",
		"entry delete -socketPath /run/spire.sock -entryID " + deletedID + " -output json",
		"entry delete -socketPath /run/spire.sock -entryID " + missingID + " -output json",
		"entry delete -socketPath /run/spire.sock -entryID " + unreachableID + " -output json",
	}
	if log := calls(t, logPath); !slices.Equal(log, want) {
		t.Fatalf("calls = %v, want %v", log, want)
	}
	assertTracked(t, statePath, []string{retainedID, failedID, unreachableID})

	for _, path := range []string{failed, unreachable, logPath} {
		if err := os.Remove(path); err != nil {
			t.Fatal(err)
		}
	}
	if err := reconciler.reconcile(manifestPath, statePath); err != nil {
		t.Fatalf("retry reconcile: %v", err)
	}
	log := calls(t, logPath)
	if len(log) != 7 || log[0] != want[0] || log[1] != want[1] || log[2] != want[4] || !strings.HasPrefix(log[5], "entry update ") || !strings.HasPrefix(log[6], "entry create ") {
		t.Errorf("expected only failed deletes to retry, followed by grants: %v", log)
	}
	assertTracked(t, statePath, []string{retainedID, spireEntryID("node-a", "new")})
}

func TestRevokeRequiresDeleteStatusForRequestedID(t *testing.T) {
	cases := map[string]string{
		"different ID":     `printf '{"results":[{"id":"different-id","status":{"code":5}}]}\n'; exit 0`,
		"missing code":     `printf '{"results":[{"id":"%s","status":{}}]}\n' "$id"; exit 0`,
		"multiple results": `printf '{"results":[{"id":"%s","status":{"code":0}},{"id":"%s","status":{"code":13}}]}\n' "$id" "$id"; exit 0`,
		"unparseable":      `printf 'not JSON\n'; exit 0`,
		"failed process":   `printf '{"results":[{"id":"%s","status":{"code":5}}]}\n' "$id"; exit 1`,
	}
	for name, script := range cases {
		t.Run(name, func(t *testing.T) {
			id := spireEntryID("node-a", "stale")
			server, _ := fakeServer(t, nil, true)
			overrideSpireCall(t, server, "delete", id, script)
			reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
			if err := reconciler.revoke(id); err == nil {
				t.Fatal("delete without a confirmed per-entry result was accepted")
			}
		})
	}
}

func TestReconcileRejectsUnexpectedShowFailureAfterRevocation(t *testing.T) {
	staleID := spireEntryID("node-a", "stale")
	newID := spireEntryID("node-a", "new")
	server, logPath := fakeServer(t, []string{staleID}, true)
	directory := filepath.Dir(server)
	manifestPath := filepath.Join(directory, "registrations.json")
	statePath := filepath.Join(directory, "entries.json")
	writeJSONFixture(t, manifestPath, manifest{"node-a": {"new": testRegistration("new")}})
	writeJSONFixture(t, statePath, []string{staleID})
	overrideSpireCall(t, server, "show", newID, `
		printf 'Error: error fetching entry ID %s: rpc error: code = Unavailable desc = entry not found in cache\n' "$id" >&2
		exit 1`)

	reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
	if err := reconciler.reconcile(manifestPath, statePath); err == nil || !strings.Contains(err.Error(), "code = Unavailable") {
		t.Fatalf("expected show error, got %v", err)
	}
	want := []string{
		"healthcheck -socketPath /run/spire.sock",
		"entry delete -socketPath /run/spire.sock -entryID " + staleID + " -output json",
		"entry show -socketPath /run/spire.sock -entryID " + newID,
	}
	if log := calls(t, logPath); !slices.Equal(log, want) {
		t.Fatalf("calls = %v, want %v", log, want)
	}
	assertTracked(t, statePath, []string{})
}

func TestReconcileUpdatesExistingBeforeCreating(t *testing.T) {
	freshID := spireEntryID("node-a", "a")
	firstID := spireEntryID("node-a", "b")
	lastID := spireEntryID("node-a", "z")
	for _, tc := range []struct{ verb, id string }{
		{"create", freshID}, {"update", firstID}, {"show", freshID},
	} {
		t.Run(tc.verb+" failure", func(t *testing.T) {
			server, logPath := fakeServer(t, []string{firstID, lastID}, true)
			directory := filepath.Dir(server)
			manifestPath := filepath.Join(directory, "registrations.json")
			statePath := filepath.Join(directory, "entries.json")
			changed := testRegistration("z")
			changed.ParentID = "spiffe://nyaw.xyz/agent/replacement"
			changed.Selectors = append(changed.Selectors, "systemd:id:restricted.service")
			writeJSONFixture(t, manifestPath, manifest{"node-a": {"a": testRegistration("a"), "b": testRegistration("b"), "z": changed}})
			writeJSONFixture(t, statePath, []string{firstID, lastID})
			overrideSpireCall(t, server, tc.verb, tc.id, `printf 'transient SPIRE failure\n' >&2; exit 1`)

			reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
			if err := reconciler.reconcile(manifestPath, statePath); err == nil || !strings.Contains(err.Error(), tc.verb+" entry "+tc.id) {
				t.Fatalf("expected %s failure for %s, got %v", tc.verb, tc.id, err)
			}
			want := []string{
				"healthcheck -socketPath /run/spire.sock",
				"entry show -socketPath /run/spire.sock -entryID " + freshID,
				"entry show -socketPath /run/spire.sock -entryID " + firstID,
				"entry update -socketPath /run/spire.sock -entryID " + firstID,
				"entry show -socketPath /run/spire.sock -entryID " + lastID,
				"entry update -socketPath /run/spire.sock -entryID " + lastID + " -parentID " + changed.ParentID +
					" -spiffeID " + changed.SpiffeID + " -x509SVIDTTL 3600 -selector unix:user:z -selector systemd:id:restricted.service",
			}
			if tc.verb == "create" {
				want = append(want, "entry create -socketPath /run/spire.sock -entryID "+freshID)
			}
			log := calls(t, logPath)
			if len(log) != len(want) {
				t.Fatalf("calls = %v, want prefixes %v", log, want)
			}
			for i, prefix := range want {
				if !strings.HasPrefix(log[i], prefix) {
					t.Errorf("call %d = %q, want prefix %q", i, log[i], prefix)
				}
			}
		})
	}
}

func TestReconcileTracksGrantsAcrossFailuresAndManifestChanges(t *testing.T) {
	createdID := spireEntryID("node-a", "a")
	ambiguousID := spireEntryID("node-a", "b")
	unattemptedID := spireEntryID("node-a", "c")
	handAddedID := "66666666-7777-4888-8999-aaaaaaaaaaaa"
	server, logPath := fakeServer(t, []string{handAddedID}, true)
	directory := filepath.Dir(server)
	manifestPath := filepath.Join(directory, "registrations.json")
	statePath := filepath.Join(directory, "entries.json")
	writeJSONFixture(t, manifestPath, manifest{"node-a": {
		"a": testRegistration("a"), "b": testRegistration("b"), "c": testRegistration("c"),
	}})
	overrideSpireCall(t, server, "create", createdID, `grep -Fq -- "$id" "$directory/entries.json"`)
	overrideSpireCall(t, server, "create", ambiguousID, `
		grep -Fq -- "$id" "$directory/entries.json"
		printf '%s\n' "$id" >> "$existing"
		printf 'Error: response lost after commit\n' >&2
		exit 1`)

	reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
	if err := reconciler.reconcile(manifestPath, statePath); err == nil || !strings.Contains(err.Error(), "response lost after commit") {
		t.Fatalf("expected second grant to fail after commit, got %v", err)
	}
	assertTracked(t, statePath, []string{createdID, ambiguousID})

	writeJSONFixture(t, manifestPath, manifest{})
	if err := reconciler.reconcile(manifestPath, statePath); err != nil {
		t.Fatalf("reconcile changed manifest: %v", err)
	}
	assertTracked(t, statePath, []string{})
	log := calls(t, logPath)
	if len(log) != 9 || log[3] != "entry show -socketPath /run/spire.sock -entryID "+unattemptedID || strings.Count(strings.Join(log, "\n"), unattemptedID) != 1 {
		t.Errorf("expected a lookup and no mutations for the final declaration: %v", log)
	}
	if existing, err := os.ReadFile(filepath.Join(directory, "existing")); err != nil || string(existing) != handAddedID+"\n" {
		t.Errorf("remaining SPIRE entries = %q, want only %s (read error: %v)", existing, handAddedID, err)
	}
}

func TestReconcileDoesNotGrantWhenTrackingFails(t *testing.T) {
	id := spireEntryID("node-a", "new")
	server, logPath := fakeServer(t, nil, true)
	directory := filepath.Dir(server)
	manifestPath := filepath.Join(directory, "registrations.json")
	statePath := filepath.Join(directory, "entries.json")
	writeJSONFixture(t, manifestPath, manifest{"node-a": {"new": testRegistration("new")}})
	// Block the atomic rename between the lookup and first grant.
	overrideSpireCall(t, server, "show", id, `
		mv "$directory/entries.json" "$directory/entries.backup"
		mkdir "$directory/entries.json"`)

	reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
	if err := reconciler.reconcile(manifestPath, statePath); err == nil || !strings.Contains(err.Error(), "replace registration state") {
		t.Fatalf("expected tracking failure, got %v", err)
	}
	want := []string{"healthcheck -socketPath /run/spire.sock", "entry show -socketPath /run/spire.sock -entryID " + id}
	if log := calls(t, logPath); !slices.Equal(log, want) {
		t.Fatalf("expected health check and lookup before tracking failed: %v", log)
	}
}

func TestWaitFailsWhenServerStaysUnhealthy(t *testing.T) {
	previousAttempts, previousInterval := healthAttempts, healthInterval
	healthAttempts, healthInterval = 1, 0
	t.Cleanup(func() { healthAttempts, healthInterval = previousAttempts, previousInterval })

	server, _ := fakeServer(t, nil, false)
	reconciler := &spireReconciler{server: server, socket: "/run/spire.sock"}
	if err := reconciler.wait(); err == nil {
		t.Fatal("expected the wait to fail without a healthy server")
	}
}
