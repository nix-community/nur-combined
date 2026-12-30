//go:build !linux && !android

package redirect

import (
	"context"
	"net/netip"

	"github.com/sagernet/sing-box/option"
)

type tproxyICMPSender struct{}

func newTProxyICMPSender(context.Context, option.ListenOptions) *tproxyICMPSender {
	return &tproxyICMPSender{}
}

func (*tproxyICMPSender) send(netip.AddrPort, netip.AddrPort, error) {}

func (*tproxyICMPSender) close() error {
	return nil
}
