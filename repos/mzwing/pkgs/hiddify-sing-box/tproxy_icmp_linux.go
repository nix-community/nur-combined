//go:build linux || android

package redirect

import (
	"context"
	"encoding/binary"
	"errors"
	"net"
	"net/netip"
	"sync"
	"time"

	"github.com/sagernet/sing-box/common/listener"
	"github.com/sagernet/sing-box/option"
	R "github.com/sagernet/sing-box/route/rule"

	"golang.org/x/sys/unix"
)

const (
	icmpDestUnreachable  = 3
	icmpPortUnreachable  = 3
	icmp6DestUnreachable = 1
	icmp6PortUnreachable = 4
	defaultQuotedTTL     = 64
	udpHeaderLen         = 8
	// Cap ICMP Port Unreachable emissions per inbound to follow RFC 4443 2.4(f)
	// and prevent no_drop reject rules from driving raw-socket reflection or CPU spikes
	icmpRejectRateLimit  = 50
	icmpRejectRateWindow = time.Second
)

var ipv4LimitedBroadcast = netip.AddrFrom4([4]byte{255, 255, 255, 255})

type tproxyICMPSender struct {
	ctx           context.Context
	listenOptions option.ListenOptions

	access      sync.Mutex
	closed      bool
	fd4         int
	fd6         int
	windowStart time.Time
	windowCount int
}

func newTProxyICMPSender(ctx context.Context, listenOptions option.ListenOptions) *tproxyICMPSender {
	return &tproxyICMPSender{
		ctx:           ctx,
		listenOptions: listenOptions,
		fd4:           -1,
		fd6:           -1,
	}
}

func (s *tproxyICMPSender) close() error {
	s.access.Lock()
	defer s.access.Unlock()
	if s.closed {
		return nil
	}
	s.closed = true
	var firstErr error
	if s.fd4 >= 0 {
		firstErr = unix.Close(s.fd4)
		s.fd4 = -1
	}
	if s.fd6 >= 0 {
		if err := unix.Close(s.fd6); firstErr == nil {
			firstErr = err
		}
		s.fd6 = -1
	}
	return firstErr
}

// TPROXY cannot trigger kernel ICMP Port Unreachable on a closed UDPNatConn, so
// rule rejections carrying R.ErrReset emit it explicitly while R.ErrDrop stays silent.
// onClose receives no UDP payload bytes, so the quoted header represents an empty
// UDP header, which suffices for Linux ECONNREFUSED and MSG_ERRQUEUE tuple matching
func (s *tproxyICMPSender) send(source netip.AddrPort, destination netip.AddrPort, closeErr error) {
	if closeErr == nil || !errors.Is(closeErr, R.ErrReset) {
		return
	}
	srcAddr, dstAddr, ok := shouldSendRejectICMP(source, destination)
	if !ok {
		return
	}
	var zoneID uint32
	if srcAddr.Is6() && srcAddr.IsLinkLocalUnicast() {
		zone := source.Addr().Zone()
		if zone == "" {
			return
		}
		iface, err := net.InterfaceByName(zone)
		if err != nil {
			return
		}
		zoneID = uint32(iface.Index)
	}

	s.access.Lock()
	defer s.access.Unlock()
	if s.closed || !s.allowReject(time.Now()) {
		return
	}
	if srcAddr.Is4() {
		fd, err := s.ensureSocketLocked(false)
		if err != nil {
			return
		}
		src4 := srcAddr.As4()
		payload := buildIPv4PortUnreachable(src4, dstAddr.As4(), source.Port(), destination.Port())
		_ = unix.Sendto(fd, payload[:], 0, &unix.SockaddrInet4{Addr: src4})
		return
	}
	fd, err := s.ensureSocketLocked(true)
	if err != nil {
		return
	}
	src6 := srcAddr.As16()
	payload := buildIPv6PortUnreachable(src6, dstAddr.As16(), source.Port(), destination.Port())
	_ = unix.Sendto(fd, payload[:], 0, &unix.SockaddrInet6{Addr: src6, ZoneId: zoneID})
}

func (s *tproxyICMPSender) allowReject(now time.Time) bool {
	if s.windowStart.IsZero() || now.Sub(s.windowStart) >= icmpRejectRateWindow {
		s.windowStart = now
		s.windowCount = 1
		return true
	}
	if s.windowCount >= icmpRejectRateLimit {
		return false
	}
	s.windowCount++
	return true
}

func (s *tproxyICMPSender) ensureSocketLocked(isIPv6 bool) (int, error) {
	if isIPv6 && s.fd6 >= 0 {
		return s.fd6, nil
	}
	if !isIPv6 && s.fd4 >= 0 {
		return s.fd4, nil
	}
	domain := unix.AF_INET
	proto := unix.IPPROTO_ICMP
	if isIPv6 {
		domain = unix.AF_INET6
		proto = unix.IPPROTO_ICMPV6
	}
	ctx := s.ctx
	if ctx == nil {
		ctx = context.Background()
	}
	fd, err := listener.ListenNetworkNamespace[int](ctx, s.listenOptions.NetNs, func() (int, error) {
		rawFD, err := unix.Socket(domain, unix.SOCK_RAW|unix.SOCK_CLOEXEC, proto)
		if err != nil {
			return -1, err
		}
		if s.listenOptions.RoutingMark != 0 {
			if err = unix.SetsockoptInt(rawFD, unix.SOL_SOCKET, unix.SO_MARK, int(s.listenOptions.RoutingMark)); err != nil {
				_ = unix.Close(rawFD)
				return -1, err
			}
		}
		if s.listenOptions.BindInterface != "" {
			if err = unix.BindToDevice(rawFD, s.listenOptions.BindInterface); err != nil {
				_ = unix.Close(rawFD)
				return -1, err
			}
		}
		return rawFD, nil
	})
	if err != nil {
		return -1, err
	}
	if isIPv6 {
		s.fd6 = fd
	} else {
		s.fd4 = fd
	}
	return fd, nil
}

func shouldSendRejectICMP(source netip.AddrPort, destination netip.AddrPort) (netip.Addr, netip.Addr, bool) {
	srcAddr := source.Addr().Unmap()
	dstAddr := destination.Addr().Unmap()
	if !srcAddr.IsValid() || !dstAddr.IsValid() || source.Port() == 0 || destination.Port() == 0 || srcAddr.Is4() != dstAddr.Is4() {
		return netip.Addr{}, netip.Addr{}, false
	}
	if srcAddr.IsMulticast() || srcAddr.IsUnspecified() || dstAddr.IsMulticast() || dstAddr.IsUnspecified() || dstAddr == ipv4LimitedBroadcast {
		return netip.Addr{}, netip.Addr{}, false
	}
	return srcAddr, dstAddr, true
}

func buildIPv4PortUnreachable(src [4]byte, dst [4]byte, srcPort uint16, dstPort uint16) [36]byte {
	var packet [36]byte
	packet[0] = icmpDestUnreachable
	packet[1] = icmpPortUnreachable

	packet[8] = 0x45
	binary.BigEndian.PutUint16(packet[10:12], 20+udpHeaderLen)
	packet[16] = defaultQuotedTTL
	packet[17] = unix.IPPROTO_UDP
	copy(packet[20:24], src[:])
	copy(packet[24:28], dst[:])
	binary.BigEndian.PutUint16(packet[18:20], finishChecksum(onesComplementSum(0, packet[8:28])))

	binary.BigEndian.PutUint16(packet[28:30], srcPort)
	binary.BigEndian.PutUint16(packet[30:32], dstPort)
	binary.BigEndian.PutUint16(packet[32:34], udpHeaderLen)

	binary.BigEndian.PutUint16(packet[2:4], finishChecksum(onesComplementSum(0, packet[:])))
	return packet
}

func buildIPv6PortUnreachable(src [16]byte, dst [16]byte, srcPort uint16, dstPort uint16) [56]byte {
	var packet [56]byte
	// Leave packet[2:4] zero so the Linux IPv6 raw socket fills the ICMPv6 checksum
	packet[0] = icmp6DestUnreachable
	packet[1] = icmp6PortUnreachable

	packet[8] = 0x60
	binary.BigEndian.PutUint16(packet[12:14], udpHeaderLen)
	packet[14] = unix.IPPROTO_UDP
	packet[15] = defaultQuotedTTL
	copy(packet[16:32], src[:])
	copy(packet[32:48], dst[:])

	binary.BigEndian.PutUint16(packet[48:50], srcPort)
	binary.BigEndian.PutUint16(packet[50:52], dstPort)
	binary.BigEndian.PutUint16(packet[52:54], udpHeaderLen)
	binary.BigEndian.PutUint16(packet[54:56], udp6Checksum(src, dst, packet[48:56]))
	return packet
}

func udp6Checksum(src [16]byte, dst [16]byte, udpHeader []byte) uint16 {
	var pseudo [40]byte
	copy(pseudo[0:16], src[:])
	copy(pseudo[16:32], dst[:])
	binary.BigEndian.PutUint32(pseudo[32:36], uint32(len(udpHeader)))
	pseudo[39] = unix.IPPROTO_UDP
	sum := onesComplementSum(0, pseudo[:])
	sum = onesComplementSum(sum, udpHeader)
	checksum := finishChecksum(sum)
	// RFC 8200 forbids a zero UDP checksum over IPv6; all-ones represents zero
	if checksum == 0 {
		return 0xFFFF
	}
	return checksum
}

func onesComplementSum(sum uint32, data []byte) uint32 {
	for len(data) >= 2 {
		sum += uint32(binary.BigEndian.Uint16(data[:2]))
		data = data[2:]
	}
	if len(data) == 1 {
		sum += uint32(data[0]) << 8
	}
	return sum
}

func finishChecksum(sum uint32) uint16 {
	for sum>>16 != 0 {
		sum = (sum & 0xFFFF) + (sum >> 16)
	}
	return ^uint16(sum)
}
