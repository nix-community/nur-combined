//go:build linux || android

package redirect

import (
	"context"
	"encoding/binary"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"testing"
	"time"

	"github.com/sagernet/sing-box/option"
	R "github.com/sagernet/sing-box/route/rule"

	"golang.org/x/sys/unix"
)

func TestBuildIPv4PortUnreachable(t *testing.T) {
	src := [4]byte{192, 0, 2, 10}
	dst := [4]byte{198, 51, 100, 44}
	packet := buildIPv4PortUnreachable(src, dst, 49152, 443)

	if packet[0] != icmpDestUnreachable || packet[1] != icmpPortUnreachable {
		t.Fatalf("unexpected ICMP type/code: %d/%d", packet[0], packet[1])
	}
	if got := finishChecksum(onesComplementSum(0, packet[:])); got != 0 {
		t.Fatalf("invalid ICMP checksum residual: 0x%04x", got)
	}
	if got := finishChecksum(onesComplementSum(0, packet[8:28])); got != 0 {
		t.Fatalf("invalid inner IPv4 checksum residual: 0x%04x", got)
	}
	if packet[8] != 0x45 || binary.BigEndian.Uint16(packet[10:12]) != 28 || packet[16] != 64 || packet[17] != unix.IPPROTO_UDP {
		t.Fatalf("unexpected inner IPv4 header: %x", packet[8:20])
	}
	if [4]byte(packet[20:24]) != src || [4]byte(packet[24:28]) != dst {
		t.Fatalf("unexpected inner IPv4 addresses: src=%v dst=%v", packet[20:24], packet[24:28])
	}
	if got := binary.BigEndian.Uint16(packet[28:30]); got != 49152 {
		t.Fatalf("unexpected sport: %d", got)
	}
	if got := binary.BigEndian.Uint16(packet[30:32]); got != 443 {
		t.Fatalf("unexpected dport: %d", got)
	}
	if got := binary.BigEndian.Uint16(packet[32:34]); got != 8 {
		t.Fatalf("unexpected UDP length: %d", got)
	}
	if got := binary.BigEndian.Uint16(packet[34:36]); got != 0 {
		t.Fatalf("unexpected UDP checksum: 0x%04x", got)
	}
}

func TestBuildIPv6PortUnreachable(t *testing.T) {
	src := netip.MustParseAddr("2001:db8::10").As16()
	dst := netip.MustParseAddr("2001:db8::44").As16()
	packet := buildIPv6PortUnreachable(src, dst, 50000, 443)

	if packet[0] != icmp6DestUnreachable || packet[1] != icmp6PortUnreachable {
		t.Fatalf("unexpected ICMPv6 type/code: %d/%d", packet[0], packet[1])
	}
	if got := binary.BigEndian.Uint16(packet[2:4]); got != 0 {
		t.Fatalf("expected zero outer ICMPv6 checksum for kernel fill, got 0x%04x", got)
	}
	if packet[8] != 0x60 || binary.BigEndian.Uint16(packet[12:14]) != 8 || packet[14] != unix.IPPROTO_UDP || packet[15] != 64 {
		t.Fatalf("unexpected inner IPv6 header: %x", packet[8:16])
	}
	if [16]byte(packet[16:32]) != src || [16]byte(packet[32:48]) != dst {
		t.Fatalf("unexpected inner IPv6 addresses")
	}
	var pseudo [40]byte
	copy(pseudo[0:16], src[:])
	copy(pseudo[16:32], dst[:])
	binary.BigEndian.PutUint32(pseudo[32:36], 8)
	pseudo[39] = unix.IPPROTO_UDP
	sum := onesComplementSum(0, pseudo[:])
	sum = onesComplementSum(sum, packet[48:56])
	if got := finishChecksum(sum); got != 0 {
		t.Fatalf("invalid IPv6 UDP checksum residual: 0x%04x", got)
	}

	// Verify RFC 8200 zero-to-0xFFFF conversion directly
	var udpZero [8]byte
	var zeroAddr [16]byte
	binary.BigEndian.PutUint16(udpZero[0:2], 0xFFDE)
	binary.BigEndian.PutUint16(udpZero[4:6], 8)
	if got := udp6Checksum(zeroAddr, zeroAddr, udpZero[:]); got != 0xFFFF {
		t.Fatalf("expected 0xFFFF for zero IPv6 UDP checksum, got 0x%04x", got)
	}
}

func TestShouldSendRejectICMPFiltering(t *testing.T) {
	v4Src := netip.MustParseAddrPort("127.0.0.1:40000")
	v4Dst := netip.MustParseAddrPort("127.0.0.2:443")
	v6Src := netip.MustParseAddrPort("[::1]:40000")
	v6Dst := netip.MustParseAddrPort("[::1]:443")

	cases := []struct {
		name string
		src  netip.AddrPort
		dst  netip.AddrPort
		want bool
	}{
		{"validIPv4", v4Src, v4Dst, true},
		{"validIPv6", v6Src, v6Dst, true},
		{"unmapsV4Mapped", netip.MustParseAddrPort("[::ffff:127.0.0.1]:40000"), v4Dst, true},
		{"invalidSrc", netip.AddrPort{}, v4Dst, false},
		{"familyMismatch", v4Src, v6Dst, false},
		{"zeroSrcPort", netip.MustParseAddrPort("127.0.0.1:0"), v4Dst, false},
		{"zeroDstPort", v4Src, netip.MustParseAddrPort("127.0.0.2:0"), false},
		{"srcMulticast", netip.MustParseAddrPort("224.0.0.1:40000"), v4Dst, false},
		{"dstMulticastV4", v4Src, netip.MustParseAddrPort("239.255.255.250:1900"), false},
		{"dstMulticastV6", v6Src, netip.MustParseAddrPort("[ff02::1]:5353"), false},
		{"srcUnspecifiedV4", netip.MustParseAddrPort("0.0.0.0:40000"), v4Dst, false},
		{"dstUnspecifiedV6", v6Src, netip.MustParseAddrPort("[::]:443"), false},
		{"dstLimitedBroadcast", v4Src, netip.MustParseAddrPort("255.255.255.255:67"), false},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			if _, _, got := shouldSendRejectICMP(tc.src, tc.dst); got != tc.want {
				t.Fatalf("shouldSendRejectICMP(%v, %v) = %v, want %v", tc.src, tc.dst, got, tc.want)
			}
		})
	}

	// Link-local IPv6 without a zone must exit before opening or caching any raw socket
	sender := newTProxyICMPSender(context.Background(), option.ListenOptions{})
	defer sender.close()
	sender.send(netip.MustParseAddrPort("[fe80::1]:40000"), netip.MustParseAddrPort("[fe80::2]:443"), &R.RejectedError{Cause: R.ErrReset})
	if sender.fd6 >= 0 || sender.windowCount != 0 {
		t.Fatalf("expected missing link-local zone to skip send, got fd6=%d count=%d", sender.fd6, sender.windowCount)
	}
}

func TestTProxyICMPSenderRateLimit(t *testing.T) {
	sender := newTProxyICMPSender(context.Background(), option.ListenOptions{})
	base := time.Unix(1000, 0)
	for i := range icmpRejectRateLimit {
		if !sender.allowReject(base) {
			t.Fatalf("request %d within limit rejected", i+1)
		}
	}
	if sender.allowReject(base.Add(500 * time.Millisecond)) {
		t.Fatal("request exceeding window limit was allowed")
	}
	if !sender.allowReject(base.Add(icmpRejectRateWindow)) {
		t.Fatal("request after window rollover was rejected")
	}
}

func TestTProxyICMPSenderKernelDelivery(t *testing.T) {
	cases := []struct {
		name         string
		network      string
		localIP      string
		remoteIP     string
		domain       int
		proto        int
		errLevel     int
		errOpt       int
		expectOrigin uint8
		expectType   uint8
		expectCode   uint8
	}{
		{
			name:         "IPv4",
			network:      "udp4",
			localIP:      "127.0.0.1",
			remoteIP:     "127.0.0.2",
			domain:       unix.AF_INET,
			proto:        unix.IPPROTO_ICMP,
			errLevel:     unix.SOL_IP,
			errOpt:       unix.IP_RECVERR,
			expectOrigin: unix.SO_EE_ORIGIN_ICMP,
			expectType:   icmpDestUnreachable,
			expectCode:   icmpPortUnreachable,
		},
		{
			name:         "IPv6",
			network:      "udp6",
			localIP:      "::1",
			remoteIP:     "::1",
			domain:       unix.AF_INET6,
			proto:        unix.IPPROTO_ICMPV6,
			errLevel:     unix.SOL_IPV6,
			errOpt:       unix.IPV6_RECVERR,
			expectOrigin: unix.SO_EE_ORIGIN_ICMP6,
			expectType:   icmp6DestUnreachable,
			expectCode:   icmp6PortUnreachable,
		},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			probeFD, err := unix.Socket(tc.domain, unix.SOCK_RAW|unix.SOCK_CLOEXEC, tc.proto)
			if err != nil {
				if errors.Is(err, unix.EPERM) || errors.Is(err, unix.EACCES) || errors.Is(err, unix.EAFNOSUPPORT) {
					t.Skipf("raw socket unavailable: %v", err)
				}
				t.Fatalf("open raw socket: %v", err)
			}
			_ = unix.Close(probeFD)

			localAddr := &net.UDPAddr{IP: net.ParseIP(tc.localIP), Port: 0}
			remoteAddr := &net.UDPAddr{IP: net.ParseIP(tc.remoteIP), Port: 443}
			conn, err := net.DialUDP(tc.network, localAddr, remoteAddr)
			if err != nil {
				t.Skipf("dial %s loopback unavailable: %v", tc.network, err)
			}
			defer conn.Close()

			rawConn, err := conn.SyscallConn()
			if err != nil {
				t.Fatalf("SyscallConn: %v", err)
			}
			var sockErr error
			if err = rawConn.Control(func(fd uintptr) {
				sockErr = unix.SetsockoptInt(int(fd), tc.errLevel, tc.errOpt, 1)
			}); err != nil || sockErr != nil {
				t.Fatalf("enable RECVERR: err=%v sockErr=%v", err, sockErr)
			}

			sender := newTProxyICMPSender(context.Background(), option.ListenOptions{})
			src := conn.LocalAddr().(*net.UDPAddr).AddrPort()
			dst := conn.RemoteAddr().(*net.UDPAddr).AddrPort()

			// Non-reset closes must stay silent
			for _, silentErr := range []error{nil, R.ErrDrop, fmt.Errorf("wrapped: %w", R.ErrDrop)} {
				sender.send(src, dst, silentErr)
				if recErr := readSocketErrQueue(rawConn, 50*time.Millisecond); recErr != nil {
					t.Fatalf("unexpected ICMP error for %v: %+v", silentErr, recErr)
				}
			}

			// Wrapped R.ErrReset must surface ECONNREFUSED and matching ICMP type/code
			sender.send(src, dst, fmt.Errorf("wrapped: %w", R.ErrReset))
			gotErr := readSocketErrQueue(rawConn, time.Second)
			if gotErr == nil {
				t.Fatal("expected ICMP Port Unreachable in socket error queue")
			}
			if gotErr.Errno != uint32(unix.ECONNREFUSED) {
				t.Fatalf("unexpected errno: got %d, want %d", gotErr.Errno, unix.ECONNREFUSED)
			}
			if gotErr.Origin != tc.expectOrigin || gotErr.Type != tc.expectType || gotErr.Code != tc.expectCode {
				t.Fatalf("unexpected sock_extended_err: %+v", gotErr)
			}

			cachedFD := sender.fd4
			if tc.domain == unix.AF_INET6 {
				cachedFD = sender.fd6
			}
			if cachedFD < 0 {
				t.Fatal("expected raw socket fd to be cached")
			}

			// Confirm socket reuse and that the next UDP read observes ECONNREFUSED
			sender.send(src, dst, &R.RejectedError{Cause: R.ErrReset})
			reusedFD := sender.fd4
			if tc.domain == unix.AF_INET6 {
				reusedFD = sender.fd6
			}
			if reusedFD != cachedFD {
				t.Fatalf("expected cached raw socket reuse: got %d, want %d", reusedFD, cachedFD)
			}
			_ = conn.SetReadDeadline(time.Now().Add(time.Second))
			var buf [16]byte
			_, readErr := conn.Read(buf[:])
			if !errors.Is(readErr, unix.ECONNREFUSED) {
				t.Fatalf("expected ECONNREFUSED from connected UDP read, got %v", readErr)
			}

			if err = sender.close(); err != nil {
				t.Fatalf("close sender: %v", err)
			}
			if sender.fd4 != -1 || sender.fd6 != -1 || !sender.closed {
				t.Fatalf("expected closed sender with cleared fds, got closed=%v fd4=%d fd6=%d", sender.closed, sender.fd4, sender.fd6)
			}
		})
	}
}

func readSocketErrQueue(rawConn interface{ Control(func(uintptr)) error }, wait time.Duration) *unix.SockExtendedErr {
	deadline := time.Now().Add(wait)
	var (
		data [64]byte
		oob  [256]byte
	)
	for {
		var (
			oobLen int
			recErr error
		)
		_ = rawConn.Control(func(fd uintptr) {
			_, oobLen, _, _, recErr = unix.Recvmsg(int(fd), data[:], oob[:], unix.MSG_ERRQUEUE|unix.MSG_DONTWAIT)
		})
		if recErr == nil {
			msgs, err := unix.ParseSocketControlMessage(oob[:oobLen])
			if err != nil {
				return nil
			}
			for _, msg := range msgs {
				if (msg.Header.Level == unix.SOL_IP && msg.Header.Type == unix.IP_RECVERR) ||
					(msg.Header.Level == unix.SOL_IPV6 && msg.Header.Type == unix.IPV6_RECVERR) {
					if len(msg.Data) >= 8 {
						return &unix.SockExtendedErr{
							Errno:  binary.NativeEndian.Uint32(msg.Data[0:4]),
							Origin: msg.Data[4],
							Type:   msg.Data[5],
							Code:   msg.Data[6],
						}
					}
				}
			}
			return nil
		}
		if !errors.Is(recErr, unix.EAGAIN) || time.Now().After(deadline) {
			return nil
		}
		time.Sleep(5 * time.Millisecond)
	}
}
