//go:build !(darwin && !ios && cgo) && !linux && !android

package route

import "github.com/sagernet/sing/common/winpowrprof"

func newPlatformPowerListener(callback winpowrprof.EventCallback) (winpowrprof.EventListener, error) {
	return winpowrprof.NewEventListener(callback)
}
