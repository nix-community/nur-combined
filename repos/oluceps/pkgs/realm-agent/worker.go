package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"os"
	"sync"
	"syscall"
	"time"

	"github.com/cilium/ebpf"
	"golang.org/x/sys/unix"
)

const workerListenerCount = 2 + 2*dnsSlots // TCP and UDP DNS, on both address families.

func dupListenerFD(conn syscall.Conn) (int, error) {
	raw, err := conn.SyscallConn()
	if err != nil {
		return -1, err
	}
	var dupFD int
	var dupErr error
	if err := raw.Control(func(fd uintptr) {
		dupFD, dupErr = unix.FcntlInt(fd, unix.F_DUPFD_CLOEXEC, 0)
	}); err != nil {
		return -1, err
	}
	if dupErr != nil {
		return -1, dupErr
	}
	return dupFD, nil
}

func workerReadySocket() (*net.UnixConn, *os.File, error) {
	pair, err := unix.Socketpair(unix.AF_UNIX, unix.SOCK_SEQPACKET|unix.SOCK_CLOEXEC, 0)
	if err != nil {
		return nil, nil, err
	}
	parent := os.NewFile(uintptr(pair[0]), "worker-ready-parent")
	defer parent.Close()
	child := os.NewFile(uintptr(pair[1]), "worker-ready-child")
	conn, err := net.FileConn(parent)
	if err != nil {
		child.Close()
		return nil, nil, err
	}
	return conn.(*net.UnixConn), child, nil
}

// Transfer a reference to every listener so an exited worker cannot release
// its ports while the controller's BPF links still point at them.
func sendWorkerReady(ready *os.File, tcp []*net.TCPListener, udp []*net.UDPConn) error {
	var listeners []syscall.Conn
	for _, l := range tcp {
		listeners = append(listeners, l)
	}
	for _, l := range udp {
		listeners = append(listeners, l)
	}
	fds := make([]int, 0, len(listeners))
	defer func() { closeFDs(fds) }()
	for _, l := range listeners {
		fd, err := dupListenerFD(l)
		if err != nil {
			return err
		}
		fds = append(fds, fd)
	}
	return unix.Sendmsg(int(ready.Fd()), []byte("READY\n"), unix.UnixRights(fds...), nil, unix.MSG_NOSIGNAL)
}

func receiveWorkerReady(conn *net.UnixConn) ([]int, error) {
	var message [6]byte
	oob := make([]byte, unix.CmsgSpace(4*workerListenerCount))
	n, oobn, flags, _, err := conn.ReadMsgUnix(message[:], oob)
	if err != nil {
		return nil, err
	}
	messages, err := unix.ParseSocketControlMessage(oob[:oobn])
	if err != nil {
		return nil, err
	}
	var fds []int
	for _, control := range messages {
		rights, err := unix.ParseUnixRights(&control)
		if err != nil {
			continue
		}
		fds = append(fds, rights...)
	}
	if flags&(unix.MSG_TRUNC|unix.MSG_CTRUNC) != 0 || string(message[:n]) != "READY\n" || len(fds) != workerListenerCount {
		closeFDs(fds)
		return nil, errors.New("invalid worker readiness response")
	}
	return fds, nil
}

func connectionIdentity(c *net.TCPConn) (connectionKey, error) {
	var k connectionKey
	var inner error
	raw, e := c.SyscallConn()
	if e != nil {
		return k, e
	}
	e = raw.Control(func(fd uintptr) {
		k.Netns, inner = unix.GetsockoptUint64(int(fd), unix.SOL_SOCKET, unix.SO_NETNS_COOKIE)
	})
	if e != nil {
		return k, e
	}
	if inner != nil {
		return k, inner
	}
	remote := c.RemoteAddr().(*net.TCPAddr)
	local := c.LocalAddr().(*net.TCPAddr)
	k.SourcePort = uint32(remote.Port)
	k.ProxyPort = uint32(local.Port)
	if ip := remote.IP.To4(); ip != nil {
		k.Family = unix.AF_INET
		copy(k.Source[:4], ip)
	} else {
		k.Family = unix.AF_INET6
		copy(k.Source[:], remote.IP.To16())
	}
	return k, nil
}

func originalDestination(m *ebpf.Map, c *net.TCPConn) (destination, error) {
	k, e := connectionIdentity(c)
	if e != nil {
		return destination{}, e
	}
	var d destination
	// The active-established callback and accept can run on different CPUs.
	// Never forward if the reverse mapping is missing or has been evicted.
	for i := 0; i < 20; i++ {
		e = m.Lookup(&k, &d)
		if e == nil {
			return d, nil
		}
		if !errors.Is(e, ebpf.ErrKeyNotExist) {
			return d, e
		}
		time.Sleep(time.Millisecond)
	}
	return d, fmt.Errorf("no original destination for %s: %w", c.RemoteAddr(), e)
}

func runWorker(ctx context.Context) error {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	lease := os.NewFile(7, "parent-liveness")
	defer lease.Close()
	go func() { _, _ = io.Copy(io.Discard, lease); cancel() }()
	configFile := os.NewFile(6, "worker-config")
	defer configFile.Close()
	var wc workerConfiguration
	if e := json.NewDecoder(configFile).Decode(&wc); e != nil {
		return e
	}
	w := wc.Workload
	if e := w.validate(); e != nil {
		return e
	}
	m, e := ebpf.NewMapFromFD(4)
	if e != nil {
		return e
	}
	defer m.Close()
	ready := os.NewFile(5, "worker-ready")
	defer ready.Close()
	if os.Geteuid() == 0 {
		return errors.New("worker must not run as root")
	}
	if e := unix.Prctl(unix.PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0); e != nil {
		return e
	}
	if e := unix.Prctl(unix.PR_SET_DUMPABLE, 0, 0, 0, 0); e != nil {
		return e
	}
	interfaces, e := net.Interfaces()
	if e != nil {
		return e
	}
	for _, iface := range interfaces {
		if fallbackTunnelKinds[iface.Name] != "" && iface.Flags&net.FlagUp == 0 {
			addresses, err := iface.Addrs()
			if err == nil && len(addresses) == 0 {
				continue // Controller also checked the tunnel's kind and endpoints.
			}
		}
		if iface.Flags&net.FlagLoopback == 0 && iface.Name != "realm0" {
			return fmt.Errorf("refusing namespace with non-loopback interface %s", iface.Name)
		}
	}
	r := newResolver(w)
	r.ctx = ctx
	servers, e := startDNS(r, w.DNSBase)
	if e != nil {
		return e
	}
	defer servers.Close()
	var listeners []*net.TCPListener
	var active sync.Map
	defer func() {
		cancel()
		for _, l := range listeners {
			l.Close()
		}
		active.Range(func(k, v interface{}) bool { k.(net.Conn).Close(); return true })
	}()
	for _, network := range []string{"tcp4", "tcp6"} {
		host := "127.0.0.1"
		if network == "tcp6" {
			host = "::1"
		}
		l, e := net.ListenTCP(network, &net.TCPAddr{IP: net.ParseIP(host), Port: int(w.TCPPort)})
		if e != nil {
			return e
		}
		listeners = append(listeners, l)
	}
	limit := make(chan struct{}, w.MaxConnections)
	for _, l := range listeners {
		go func(l *net.TCPListener) {
			for {
				c, e := l.AcceptTCP()
				if e != nil {
					return
				}
				select {
				case limit <- struct{}{}:
				default:
					c.Close()
					continue
				}
				active.Store(c, true)
				go func() {
					defer func() { active.Delete(c); <-limit; c.Close() }()
					d, e := originalDestination(m, c)
					if e != nil {
						slog.Warn("reject unassociated connection", "workload", w.Name, "error", e)
						return
					}
					a, e := d.addr()
					if e != nil {
						return
					}
					if a.Port() == 53 {
						r.tcp(c)
						return
					}
					socket, e := w.target(a)
					if e != nil {
						slog.Warn("deny destination", "workload", w.Name, "target", a, "error", e)
						return
					}
					var upstream net.Conn
					if socket == w.InternetSocket {
						upstream, e = dialTunnel(ctx, socket, a.String())
					} else {
						dialer := net.Dialer{Timeout: 10 * time.Second}
						upstream, e = dialer.DialContext(ctx, "unix", socket)
					}
					if e != nil {
						slog.Warn("egress failed", "workload", w.Name, "target", a, "error", e)
						return
					}
					active.Store(upstream, true)
					defer active.Delete(upstream)
					slog.Debug("forward", "workload", w.Name, "target", a)
					splice(c, upstream)
				}()
			}
		}(l)
	}
	if e = sendWorkerReady(ready, listeners, servers.conns); e != nil {
		return fmt.Errorf("publish worker listeners: %w", e)
	}
	ready.Close()
	<-ctx.Done()
	return nil
}
