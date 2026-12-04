package main

import (
	"bytes"
	"crypto/ed25519"
	"crypto/rand"
	"errors"
	"net"
	"os"
	"path/filepath"
	"sync"
	"testing"

	"golang.org/x/crypto/ssh"
	"golang.org/x/crypto/ssh/agent"
)

type authCall struct {
	fp      string
	comment string
	flags   agent.SignatureFlags
}

type recordingAuthorizer struct {
	mu    sync.Mutex
	calls []authCall
	err   error
}

func (r *recordingAuthorizer) Authorize(key ssh.PublicKey, comment string, flags agent.SignatureFlags) error {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.calls = append(r.calls, authCall{
		fp:      ssh.FingerprintSHA256(key),
		comment: comment,
		flags:   flags,
	})
	return r.err
}

func (r *recordingAuthorizer) count() int {
	r.mu.Lock()
	defer r.mu.Unlock()
	return len(r.calls)
}

func (r *recordingAuthorizer) last() authCall {
	r.mu.Lock()
	defer r.mu.Unlock()
	return r.calls[len(r.calls)-1]
}

type spyAgent struct {
	agent.ExtendedAgent
	mu        sync.Mutex
	signCalls int
	lastExt   string
}

func (s *spyAgent) Sign(key ssh.PublicKey, data []byte) (*ssh.Signature, error) {
	s.mu.Lock()
	s.signCalls++
	s.mu.Unlock()
	return s.ExtendedAgent.Sign(key, data)
}

func (s *spyAgent) SignWithFlags(key ssh.PublicKey, data []byte, flags agent.SignatureFlags) (*ssh.Signature, error) {
	s.mu.Lock()
	s.signCalls++
	s.mu.Unlock()
	return s.ExtendedAgent.SignWithFlags(key, data, flags)
}

func (s *spyAgent) Extension(extensionType string, contents []byte) ([]byte, error) {
	s.mu.Lock()
	s.lastExt = extensionType
	s.mu.Unlock()
	return []byte{sshAgentSuccess}, nil
}

func (s *spyAgent) signs() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.signCalls
}

func generateTestEd25519(t *testing.T) (ed25519.PrivateKey, ssh.PublicKey) {
	t.Helper()
	pub, priv, err := ed25519.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatalf("generate key: %v", err)
	}
	sshPub, err := ssh.NewPublicKey(pub)
	if err != nil {
		t.Fatalf("ssh public key: %v", err)
	}
	return priv, sshPub
}

// tempSocketPath keeps Unix socket paths short enough for Darwin's 104-byte
// sun_path limit under deep TMPDIRs (e.g. Nix sandbox).
func tempSocketPath(t *testing.T, name string) string {
	t.Helper()
	dir, err := os.MkdirTemp("", "bw-*")
	if err != nil {
		t.Fatalf("mkdirtemp: %v", err)
	}
	t.Cleanup(func() { _ = os.RemoveAll(dir) })
	return filepath.Join(dir, name)
}

func startUnixAgent(t *testing.T, ag agent.Agent) string {
	t.Helper()
	sockPath := tempSocketPath(t, "u.sock")
	ln, err := net.Listen("unix", sockPath)
	if err != nil {
		t.Fatalf("listen unix %s: %v", sockPath, err)
	}
	t.Cleanup(func() { _ = ln.Close() })

	go func() {
		for {
			c, err := ln.Accept()
			if err != nil {
				return
			}
			go func(conn net.Conn) {
				defer conn.Close()
				_ = agent.ServeAgent(ag, conn)
			}(c)
		}
	}()

	return sockPath
}

func connectPipeAgent(t *testing.T, ag agent.Agent) agent.ExtendedAgent {
	t.Helper()
	serverConn, clientConn := net.Pipe()
	done := make(chan struct{})
	go func() {
		defer close(done)
		defer serverConn.Close()
		_ = agent.ServeAgent(ag, serverConn)
	}()
	t.Cleanup(func() {
		_ = clientConn.Close()
		<-done
	})
	return agent.NewClient(clientConn)
}

func newAllowConfig(keys []struct {
	pub     ssh.PublicKey
	comment string
}) ([]allowKey, map[string]struct{}) {
	ordered := make([]allowKey, 0, len(keys))
	allowed := make(map[string]struct{}, len(keys))
	for _, k := range keys {
		blob := string(k.pub.Marshal())
		ordered = append(ordered, allowKey{blob: blob, comment: k.comment})
		allowed[blob] = struct{}{}
	}
	return ordered, allowed
}

func TestLoadAllowedKeysAllowsEmpty(t *testing.T) {
	path := filepath.Join(t.TempDir(), "keys")
	if err := os.WriteFile(path, []byte("\n# comment only\n   \n"), 0600); err != nil {
		t.Fatalf("write keys file: %v", err)
	}

	ordered, allowed, err := loadAllowedKeys(path)
	if err != nil {
		t.Fatalf("loadAllowedKeys returned error for empty file: %v", err)
	}
	if len(ordered) != 0 || len(allowed) != 0 {
		t.Fatalf("expected 0 keys, got ordered=%d allowed=%d", len(ordered), len(allowed))
	}
}

func TestFilterAgentLocalAddOrderConflictAndAuth(t *testing.T) {
	upPriv1, upPub1 := generateTestEd25519(t)
	upPriv2, upPub2 := generateTestEd25519(t)
	localPriv, localPub := generateTestEd25519(t)

	upRing := agent.NewKeyring().(agent.ExtendedAgent)
	if err := upRing.Add(agent.AddedKey{PrivateKey: upPriv1, Comment: "upstream-1"}); err != nil {
		t.Fatal(err)
	}
	if err := upRing.Add(agent.AddedKey{PrivateKey: upPriv2, Comment: "upstream-2"}); err != nil {
		t.Fatal(err)
	}
	upSpy := &spyAgent{ExtendedAgent: upRing}
	upSock := startUnixAgent(t, upSpy)

	ordered, allowed := newAllowConfig([]struct {
		pub     ssh.PublicKey
		comment string
	}{
		{pub: upPub1, comment: "cfg-up-1"},
	})

	local := agent.NewKeyring().(agent.ExtendedAgent)
	auth := &recordingAuthorizer{}

	newAgent := func() *filterAgent {
		return &filterAgent{
			local:    local,
			upstream: &upstreamClient{path: upSock},
			ordered:  ordered,
			allowed:  allowed,
			auth:     auth,
		}
	}

	// Client 1 adds a distinct local key and a key colliding with upPub1.
	c1 := connectPipeAgent(t, newAgent())
	if err := c1.Add(agent.AddedKey{PrivateKey: localPriv, Comment: "local-only"}); err != nil {
		t.Fatalf("ssh-add local key: %v", err)
	}
	if err := c1.Add(agent.AddedKey{PrivateKey: upPriv1, Comment: "local-override"}); err != nil {
		t.Fatalf("ssh-add duplicate key: %v", err)
	}

	// Client 2 (separate connection) sees shared local keys first and deduplicated upstream keys.
	c2 := connectPipeAgent(t, newAgent())
	listed, err := c2.List()
	if err != nil {
		t.Fatalf("list: %v", err)
	}
	if len(listed) != 2 {
		t.Fatalf("expected 2 deduplicated keys, got %d", len(listed))
	}
	if !bytes.Equal(listed[0].Marshal(), localPub.Marshal()) || listed[0].Comment != "local-only" {
		t.Fatalf("unexpected key[0]: %+v", listed[0])
	}
	if !bytes.Equal(listed[1].Marshal(), upPub1.Marshal()) || listed[1].Comment != "local-override" {
		t.Fatalf("unexpected key[1]: %+v", listed[1])
	}

	// Signing with the colliding key must use local keyring (upstream sign count stays 0) and trigger auth.
	sig, err := c2.Sign(upPub1, []byte("payload-local"))
	if err != nil {
		t.Fatalf("sign colliding key: %v", err)
	}
	if err := upPub1.Verify([]byte("payload-local"), sig); err != nil {
		t.Fatalf("verify signature: %v", err)
	}
	if upSpy.signs() != 0 {
		t.Fatalf("expected upstream not to be called for local-overridden key, got %d", upSpy.signs())
	}
	if auth.count() != 1 || auth.last().comment != "local-override" {
		t.Fatalf("unexpected auth calls: %+v", auth.calls)
	}

	// Signing with local-only key also triggers auth.
	sig, err = c2.Sign(localPub, []byte("payload-local-only"))
	if err != nil {
		t.Fatalf("sign local-only key: %v", err)
	}
	if err := localPub.Verify([]byte("payload-local-only"), sig); err != nil {
		t.Fatalf("verify local-only signature: %v", err)
	}
	if auth.count() != 2 || auth.last().comment != "local-only" {
		t.Fatalf("unexpected auth calls after local sign: %+v", auth.calls)
	}

	// Disallowed upstream key (upPub2) must fail without calling auth.
	if _, err := c2.Sign(upPub2, []byte("nope")); err == nil {
		t.Fatal("expected error signing disallowed key")
	}
	if auth.count() != 2 {
		t.Fatalf("disallowed key should not trigger auth, count=%d", auth.count())
	}

	// Removing local override falls back to upstream key and still triggers auth.
	if err := c2.Remove(upPub1); err != nil {
		t.Fatalf("remove local override: %v", err)
	}
	listed, err = c2.List()
	if err != nil {
		t.Fatalf("list after remove: %v", err)
	}
	if len(listed) != 2 || listed[1].Comment != "cfg-up-1" {
		t.Fatalf("expected fallback to upstream key after local remove, got %+v", listed)
	}

	sig, err = c2.Sign(upPub1, []byte("payload-upstream"))
	if err != nil {
		t.Fatalf("sign upstream key: %v", err)
	}
	if err := upPub1.Verify([]byte("payload-upstream"), sig); err != nil {
		t.Fatalf("verify upstream signature: %v", err)
	}
	if upSpy.signs() != 1 {
		t.Fatalf("expected 1 upstream sign call, got %d", upSpy.signs())
	}
	if auth.count() != 3 || auth.last().comment != "cfg-up-1" {
		t.Fatalf("unexpected auth calls after upstream sign: %+v", auth.calls)
	}

	// Auth denial blocks local signing too.
	auth.mu.Lock()
	auth.err = errors.New("denied")
	auth.mu.Unlock()
	if _, err := c2.Sign(localPub, []byte("blocked")); err == nil {
		t.Fatal("expected local sign failure when auth denies")
	}
}

func TestFilterAgentLocalManagementIsolation(t *testing.T) {
	upPriv, upPub := generateTestEd25519(t)
	localPriv1, localPub1 := generateTestEd25519(t)
	localPriv2, _ := generateTestEd25519(t)

	upRing := agent.NewKeyring().(agent.ExtendedAgent)
	if err := upRing.Add(agent.AddedKey{PrivateKey: upPriv, Comment: "up"}); err != nil {
		t.Fatal(err)
	}
	upSock := startUnixAgent(t, upRing)

	ordered, allowed := newAllowConfig([]struct {
		pub     ssh.PublicKey
		comment string
	}{
		{pub: upPub, comment: "up-cfg"},
	})

	fa := &filterAgent{
		local:    agent.NewKeyring().(agent.ExtendedAgent),
		upstream: &upstreamClient{path: upSock},
		ordered:  ordered,
		allowed:  allowed,
		auth:     noopAuthorizer{},
	}
	t.Cleanup(func() { _ = fa.upstream.Close() })

	c := connectPipeAgent(t, fa)
	if err := c.Add(agent.AddedKey{PrivateKey: localPriv1, Comment: "l1"}); err != nil {
		t.Fatal(err)
	}
	if err := c.Add(agent.AddedKey{PrivateKey: localPriv2, Comment: "l2"}); err != nil {
		t.Fatal(err)
	}

	// Lock only locks local keyring; upstream key remains listed and usable.
	if err := c.Lock([]byte("secret")); err != nil {
		t.Fatalf("lock: %v", err)
	}
	if err := c.Unlock([]byte("wrong")); err == nil {
		t.Fatal("expected unlock failure on wrong passphrase")
	}
	listed, err := c.List()
	if err != nil {
		t.Fatalf("list while locked: %v", err)
	}
	if len(listed) != 1 || !bytes.Equal(listed[0].Marshal(), upPub.Marshal()) {
		t.Fatalf("expected only upstream key while local locked, got %+v", listed)
	}
	if _, err := c.Sign(localPub1, []byte("locked")); err == nil {
		t.Fatal("expected local key sign failure while locked")
	}
	if _, err := c.Sign(upPub, []byte("upstream-ok")); err != nil {
		t.Fatalf("expected upstream key to sign while local locked: %v", err)
	}

	if err := c.Unlock([]byte("secret")); err != nil {
		t.Fatalf("unlock: %v", err)
	}
	listed, err = c.List()
	if err != nil {
		t.Fatalf("list after unlock: %v", err)
	}
	if len(listed) != 3 {
		t.Fatalf("expected 3 keys after unlock, got %d", len(listed))
	}

	// RemoveAll only clears local keys; upstream key remains.
	if err := c.RemoveAll(); err != nil {
		t.Fatalf("remove all: %v", err)
	}
	listed, err = c.List()
	if err != nil {
		t.Fatalf("list after remove all: %v", err)
	}
	if len(listed) != 1 || !bytes.Equal(listed[0].Marshal(), upPub.Marshal()) {
		t.Fatalf("expected only upstream key after RemoveAll, got %+v", listed)
	}
}

func TestFilterAgentWithoutUpstreamOrKeys(t *testing.T) {
	localPriv, localPub := generateTestEd25519(t)

	fa := &filterAgent{
		local:           agent.NewKeyring().(agent.ExtendedAgent),
		upstream:        &upstreamClient{path: ""},
		ordered:         nil,
		allowed:         map[string]struct{}{},
		auth:            noopAuthorizer{},
		hideSessionBind: true,
	}

	c := connectPipeAgent(t, fa)
	listed, err := c.List()
	if err != nil {
		t.Fatalf("empty list without upstream: %v", err)
	}
	if len(listed) != 0 {
		t.Fatalf("expected 0 keys, got %d", len(listed))
	}

	if err := c.Add(agent.AddedKey{PrivateKey: localPriv, Comment: "standalone"}); err != nil {
		t.Fatalf("add without upstream: %v", err)
	}
	listed, err = c.List()
	if err != nil {
		t.Fatalf("list after add: %v", err)
	}
	if len(listed) != 1 || !bytes.Equal(listed[0].Marshal(), localPub.Marshal()) {
		t.Fatalf("unexpected listed keys: %+v", listed)
	}

	sig, err := c.Sign(localPub, []byte("hello"))
	if err != nil {
		t.Fatalf("sign without upstream: %v", err)
	}
	if err := localPub.Verify([]byte("hello"), sig); err != nil {
		t.Fatalf("verify signature: %v", err)
	}

	// hideSessionBind drops session-bind even when upstream is absent.
	if _, err := c.Extension(opensshSessionBindExt, []byte("data")); err != nil {
		t.Fatalf("expected dropped session-bind extension to succeed, got %v", err)
	}
	// Other extensions return unsupported when upstream is absent.
	if _, err := c.Extension("unknown@example.com", nil); err == nil {
		t.Fatal("expected error for unsupported extension without upstream")
	}
}

func TestFilterAgentLocalWorksWhenUpstreamDown(t *testing.T) {
	_, upPub := generateTestEd25519(t)
	localPriv, localPub := generateTestEd25519(t)

	ordered, allowed := newAllowConfig([]struct {
		pub     ssh.PublicKey
		comment string
	}{
		{pub: upPub, comment: "up-cfg"},
	})

	fa := &filterAgent{
		local:    agent.NewKeyring().(agent.ExtendedAgent),
		upstream: &upstreamClient{path: tempSocketPath(t, "missing.sock")},
		ordered:  ordered,
		allowed:  allowed,
		auth:     noopAuthorizer{},
	}

	c := connectPipeAgent(t, fa)
	if err := c.Add(agent.AddedKey{PrivateKey: localPriv, Comment: "local-resilient"}); err != nil {
		t.Fatalf("add local key when upstream down: %v", err)
	}

	listed, err := c.List()
	if err != nil {
		t.Fatalf("list local key when upstream down: %v", err)
	}
	if len(listed) != 1 || !bytes.Equal(listed[0].Marshal(), localPub.Marshal()) {
		t.Fatalf("unexpected keys: %+v", listed)
	}

	sig, err := c.Sign(localPub, []byte("still-works"))
	if err != nil {
		t.Fatalf("sign local key when upstream down: %v", err)
	}
	if err := localPub.Verify([]byte("still-works"), sig); err != nil {
		t.Fatalf("verify signature: %v", err)
	}
}
