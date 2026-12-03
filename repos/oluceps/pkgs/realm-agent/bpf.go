package main

import (
	"bytes"
	_ "embed"
	"errors"
	"fmt"
	"net/netip"
	"os"

	"github.com/cilium/ebpf"
	"github.com/cilium/ebpf/link"
	"golang.org/x/sys/unix"
)

//go:embed bpf/realm_bpf.o
var bpfObject []byte

type connectionKey struct {
	Netns                              uint64
	Family, SourcePort, ProxyPort, Pad uint32
	Source                             [16]byte
}

type destination struct {
	Cookie, Created uint64
	Family, Port    uint32
	Address         [16]byte
}

func (d destination) addr() (netip.AddrPort, error) {
	var ip netip.Addr
	switch d.Family {
	case 2:
		ip = netip.AddrFrom4([4]byte(d.Address[:4]))
	case 10:
		ip = netip.AddrFrom16(d.Address).Unmap()
	default:
		return netip.AddrPort{}, fmt.Errorf("unknown address family %d", d.Family)
	}
	if d.Port == 0 || d.Port > 65535 {
		return netip.AddrPort{}, errors.New("invalid destination port")
	}
	return netip.AddrPortFrom(ip, uint16(d.Port)), nil
}

type capture struct {
	collection  *ebpf.Collection
	links       []*link.RawLink
	listenerFDs []int
}

func (c *capture) Close() {
	for i := len(c.links) - 1; i >= 0; i-- {
		_ = c.links[i].Close()
	}
	if c.collection != nil {
		c.collection.Close()
	}
	// Keep the ports reserved until all redirects have been detached, even
	// if the worker has already exited.
	closeFDs(c.listenerFDs)
}

func loadCapture(tcpPort, dnsBase uint16) (*capture, error) {
	spec, err := ebpf.LoadCollectionSpecFromReader(bytes.NewReader(bpfObject))
	if err != nil {
		return nil, err
	}
	if err = spec.RewriteConstants(map[string]interface{}{"tcp_port": tcpPort, "dns_base": dnsBase}); err != nil {
		return nil, err
	}
	coll, err := ebpf.NewCollection(spec)
	if err != nil {
		return nil, fmt.Errorf("load BPF: %w", err)
	}
	return &capture{collection: coll}, nil
}

func (c *capture) attach(cgroup *os.File) error {
	hooks := []struct {
		name string
		kind ebpf.AttachType
	}{
		{"handle_sockops", ebpf.AttachCGroupSockOps},
		{"getpeer4", ebpf.AttachCgroupInet4GetPeername}, {"getpeer6", ebpf.AttachCgroupInet6GetPeername},
		{"recvmsg4", ebpf.AttachCGroupUDP4Recvmsg}, {"recvmsg6", ebpf.AttachCGroupUDP6Recvmsg},
		{"sendmsg4", ebpf.AttachCGroupUDP4Sendmsg}, {"sendmsg6", ebpf.AttachCGroupUDP6Sendmsg},
		{"connect4", ebpf.AttachCGroupInet4Connect}, {"connect6", ebpf.AttachCGroupInet6Connect},
	}
	for _, h := range hooks {
		// A kernel-owned link detaches when its last FD closes. The legacy
		// cgroup attachment would survive an unexpected controller exit.
		l, e := link.AttachRawLink(link.RawLinkOptions{
			Target:  int(cgroup.Fd()),
			Attach:  h.kind,
			Program: c.collection.Programs[h.name],
		})
		if e != nil {
			return fmt.Errorf("attach %s: %w", h.name, e)
		}
		c.links = append(c.links, l)
	}
	return nil
}

func closeFDs(fds []int) {
	for _, fd := range fds {
		_ = unix.Close(fd)
	}
}
