package main

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"flag"
	"fmt"
	"io"
	"log"
	"net"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"syscall"
	"time"

	"golang.org/x/crypto/ssh"
)

var (
	version      = "dev"
	sshAgentPath = "ssh-agent"
)

const (
	agentFailure                    byte = 5
	agentSuccess                    byte = 6
	agentRequestV1Identities        byte = 1
	agentRemoveAllV1Identities      byte = 9
	agentRequestIdentities          byte = 11
	agentIdentitiesAnswer           byte = 12
	agentSignRequest                byte = 13
	agentAddIdentity                byte = 17
	agentRemoveIdentity             byte = 18
	agentRemoveAllIdentities        byte = 19
	agentAddSmartcardKey            byte = 20
	agentRemoveSmartcardKey         byte = 21
	agentLock                       byte = 22
	agentUnlock                     byte = 23
	agentAddIDConstrained           byte = 25
	agentAddSmartcardKeyConstrained byte = 26
	agentExtension                  byte = 27

	maxAgentMessageBytes  = 16 << 20
	opensshSessionBindExt = "session-bind@openssh.com"
)

type allowKey struct {
	blob    string
	comment string
}

type agentIdentity struct {
	blob    []byte
	comment string
}

type agentConn struct {
	path string
	mu   sync.Mutex
	conn net.Conn
}

func (c *agentConn) exchange(req []byte) ([]byte, error) {
	c.mu.Lock()
	defer c.mu.Unlock()

	reused := c.conn != nil
	if c.conn == nil {
		if c.path == "" {
			return nil, errors.New("ssh-agent socket path not configured")
		}
		conn, err := net.Dial("unix", c.path)
		if err != nil {
			return nil, err
		}
		c.conn = conn
	}

	resp, err := exchangeAgentFrame(c.conn, req)
	if err != nil && reused {
		_ = c.conn.Close()
		c.conn = nil
		if conn, dialErr := net.Dial("unix", c.path); dialErr == nil {
			c.conn = conn
			resp, err = exchangeAgentFrame(c.conn, req)
		}
	}
	if err != nil {
		if c.conn != nil {
			_ = c.conn.Close()
			c.conn = nil
		}
		return nil, err
	}
	return resp, nil
}

func (c *agentConn) Close() error {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.conn == nil {
		return nil
	}
	err := c.conn.Close()
	c.conn = nil
	return err
}

type localAgentProcess struct {
	cmd      *exec.Cmd
	sockPath string
	tempDir  string
	waitCh   chan error
	once     sync.Once
}

func chooseLocalSocketPath(listenPath string) (sockPath string, tempDir string, err error) {
	// Keep the local agent socket beside -listen when it fits inside the
	// 104-byte Darwin sun_path limit (also keeps it under systemd ReadWritePaths).
	candidate := filepath.Join(filepath.Dir(listenPath), fmt.Sprintf(".bw-ssh-agent-local-%d.sock", os.Getpid()))
	if len(candidate) < 100 {
		return candidate, "", nil
	}
	dir, err := os.MkdirTemp("", "bw-ssh-*")
	if err != nil {
		return "", "", err
	}
	return filepath.Join(dir, "l.sock"), dir, nil
}

func startLocalAgent(sshAgentBin, listenPath string) (*localAgentProcess, error) {
	sockPath, tempDir, err := chooseLocalSocketPath(listenPath)
	if err != nil {
		return nil, err
	}
	_ = os.Remove(sockPath)

	cmd := exec.Command(sshAgentBin, "-D", "-a", sockPath)
	cmd.Stdout = io.Discard
	cmd.Stderr = os.Stderr
	if err := cmd.Start(); err != nil {
		if tempDir != "" {
			_ = os.RemoveAll(tempDir)
		}
		return nil, fmt.Errorf("start %s: %w", sshAgentBin, err)
	}

	proc := &localAgentProcess{
		cmd:      cmd,
		sockPath: sockPath,
		tempDir:  tempDir,
		waitCh:   make(chan error, 1),
	}
	go func() {
		proc.waitCh <- cmd.Wait()
	}()

	deadline := time.Now().Add(5 * time.Second)
	for {
		conn, err := net.DialTimeout("unix", sockPath, 100*time.Millisecond)
		if err == nil {
			_ = conn.Close()
			return proc, nil
		}

		select {
		case waitErr := <-proc.waitCh:
			proc.cleanupFiles()
			return nil, fmt.Errorf("ssh-agent exited prematurely: %w", waitErr)
		case <-time.After(10 * time.Millisecond):
		}

		if time.Now().After(deadline) {
			_ = proc.Close()
			return nil, fmt.Errorf("timed out waiting for ssh-agent socket %s", sockPath)
		}
	}
}

func (p *localAgentProcess) cleanupFiles() {
	_ = os.Remove(p.sockPath)
	if p.tempDir != "" {
		_ = os.RemoveAll(p.tempDir)
	}
}

func (p *localAgentProcess) Close() error {
	var err error
	p.once.Do(func() {
		if p.cmd.Process != nil {
			_ = p.cmd.Process.Signal(syscall.SIGTERM)
			select {
			case err = <-p.waitCh:
			case <-time.After(2 * time.Second):
				_ = p.cmd.Process.Kill()
				err = <-p.waitCh
			}
		}
		p.cleanupFiles()
	})
	return err
}

type filterAgent struct {
	local           *agentConn
	upstream        *agentConn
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
		sshAgentBin     = flag.String("ssh-agent", sshAgentPath, "path to OpenSSH ssh-agent binary for local keys")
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

	localProc, err := startLocalAgent(*sshAgentBin, *listenPath)
	if err != nil {
		log.Fatal(err)
	}
	defer localProc.Close()

	_ = os.Remove(*listenPath)

	ln, err := net.Listen("unix", *listenPath)
	if err != nil {
		_ = localProc.Close()
		log.Fatal(err)
	}
	defer ln.Close()

	if err := os.Chmod(*listenPath, 0600); err != nil {
		_ = localProc.Close()
		log.Fatal(err)
	}

	log.Printf("listening:       %s", *listenPath)
	log.Printf("local agent:     %s (%s)", localProc.sockPath, *sshAgentBin)
	log.Printf("upstream:        %s", *upstreamPath)
	log.Printf("keys:            %s", *keysPath)
	log.Printf("auth:            %t", *authEnabled)
	log.Printf("hideSessionBind: %t", *hideSessionBind)

	auth := authorizer(noopAuthorizer{})
	if *authEnabled {
		auth = newPlatformAuthorizer()
	}

	var shuttingDown atomic.Bool
	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM)

	go func() {
		select {
		case <-stop:
			shuttingDown.Store(true)
			_ = ln.Close()
			_ = os.Remove(*listenPath)
			_ = localProc.Close()
			os.Exit(0)
		case waitErr := <-localProc.waitCh:
			if !shuttingDown.Load() {
				_ = ln.Close()
				_ = os.Remove(*listenPath)
				localProc.cleanupFiles()
				log.Fatalf("local ssh-agent exited unexpectedly: %v", waitErr)
			}
		}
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

			local := &agentConn{path: localProc.sockPath}
			defer local.Close()

			up := &agentConn{path: *upstreamPath}
			defer up.Close()

			fa := &filterAgent{
				local:           local,
				upstream:        up,
				ordered:         ordered,
				allowed:         allowed,
				auth:            auth,
				hideSessionBind: *hideSessionBind,
			}

			if err := fa.serve(client); err != nil && !errors.Is(err, io.EOF) {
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

		blob, comment, err := parseAllowedKeyLine(line)
		if err != nil {
			return nil, nil, fmt.Errorf("%s:%d: %w", path, lineNo, err)
		}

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

func parseAllowedKeyLine(line string) (string, string, error) {
	if pub, comment, _, _, err := ssh.ParseAuthorizedKey([]byte(line)); err == nil {
		return string(pub.Marshal()), comment, nil
	} else if blob, rawComment, ok := parseRawAuthorizedKey(line); ok {
		return blob, rawComment, nil
	} else {
		return "", "", err
	}
}

func parseRawAuthorizedKey(line string) (string, string, bool) {
	sep := strings.IndexAny(line, " 	")
	if sep <= 0 {
		return "", "", false
	}
	algo := line[:sep]
	rest := strings.TrimSpace(line[sep:])
	if rest == "" {
		return "", "", false
	}

	b64 := rest
	comment := ""
	if cSep := strings.IndexAny(rest, " 	"); cSep != -1 {
		b64 = rest[:cSep]
		comment = strings.TrimSpace(rest[cSep:])
	}

	raw, err := base64.StdEncoding.DecodeString(b64)
	if err != nil {
		return "", "", false
	}
	wireAlgo, _, ok := readSSHString(raw)
	if !ok || string(wireAlgo) != algo {
		return "", "", false
	}
	return string(raw), comment, true
}

func (a *filterAgent) serve(rw io.ReadWriter) error {
	for {
		req, err := readAgentFrame(rw)
		if err != nil {
			return err
		}
		resp := a.handleRequest(req)
		if err := writeAgentFrame(rw, resp); err != nil {
			return err
		}
	}
}

func (a *filterAgent) handleRequest(req []byte) []byte {
	if len(req) == 0 {
		return []byte{agentFailure}
	}

	switch req[0] {
	case agentRequestIdentities:
		resp, err := a.handleRequestIdentities()
		if err != nil {
			log.Printf("list identities: %v", err)
			return []byte{agentFailure}
		}
		return resp

	case agentSignRequest:
		resp, err := a.handleSignRequest(req)
		if err != nil {
			log.Printf("sign request: %v", err)
			return []byte{agentFailure}
		}
		return resp

	case agentAddIdentity,
		agentAddIDConstrained,
		agentRemoveIdentity,
		agentRemoveAllIdentities,
		agentAddSmartcardKey,
		agentRemoveSmartcardKey,
		agentAddSmartcardKeyConstrained,
		agentLock,
		agentUnlock,
		agentRequestV1Identities,
		agentRemoveAllV1Identities:
		resp, err := a.local.exchange(req)
		if err != nil {
			log.Printf("local agent opcode %d: %v", req[0], err)
			return []byte{agentFailure}
		}
		return resp

	case agentExtension:
		return a.handleExtension(req)

	default:
		log.Printf("unsupported opcode: %d", req[0])
		return []byte{agentFailure}
	}
}

func (a *filterAgent) localIdentities() ([]agentIdentity, error) {
	resp, err := a.local.exchange([]byte{agentRequestIdentities})
	if err != nil {
		return nil, err
	}
	return parseIdentitiesAnswer(resp)
}

func (a *filterAgent) handleRequestIdentities() ([]byte, error) {
	localKeys, err := a.localIdentities()
	if err != nil {
		return nil, err
	}

	out := make([]agentIdentity, 0, len(localKeys)+len(a.ordered))
	seen := make(map[string]struct{}, len(localKeys))
	for _, k := range localKeys {
		out = append(out, k)
		seen[string(k.blob)] = struct{}{}
	}

	if len(a.ordered) == 0 {
		return marshalIdentitiesAnswer(out), nil
	}

	upResp, err := a.upstream.exchange([]byte{agentRequestIdentities})
	if err != nil {
		if len(out) > 0 {
			log.Printf("upstream list: %v", err)
			return marshalIdentitiesAnswer(out), nil
		}
		return nil, err
	}

	upKeys, err := parseIdentitiesAnswer(upResp)
	if err != nil {
		if len(out) > 0 {
			log.Printf("upstream list parse: %v", err)
			return marshalIdentitiesAnswer(out), nil
		}
		return nil, err
	}

	byBlob := make(map[string]agentIdentity, len(upKeys))
	for _, k := range upKeys {
		byBlob[string(k.blob)] = k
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
			comment = k.comment
		}

		out = append(out, agentIdentity{
			blob:    k.blob,
			comment: comment,
		})
	}

	return marshalIdentitiesAnswer(out), nil
}

func (a *filterAgent) handleSignRequest(req []byte) ([]byte, error) {
	keyBlob, rest, ok := readSSHString(req[1:])
	if !ok {
		return nil, errors.New("invalid sign request key blob")
	}
	_, rest, ok = readSSHString(rest)
	if !ok || len(rest) != 4 {
		return nil, errors.New("invalid sign request payload")
	}
	flags := binary.BigEndian.Uint32(rest)

	localKeys, err := a.localIdentities()
	if err != nil {
		return nil, err
	}
	for _, k := range localKeys {
		if bytes.Equal(k.blob, keyBlob) {
			comment := k.comment
			if comment == "" {
				comment = fingerprintSHA256(keyBlob)
			}
			if err := a.authorize(keyBlob, comment, flags); err != nil {
				return nil, err
			}
			return a.signWithTarget("local", a.local, req, keyBlob, flags)
		}
	}

	if !a.isAllowedBlob(keyBlob) {
		return nil, errors.New("key not allowed")
	}

	if err := a.authorize(keyBlob, a.commentForBlob(keyBlob), flags); err != nil {
		return nil, err
	}
	return a.signWithTarget("upstream", a.upstream, req, keyBlob, flags)
}

func (a *filterAgent) authorize(keyBlob []byte, comment string, flags uint32) error {
	fp := fingerprintSHA256(keyBlob)
	started := time.Now()
	if err := a.auth.Authorize(fp, comment, flags); err != nil {
		return err
	}
	log.Printf("authorize finished after %s flags=%d: %s", time.Since(started).Round(time.Millisecond), flags, fp)
	return nil
}

func (a *filterAgent) signWithTarget(target string, conn *agentConn, req, keyBlob []byte, flags uint32) ([]byte, error) {
	started := time.Now()
	resp, err := conn.exchange(req)
	log.Printf("%s sign finished after %s flags=%d: %s", target, time.Since(started).Round(time.Millisecond), flags, fingerprintSHA256(keyBlob))
	return resp, err
}

func (a *filterAgent) handleExtension(req []byte) []byte {
	extTypeBytes, _, ok := readSSHString(req[1:])
	if !ok {
		return []byte{agentFailure}
	}
	extType := string(extTypeBytes)

	if a.hideSessionBind && extType == opensshSessionBindExt {
		log.Printf("dropped extension: %s", extType)
		return []byte{agentSuccess}
	}

	if a.upstream.path != "" {
		resp, err := a.upstream.exchange(req)
		if err == nil {
			return resp
		}
		log.Printf("upstream extension %s: %v", extType, err)
	}

	resp, err := a.local.exchange(req)
	if err != nil {
		return []byte{agentFailure}
	}
	return resp
}

func (a *filterAgent) isAllowedBlob(blob []byte) bool {
	_, ok := a.allowed[string(blob)]
	return ok
}

func (a *filterAgent) commentForBlob(blob []byte) string {
	s := string(blob)
	for _, k := range a.ordered {
		if k.blob == s {
			if k.comment != "" {
				return k.comment
			}
			break
		}
	}
	return fingerprintSHA256(blob)
}

func fingerprintSHA256(blob []byte) string {
	sum := sha256.Sum256(blob)
	return "SHA256:" + base64.RawStdEncoding.EncodeToString(sum[:])
}

func exchangeAgentFrame(rw io.ReadWriter, req []byte) ([]byte, error) {
	if err := writeAgentFrame(rw, req); err != nil {
		return nil, err
	}
	return readAgentFrame(rw)
}

func readAgentFrame(r io.Reader) ([]byte, error) {
	var lenBuf [4]byte
	if _, err := io.ReadFull(r, lenBuf[:]); err != nil {
		return nil, err
	}
	n := binary.BigEndian.Uint32(lenBuf[:])
	if n == 0 {
		return nil, errors.New("agent: request size is 0")
	}
	if n > maxAgentMessageBytes {
		return nil, fmt.Errorf("agent: message too large: %d", n)
	}
	buf := make([]byte, n)
	if _, err := io.ReadFull(r, buf); err != nil {
		return nil, err
	}
	return buf, nil
}

func writeAgentFrame(w io.Writer, payload []byte) error {
	if len(payload) > maxAgentMessageBytes {
		return fmt.Errorf("agent: reply too large: %d", len(payload))
	}
	frame := make([]byte, 4+len(payload))
	binary.BigEndian.PutUint32(frame[:4], uint32(len(payload)))
	copy(frame[4:], payload)
	_, err := w.Write(frame)
	return err
}

func readSSHString(b []byte) ([]byte, []byte, bool) {
	if len(b) < 4 {
		return nil, nil, false
	}
	n := binary.BigEndian.Uint32(b[:4])
	if uint64(n) > uint64(len(b)-4) {
		return nil, nil, false
	}
	return b[4 : 4+n], b[4+n:], true
}

func appendSSHString(dst, s []byte) []byte {
	var lenBuf [4]byte
	binary.BigEndian.PutUint32(lenBuf[:], uint32(len(s)))
	dst = append(dst, lenBuf[:]...)
	return append(dst, s...)
}

func parseIdentitiesAnswer(resp []byte) ([]agentIdentity, error) {
	if len(resp) == 0 {
		return nil, errors.New("empty agent response")
	}
	if resp[0] == agentFailure {
		return nil, errors.New("agent returned failure")
	}
	if len(resp) < 5 || resp[0] != agentIdentitiesAnswer {
		return nil, fmt.Errorf("unexpected agent opcode %d", resp[0])
	}
	count := binary.BigEndian.Uint32(resp[1:5])
	rest := resp[5:]
	if uint64(count) > uint64(len(rest)/8) {
		return nil, fmt.Errorf("invalid identity count: %d", count)
	}

	out := make([]agentIdentity, 0, count)
	for i := uint32(0); i < count; i++ {
		var (
			blob    []byte
			comment []byte
			ok      bool
		)
		blob, rest, ok = readSSHString(rest)
		if !ok {
			return nil, errors.New("truncated identity blob")
		}
		comment, rest, ok = readSSHString(rest)
		if !ok {
			return nil, errors.New("truncated identity comment")
		}
		out = append(out, agentIdentity{
			blob:    blob,
			comment: string(comment),
		})
	}
	return out, nil
}

func marshalIdentitiesAnswer(ids []agentIdentity) []byte {
	out := make([]byte, 5, 5+len(ids)*64)
	out[0] = agentIdentitiesAnswer
	binary.BigEndian.PutUint32(out[1:5], uint32(len(ids)))
	for _, id := range ids {
		out = appendSSHString(out, id.blob)
		out = appendSSHString(out, []byte(id.comment))
	}
	return out
}
