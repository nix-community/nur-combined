package main

import (
	"bufio"
	"bytes"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"net"
	"os"
	"os/signal"
	"path/filepath"
	"strings"
	"sync"
	"syscall"
	"time"

	"golang.org/x/crypto/ssh"
	"golang.org/x/crypto/ssh/agent"
)

var version = "dev"

type allowKey struct {
	blob    string
	comment string
}

type upstreamClient struct {
	path   string
	mu     sync.Mutex
	conn   net.Conn
	client agent.ExtendedAgent
}

func (u *upstreamClient) get() (agent.ExtendedAgent, error) {
	u.mu.Lock()
	defer u.mu.Unlock()
	if u.client != nil {
		return u.client, nil
	}
	if u.path == "" {
		return nil, errors.New("upstream ssh-agent not configured")
	}
	conn, err := net.Dial("unix", u.path)
	if err != nil {
		return nil, err
	}
	u.conn = conn
	u.client = agent.NewClient(conn)
	return u.client, nil
}

func (u *upstreamClient) Close() error {
	u.mu.Lock()
	defer u.mu.Unlock()
	if u.conn == nil {
		return nil
	}
	err := u.conn.Close()
	u.conn = nil
	u.client = nil
	return err
}

type filterAgent struct {
	local           agent.ExtendedAgent
	upstream        *upstreamClient
	ordered         []allowKey
	allowed         map[string]struct{}
	auth            authorizer
	hideSessionBind bool
}

func main() {
	var (
		listenPath      = flag.String("listen", "", "proxy ssh-agent socket path")
		upstreamPath    = flag.String("upstream", os.Getenv("BITWARDEN_SSH_AUTH_SOCK"), "upstream ssh-agent socket path")
		keysPath        = flag.String("keys", "", "allowed public keys file, same format as ssh-add -L")
		authEnabled     = flag.Bool("auth", false, "require platform authentication before signing")
		hideSessionBind = flag.Bool(
			"hide-session-bind",
			false,
			"do not forward OpenSSH session-bind extension to upstream agent",
		)
		showVersion = flag.Bool("version", false, "Show version")
	)
	flag.Parse()

	if *showVersion {
		fmt.Println(version)
		return
	}

	if *listenPath == "" {
		log.Fatal("missing -listen")
	}

	var (
		ordered []allowKey
		allowed = make(map[string]struct{})
	)
	if *keysPath != "" {
		var err error
		ordered, allowed, err = loadAllowedKeys(*keysPath)
		if err != nil {
			log.Fatal(err)
		}
	}
	if len(ordered) == 0 {
		log.Printf("no allowed upstream keys loaded; upstream keys disabled")
	} else if *upstreamPath == "" {
		log.Fatal("missing -upstream or BITWARDEN_SSH_AUTH_SOCK")
	}

	if err := os.MkdirAll(filepath.Dir(*listenPath), 0700); err != nil {
		log.Fatal(err)
	}

	_ = os.Remove(*listenPath)

	ln, err := net.Listen("unix", *listenPath)
	if err != nil {
		log.Fatal(err)
	}
	defer ln.Close()

	if err := os.Chmod(*listenPath, 0600); err != nil {
		log.Fatal(err)
	}

	log.Printf("listening:       %s", *listenPath)
	log.Printf("upstream:        %s", *upstreamPath)
	log.Printf("keys:            %s", *keysPath)
	log.Printf("auth:            %t", *authEnabled)
	log.Printf("hideSessionBind: %t", *hideSessionBind)

	local, ok := agent.NewKeyring().(agent.ExtendedAgent)
	if !ok {
		log.Fatal("in-memory keyring does not implement agent.ExtendedAgent")
	}

	auth := authorizer(noopAuthorizer{})
	if *authEnabled {
		auth = newPlatformAuthorizer()
	}

	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)

	go func() {
		<-stop
		_ = ln.Close()
		_ = os.Remove(*listenPath)
		os.Exit(0)
	}()

	for {
		c, err := ln.Accept()
		if err != nil {
			if errors.Is(err, net.ErrClosed) {
				return
			}
			log.Printf("accept: %v", err)
			continue
		}

		go func(client net.Conn) {
			defer client.Close()

			up := &upstreamClient{path: *upstreamPath}
			defer up.Close()

			fa := &filterAgent{
				local:           local,
				upstream:        up,
				ordered:         ordered,
				allowed:         allowed,
				auth:            auth,
				hideSessionBind: *hideSessionBind,
			}

			if err := agent.ServeAgent(fa, client); err != nil && !errors.Is(err, io.EOF) {
				log.Printf("serve: %v", err)
			}
		}(c)
	}
}

func loadAllowedKeys(path string) ([]allowKey, map[string]struct{}, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, nil, err
	}
	defer f.Close()

	var ordered []allowKey
	allowed := make(map[string]struct{})

	sc := bufio.NewScanner(f)
	lineNo := 0

	for sc.Scan() {
		lineNo++
		line := strings.TrimSpace(sc.Text())

		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}

		pub, comment, _, _, err := ssh.ParseAuthorizedKey([]byte(line))
		if err != nil {
			return nil, nil, fmt.Errorf("%s:%d: %w", path, lineNo, err)
		}

		blob := string(pub.Marshal())

		ordered = append(ordered, allowKey{
			blob:    blob,
			comment: comment,
		})
		allowed[blob] = struct{}{}
	}

	if err := sc.Err(); err != nil {
		return nil, nil, err
	}

	return ordered, allowed, nil
}

func (a *filterAgent) List() ([]*agent.Key, error) {
	localKeys, err := a.local.List()
	if err != nil {
		return nil, err
	}

	out := make([]*agent.Key, 0, len(localKeys)+len(a.ordered))
	seen := make(map[string]struct{}, len(localKeys))
	for _, k := range localKeys {
		out = append(out, k)
		seen[string(k.Marshal())] = struct{}{}
	}

	if len(a.ordered) == 0 {
		return out, nil
	}

	up, err := a.upstream.get()
	if err != nil {
		if len(out) > 0 {
			log.Printf("connect upstream: %v", err)
			return out, nil
		}
		return nil, err
	}

	keys, err := up.List()
	if err != nil {
		if len(out) > 0 {
			log.Printf("upstream list: %v", err)
			return out, nil
		}
		return nil, err
	}

	byBlob := make(map[string]*agent.Key, len(keys))
	for _, k := range keys {
		byBlob[string(k.Marshal())] = k
	}

	for _, wanted := range a.ordered {
		if _, dup := seen[wanted.blob]; dup {
			continue
		}
		k, ok := byBlob[wanted.blob]
		if !ok {
			continue
		}

		comment := wanted.comment
		if comment == "" {
			comment = k.Comment
		}

		out = append(out, &agent.Key{
			Format:  k.Format,
			Blob:    k.Blob,
			Comment: comment,
		})
	}

	return out, nil
}

func (a *filterAgent) Sign(key ssh.PublicKey, data []byte) (*ssh.Signature, error) {
	return a.sign(key, data, 0, false)
}

func (a *filterAgent) SignWithFlags(key ssh.PublicKey, data []byte, flags agent.SignatureFlags) (*ssh.Signature, error) {
	return a.sign(key, data, flags, true)
}

func (a *filterAgent) sign(key ssh.PublicKey, data []byte, flags agent.SignatureFlags, hasFlags bool) (*ssh.Signature, error) {
	if comment, ok := a.localKeyComment(key); ok {
		if err := a.authorize(key, comment, flags); err != nil {
			return nil, err
		}
		return a.signWithTarget("local", a.local, key, data, flags, hasFlags)
	}

	if !a.isAllowed(key) {
		return nil, errors.New("key not allowed")
	}

	if err := a.authorize(key, a.commentFor(key), flags); err != nil {
		return nil, err
	}

	up, err := a.upstream.get()
	if err != nil {
		return nil, err
	}
	return a.signWithTarget("upstream", up, key, data, flags, hasFlags)
}

func (a *filterAgent) authorize(key ssh.PublicKey, comment string, flags agent.SignatureFlags) error {
	started := time.Now()
	if err := a.auth.Authorize(key, comment, flags); err != nil {
		return err
	}
	log.Printf("authorize finished after %s flags=%d: %s", time.Since(started).Round(time.Millisecond), flags, ssh.FingerprintSHA256(key))
	return nil
}

func (a *filterAgent) signWithTarget(target string, ag agent.ExtendedAgent, key ssh.PublicKey, data []byte, flags agent.SignatureFlags, hasFlags bool) (*ssh.Signature, error) {
	started := time.Now()
	var (
		sig *ssh.Signature
		err error
	)
	if hasFlags {
		sig, err = ag.SignWithFlags(key, data, flags)
	} else {
		sig, err = ag.Sign(key, data)
	}
	log.Printf("%s sign finished after %s flags=%d: %s", target, time.Since(started).Round(time.Millisecond), flags, ssh.FingerprintSHA256(key))
	return sig, err
}

func (a *filterAgent) localKeyComment(key ssh.PublicKey) (string, bool) {
	keys, err := a.local.List()
	if err != nil {
		return "", false
	}
	wanted := key.Marshal()
	for _, k := range keys {
		if bytes.Equal(k.Marshal(), wanted) {
			if k.Comment != "" {
				return k.Comment, true
			}
			return ssh.FingerprintSHA256(key), true
		}
	}
	return "", false
}

func (a *filterAgent) isAllowed(key ssh.PublicKey) bool {
	_, ok := a.allowed[string(key.Marshal())]
	return ok
}

func (a *filterAgent) commentFor(key ssh.PublicKey) string {
	blob := string(key.Marshal())
	for _, k := range a.ordered {
		if k.blob == blob {
			return k.comment
		}
	}
	return ssh.FingerprintSHA256(key)
}

func (a *filterAgent) Add(key agent.AddedKey) error {
	return a.local.Add(key)
}

func (a *filterAgent) Remove(key ssh.PublicKey) error {
	return a.local.Remove(key)
}

func (a *filterAgent) RemoveAll() error {
	return a.local.RemoveAll()
}

func (a *filterAgent) Lock(passphrase []byte) error {
	return a.local.Lock(passphrase)
}

func (a *filterAgent) Unlock(passphrase []byte) error {
	return a.local.Unlock(passphrase)
}

func (a *filterAgent) Signers() ([]ssh.Signer, error) {
	localSigners, err := a.local.Signers()
	if err != nil {
		return nil, err
	}

	out := make([]ssh.Signer, 0, len(localSigners)+len(a.ordered))
	seen := make(map[string]struct{}, len(localSigners))
	for _, s := range localSigners {
		out = append(out, s)
		seen[string(s.PublicKey().Marshal())] = struct{}{}
	}

	if len(a.ordered) == 0 {
		return out, nil
	}

	up, err := a.upstream.get()
	if err != nil {
		if len(out) > 0 {
			return out, nil
		}
		return nil, err
	}

	upSigners, err := up.Signers()
	if err != nil {
		if len(out) > 0 {
			return out, nil
		}
		return nil, err
	}

	byBlob := make(map[string]ssh.Signer, len(upSigners))
	for _, s := range upSigners {
		byBlob[string(s.PublicKey().Marshal())] = s
	}
	for _, wanted := range a.ordered {
		if _, dup := seen[wanted.blob]; dup {
			continue
		}
		if s, ok := byBlob[wanted.blob]; ok {
			out = append(out, s)
		}
	}
	return out, nil
}

const (
	sshAgentSuccess       = 6
	opensshSessionBindExt = "session-bind@openssh.com"
)

func (a *filterAgent) Extension(extensionType string, contents []byte) ([]byte, error) {
	if a.hideSessionBind && extensionType == opensshSessionBindExt {
		log.Printf("dropped extension: %s", extensionType)
		return []byte{sshAgentSuccess}, nil
	}

	up, err := a.upstream.get()
	if err != nil {
		return nil, agent.ErrExtensionUnsupported
	}
	return up.Extension(extensionType, contents)
}
