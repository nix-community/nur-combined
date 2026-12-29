//go:build linux || android

package route

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"syscall"
	"time"

	"github.com/sagernet/sing/common/winpowrprof"
)

const (
	powerSocketEnv     = "SING_BOX_POWER_SOCK"
	maxPowerSocketConn = 4
)

type linuxPowerListener struct {
	mu       sync.Mutex
	eventMu  sync.Mutex
	connWG   sync.WaitGroup
	connSem  chan struct{}
	callback winpowrprof.EventCallback
	sockPath string
	sockInfo os.FileInfo
	listener net.Listener
	stop     chan struct{}
	done     chan struct{}
	conns    map[net.Conn]struct{}
	nextSeq  uint64
	lastSeq  uint64
	sleeping bool
	closed   bool
}

// Empty env skips the listener so standalone Linux deployments log no warning
func newPlatformPowerListener(callback winpowrprof.EventCallback) (winpowrprof.EventListener, error) {
	sockPath := strings.TrimSpace(os.Getenv(powerSocketEnv))
	if sockPath == "" {
		return nil, nil
	}
	return &linuxPowerListener{
		callback: callback,
		sockPath: sockPath,
		connSem:  make(chan struct{}, maxPowerSocketConn),
		conns:    make(map[net.Conn]struct{}),
	}, nil
}

func (l *linuxPowerListener) Start() error {
	l.mu.Lock()
	if l.closed || l.listener != nil {
		l.mu.Unlock()
		return nil
	}
	dir := filepath.Dir(l.sockPath)
	if dir != "" && dir != "." {
		if err := os.MkdirAll(dir, 0o700); err != nil {
			l.mu.Unlock()
			return err
		}
	}
	if fi, err := os.Lstat(l.sockPath); err == nil {
		if fi.Mode()&os.ModeSocket == 0 {
			l.mu.Unlock()
			return fmt.Errorf("power socket path %s exists and is not a unix socket", l.sockPath)
		}
		probe, dialErr := net.DialTimeout("unix", l.sockPath, 100*time.Millisecond)
		if dialErr == nil {
			_ = probe.Close()
			l.mu.Unlock()
			return fmt.Errorf("power socket %s is already in use", l.sockPath)
		}
		if !errors.Is(dialErr, syscall.ECONNREFUSED) {
			l.mu.Unlock()
			return fmt.Errorf("probe power socket %s: %w", l.sockPath, dialErr)
		}
		if err := os.Remove(l.sockPath); err != nil && !errors.Is(err, os.ErrNotExist) {
			l.mu.Unlock()
			return err
		}
	} else if !errors.Is(err, os.ErrNotExist) {
		l.mu.Unlock()
		return err
	}

	var lc net.ListenConfig
	lc.Control = func(_, _ string, rc syscall.RawConn) error {
		var ctrlErr error
		if err := rc.Control(func(fd uintptr) {
			// Apply 0600 on the socket FD before bind so the path is never created world-accessible
			ctrlErr = syscall.Fchmod(int(fd), 0o600)
		}); err != nil {
			return err
		}
		return ctrlErr
	}
	ln, err := lc.Listen(context.Background(), "unix", l.sockPath)
	if err != nil {
		l.mu.Unlock()
		return err
	}
	if ul, ok := ln.(*net.UnixListener); ok {
		ul.SetUnlinkOnClose(false)
	}
	sockInfo, statErr := os.Lstat(l.sockPath)
	if statErr != nil {
		_ = ln.Close()
		l.mu.Unlock()
		return statErr
	}
	if err := os.Chmod(l.sockPath, 0o600); err != nil {
		_ = ln.Close()
		removeOwnedSocket(l.sockPath, sockInfo)
		l.mu.Unlock()
		return err
	}

	stop := make(chan struct{})
	done := make(chan struct{})
	l.listener = ln
	l.sockInfo = sockInfo
	l.stop = stop
	l.done = done
	l.mu.Unlock()
	go l.serve(ln, stop, done)
	return nil
}

func (l *linuxPowerListener) Close() error {
	l.mu.Lock()
	if l.closed {
		l.mu.Unlock()
		return nil
	}
	l.closed = true
	ln := l.listener
	stop := l.stop
	done := l.done
	sockPath := l.sockPath
	sockInfo := l.sockInfo
	conns := make([]net.Conn, 0, len(l.conns))
	for conn := range l.conns {
		conns = append(conns, conn)
	}
	l.listener = nil
	l.sockInfo = nil
	l.mu.Unlock()

	if stop != nil {
		close(stop)
	}
	var closeErr error
	if ln != nil {
		closeErr = ln.Close()
	}
	for _, conn := range conns {
		_ = conn.Close()
	}
	if done != nil {
		<-done
	}
	removeOwnedSocket(sockPath, sockInfo)
	return closeErr
}

func removeOwnedSocket(sockPath string, sockInfo os.FileInfo) {
	if sockInfo == nil {
		return
	}
	if curInfo, err := os.Lstat(sockPath); err == nil && os.SameFile(sockInfo, curInfo) {
		_ = os.Remove(sockPath)
	}
}

func (l *linuxPowerListener) isClosed() bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	return l.closed
}

func (l *linuxPowerListener) serve(ln net.Listener, stop, done chan struct{}) {
	defer func() {
		l.connWG.Wait()
		close(done)
	}()
	var backoff time.Duration
	for {
		conn, err := ln.Accept()
		if err != nil {
			if errors.Is(err, net.ErrClosed) || l.isClosed() {
				return
			}
			if backoff == 0 {
				backoff = 5 * time.Millisecond
			} else {
				backoff *= 2
				if backoff > time.Second {
					backoff = time.Second
				}
			}
			timer := time.NewTimer(backoff)
			select {
			case <-timer.C:
			case <-stop:
				timer.Stop()
				return
			}
			continue
		}
		backoff = 0
		select {
		case l.connSem <- struct{}{}:
		case <-stop:
			_ = conn.Close()
			return
		}
		l.mu.Lock()
		if l.closed {
			l.mu.Unlock()
			<-l.connSem
			_ = conn.Close()
			return
		}
		l.conns[conn] = struct{}{}
		l.nextSeq++
		seq := l.nextSeq
		l.connWG.Add(1)
		l.mu.Unlock()
		go l.handleConn(conn, seq)
	}
}

func (l *linuxPowerListener) handleConn(conn net.Conn, seq uint64) {
	defer func() {
		_ = conn.Close()
		l.mu.Lock()
		delete(l.conns, conn)
		l.mu.Unlock()
		<-l.connSem
		l.connWG.Done()
	}()
	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))
	scanner := bufio.NewScanner(io.LimitReader(conn, 1024))
	for scanner.Scan() {
		var sleeping bool
		switch strings.ToLower(strings.TrimSpace(scanner.Text())) {
		case "pause", "suspend":
			sleeping = true
		case "wake", "resume":
			sleeping = false
		default:
			continue
		}
		l.setSleeping(seq, sleeping)
		if _, err := conn.Write([]byte("ok\n")); err != nil {
			return
		}
	}
}

func (l *linuxPowerListener) setSleeping(seq uint64, sleeping bool) {
	l.eventMu.Lock()
	defer l.eventMu.Unlock()
	if l.isClosed() || seq < l.lastSeq {
		return
	}
	l.lastSeq = seq
	if l.sleeping == sleeping {
		return
	}
	l.sleeping = sleeping
	cb := l.callback
	if sleeping {
		cb(winpowrprof.EVENT_SUSPEND)
	} else {
		cb(winpowrprof.EVENT_RESUME)
	}
}
