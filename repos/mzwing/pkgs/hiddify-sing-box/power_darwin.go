//go:build darwin && !ios && cgo

package route

/*
#cgo LDFLAGS: -framework IOKit -framework CoreFoundation
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOMessage.h>
#include <IOKit/pwr_mgt/IOPMLib.h>
#include <stdint.h>
#include <stdlib.h>

extern void singBoxDarwinPowerEvent(uintptr_t handle, int kind);

typedef struct {
	io_connect_t rootPort;
	IONotificationPortRef notifyPort;
	io_object_t notifier;
	CFRunLoopRef runLoop;
	CFRunLoopObserverRef entryObserver;
	uintptr_t handle;
} darwinPowerContext;

static void darwinSleepCallback(void *refcon, io_service_t service, natural_t messageType, void *messageArgument) {
	(void)service;
	darwinPowerContext *ctx = (darwinPowerContext *)refcon;
	switch (messageType) {
	case kIOMessageCanSystemSleep:
		IOAllowPowerChange(ctx->rootPort, (intptr_t)messageArgument);
		break;
	case kIOMessageSystemWillSleep:
		singBoxDarwinPowerEvent(ctx->handle, 0);
		IOAllowPowerChange(ctx->rootPort, (intptr_t)messageArgument);
		break;
	case kIOMessageSystemHasPoweredOn:
		singBoxDarwinPowerEvent(ctx->handle, 1);
		break;
	default:
		break;
	}
}

static void darwinLoopEntryCallback(CFRunLoopObserverRef observer, CFRunLoopActivity activity, void *info) {
	(void)observer;
	(void)activity;
	darwinPowerContext *ctx = (darwinPowerContext *)info;
	singBoxDarwinPowerEvent(ctx->handle, 2);
}

static void darwinPowerCleanup(darwinPowerContext *ctx) {
	if (ctx->entryObserver != NULL) {
		CFRunLoopRemoveObserver(ctx->runLoop, ctx->entryObserver, kCFRunLoopDefaultMode);
		CFRelease(ctx->entryObserver);
		ctx->entryObserver = NULL;
	}
	CFRunLoopRemoveSource(ctx->runLoop, IONotificationPortGetRunLoopSource(ctx->notifyPort), kCFRunLoopDefaultMode);
	IODeregisterForSystemPower(&ctx->notifier);
	IOServiceClose(ctx->rootPort);
	IONotificationPortDestroy(ctx->notifyPort);
	CFRelease(ctx->runLoop);
	free(ctx);
}

static darwinPowerContext *darwinPowerStart(uintptr_t handle) {
	darwinPowerContext *ctx = (darwinPowerContext *)calloc(1, sizeof(darwinPowerContext));
	if (ctx == NULL) {
		return NULL;
	}
	ctx->handle = handle;
	ctx->rootPort = IORegisterForSystemPower(ctx, &ctx->notifyPort, darwinSleepCallback, &ctx->notifier);
	if (ctx->rootPort == MACH_PORT_NULL) {
		free(ctx);
		return NULL;
	}
	ctx->runLoop = (CFRunLoopRef)CFRetain(CFRunLoopGetCurrent());

	CFRunLoopObserverContext obsCtx = {0, ctx, NULL, NULL, NULL};
	// Signal readiness from inside CFRunLoopRun so Close cannot call CFRunLoopStop before the loop starts
	ctx->entryObserver = CFRunLoopObserverCreate(kCFAllocatorDefault, kCFRunLoopEntry, 0, 0, darwinLoopEntryCallback, &obsCtx);
	if (ctx->entryObserver == NULL) {
		darwinPowerCleanup(ctx);
		return NULL;
	}
	CFRunLoopAddObserver(ctx->runLoop, ctx->entryObserver, kCFRunLoopDefaultMode);
	CFRunLoopAddSource(ctx->runLoop, IONotificationPortGetRunLoopSource(ctx->notifyPort), kCFRunLoopDefaultMode);
	return ctx;
}

static CFRunLoopRef darwinPowerCopyRunLoop(darwinPowerContext *ctx) {
	return (CFRunLoopRef)CFRetain(ctx->runLoop);
}

static void darwinPowerStopAndRelease(CFRunLoopRef rl) {
	CFRunLoopStop(rl);
	CFRelease(rl);
}
*/
import "C"

import (
	"errors"
	"runtime"
	"sync"

	"github.com/sagernet/sing/common/winpowrprof"
)

const (
	darwinPowerEventSuspend = 0
	darwinPowerEventResume  = 1
	darwinPowerEventReady   = 2
)

var (
	darwinPowerMu        sync.Mutex
	darwinPowerNextID    uintptr
	darwinPowerListeners = make(map[uintptr]*darwinPowerListener)
)

type darwinPowerListener struct {
	mu       sync.Mutex
	callback winpowrprof.EventCallback
	handle   uintptr
	runLoop  C.CFRunLoopRef
	ready    chan struct{}
	done     chan struct{}
	sleeping bool
	closed   bool
}

func newPlatformPowerListener(callback winpowrprof.EventCallback) (winpowrprof.EventListener, error) {
	return &darwinPowerListener{
		callback: callback,
	}, nil
}

func registerDarwinPowerListener(listener *darwinPowerListener) uintptr {
	darwinPowerMu.Lock()
	defer darwinPowerMu.Unlock()
	darwinPowerNextID++
	handle := darwinPowerNextID
	darwinPowerListeners[handle] = listener
	return handle
}

func lookupDarwinPowerListener(handle uintptr) *darwinPowerListener {
	darwinPowerMu.Lock()
	defer darwinPowerMu.Unlock()
	return darwinPowerListeners[handle]
}

func unregisterDarwinPowerListener(handle uintptr) {
	darwinPowerMu.Lock()
	defer darwinPowerMu.Unlock()
	delete(darwinPowerListeners, handle)
}

func (l *darwinPowerListener) Start() error {
	l.mu.Lock()
	if l.closed || l.runLoop != nil {
		l.mu.Unlock()
		return nil
	}
	handle := registerDarwinPowerListener(l)
	ready := make(chan struct{})
	done := make(chan struct{})
	l.handle = handle
	l.ready = ready
	l.done = done
	l.mu.Unlock()

	type startResult struct {
		runLoop C.CFRunLoopRef
		err     error
	}
	started := make(chan startResult, 1)

	go func() {
		runtime.LockOSThread()
		defer runtime.UnlockOSThread()

		ctx := C.darwinPowerStart(C.uintptr_t(handle))
		if ctx == nil {
			started <- startResult{err: errors.New("register IOKit power notifications")}
			close(done)
			return
		}
		rl := C.darwinPowerCopyRunLoop(ctx)
		started <- startResult{runLoop: rl}
		C.CFRunLoopRun()
		C.darwinPowerCleanup(ctx)
		close(done)
	}()

	res := <-started
	if res.err != nil {
		unregisterDarwinPowerListener(handle)
		<-done
		return res.err
	}

	l.mu.Lock()
	l.runLoop = res.runLoop
	l.mu.Unlock()

	<-ready
	return nil
}

func (l *darwinPowerListener) Close() error {
	l.mu.Lock()
	if l.closed {
		l.mu.Unlock()
		return nil
	}
	l.closed = true
	handle := l.handle
	rl := l.runLoop
	done := l.done
	l.runLoop = nil
	l.mu.Unlock()

	if handle != 0 {
		unregisterDarwinPowerListener(handle)
	}
	if rl != nil {
		C.darwinPowerStopAndRelease(rl)
	}
	if done != nil {
		<-done
	}
	return nil
}

func (l *darwinPowerListener) handlePowerEvent(kind int) {
	switch kind {
	case darwinPowerEventReady:
		close(l.ready)
	case darwinPowerEventSuspend:
		l.mu.Lock()
		if l.closed || l.sleeping {
			l.mu.Unlock()
			return
		}
		l.sleeping = true
		cb := l.callback
		l.mu.Unlock()
		cb(winpowrprof.EVENT_SUSPEND)
	case darwinPowerEventResume:
		l.mu.Lock()
		if l.closed || !l.sleeping {
			l.mu.Unlock()
			return
		}
		l.sleeping = false
		cb := l.callback
		l.mu.Unlock()
		cb(winpowrprof.EVENT_RESUME)
	}
}

//export singBoxDarwinPowerEvent
func singBoxDarwinPowerEvent(handle C.uintptr_t, kind C.int) {
	if listener := lookupDarwinPowerListener(uintptr(handle)); listener != nil {
		listener.handlePowerEvent(int(kind))
	}
}
