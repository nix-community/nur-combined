//go:build linux || android

package route

import (
	"bufio"
	"errors"
	"io"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"github.com/sagernet/sing/common/winpowrprof"
)

const powerSocketEnv = "SING_BOX_POWER_SOCK"

type linuxPowerListener struct {
	mu       sync.Mutex
	callback winpowrprof.EventCallback
	sockPath string
	listener net.Listener
	done     chan struct{}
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
		if err := os.MkdirAll(dir, 0o755); err != nil {
			l.mu.Unlock()
			return err
		}
	}
	if err := os.Remove(l.sockPath); err != nil && !errors.Is(err, os.ErrNotExist) {
		l.mu.Unlock()
		return err
	}
	ln, err := net.Listen("unix", l.sockPath)
	if err != nil {
		l.mu.Unlock()
		return err
	}
	if err := os.Chmod(l.sockPath, 0o600); err != nil {
		_ = ln.Close()
		_ = os.Remove(l.sockPath)
		l.mu.Unlock()
		return err
	}
	done := make(chan struct{})
	l.listener = ln
	l.done = done
	l.mu.Unlock()
	go l.serve(ln, done)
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
	done := l.done
	sockPath := l.sockPath
	l.listener = nil
	l.mu.Unlock()
	if ln != nil {
		err := ln.Close()
		_ = os.Remove(sockPath)
		<-done
		return err
	}
	return nil
}

func (l *linuxPowerListener) isClosed() bool {
	l.mu.Lock()
	defer l.mu.Unlock()
	return l.closed
}

func (l *linuxPowerListener) serve(ln net.Listener, done chan struct{}) {
	defer close(done)
	for {
		conn, err := ln.Accept()
		if err != nil {
			if errors.Is(err, net.ErrClosed) || l.isClosed() {
				return
			}
			continue
		}
		l.handleConn(conn)
	}
}

func (l *linuxPowerListener) handleConn(conn net.Conn) {
	defer conn.Close()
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
		l.setSleeping(sleeping)
		if _, err := conn.Write([]byte("ok\n")); err != nil {
			return
		}
	}
}

func (l *linuxPowerListener) setSleeping(sleeping bool) {
	l.mu.Lock()
	if l.closed || l.sleeping == sleeping {
		l.mu.Unlock()
		return
	}
	l.sleeping = sleeping
	cb := l.callback
	l.mu.Unlock()
	if sleeping {
		cb(winpowrprof.EVENT_SUSPEND)
	} else {
		cb(winpowrprof.EVENT_RESUME)
	}
}
