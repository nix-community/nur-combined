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

static darwinPowerContext *darwinPowerOpen(uintptr_t handle) {
	darwinPowerContext *ctx = (darwinPowerContext *)calloc(1, sizeof(darwinPowerContext));
	if (ctx == NULL) {
		return NULL;
	}
	ctx->handle = handle;
	ctx->rootPort = IORegisterForSystemPower(ctx, &ctx->notifyPort, darwinSleepCallback, &ctx->notifier);
	if (ctx->rootPort == IO_OBJECT_NULL) {
		free(ctx);
		return NULL;
	}
	return ctx;
}

static void darwinPowerClose(darwinPowerContext *ctx) {
	IODeregisterForSystemPower(&ctx->notifier);
	IOServiceClose(ctx->rootPort);
	IONotificationPortDestroy(ctx->notifyPort);
	free(ctx);
}

static int darwinPowerAttachRunLoop(darwinPowerContext *ctx) {
	ctx->runLoop = (CFRunLoopRef)CFRetain(CFRunLoopGetCurrent());
	CFRunLoopObserverContext obsCtx = {0, ctx, NULL, NULL, NULL};
	// Signal readiness from inside CFRunLoopRun so Close cannot call CFRunLoopStop before the loop starts
	ctx->entryObserver = CFRunLoopObserverCreate(kCFAllocatorDefault, kCFRunLoopEntry, 0, 0, darwinLoopEntryCallback, &obsCtx);
	if (ctx->entryObserver == NULL) {
		CFRelease(ctx->runLoop);
		ctx->runLoop = NULL;
		return 0;
	}
	CFRunLoopAddObserver(ctx->runLoop, ctx->entryObserver, kCFRunLoopDefaultMode);
	CFRunLoopAddSource(ctx->runLoop, IONotificationPortGetRunLoopSource(ctx->notifyPort), kCFRunLoopDefaultMode);
	return 1;
}

static void darwinPowerStopRunLoop(darwinPowerContext *ctx) {
	CFRunLoopStop(ctx->runLoop);
}

static void darwinPowerTeardownAndClose(darwinPowerContext *ctx) {
	if (ctx->entryObserver != NULL) {
		CFRunLoopRemoveObserver(ctx->runLoop, ctx->entryObserver, kCFRunLoopDefaultMode);
		CFRelease(ctx->entryObserver);
		ctx->entryObserver = NULL;
	}
	CFRunLoopRemoveSource(ctx->runLoop, IONotificationPortGetRunLoopSource(ctx->notifyPort), kCFRunLoopDefaultMode);
	CFRelease(ctx->runLoop);
	ctx->runLoop = NULL;
	darwinPowerClose(ctx);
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
	ctx      *C.darwinPowerContext
	ready    chan struct{}
	done     chan struct{}
	running  bool
	sleeping bool
	closed   bool
}

func newPlatformPowerListener(callback winpowrprof.EventCallback) (winpowrprof.EventListener, error) {
	listener := &darwinPowerListener{
		callback: callback,
	}
	handle := registerDarwinPowerListener(listener)
	// Register with IOKit here because route/network treats initialization errors as non-fatal warnings in sandboxed environments
	ctx := C.darwinPowerOpen(C.uintptr_t(handle))
	if ctx == nil {
		unregisterDarwinPowerListener(handle)
		return nil, errors.New("register IOKit power notifications")
	}
	listener.handle = handle
	listener.ctx = ctx
	return listener, nil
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
	if l.closed || l.running || l.ctx == nil {
		l.mu.Unlock()
		return nil
	}
	ready := make(chan struct{})
	done := make(chan struct{})
	attachErr := make(chan error, 1)
	l.ready = ready
	l.done = done
	ctx := l.ctx
	handle := l.handle

	go func() {
		runtime.LockOSThread()
		defer runtime.UnlockOSThread()

		if C.darwinPowerAttachRunLoop(ctx) == 0 {
			attachErr <- errors.New("attach IOKit power run loop")
			close(done)
			return
		}
		attachErr <- nil
		C.CFRunLoopRun()
		C.darwinPowerTeardownAndClose(ctx)
		close(done)
	}()

	if err := <-attachErr; err != nil {
		<-done
		l.closed = true
		l.ctx = nil
		l.mu.Unlock()
		unregisterDarwinPowerListener(handle)
		C.darwinPowerClose(ctx)
		return err
	}

	l.running = true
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
	ctx := l.ctx
	running := l.running
	ready := l.ready
	done := l.done
	l.ctx = nil
	l.running = false
	l.mu.Unlock()

	if running {
		<-ready
	}
	if handle != 0 {
		unregisterDarwinPowerListener(handle)
	}
	if running {
		C.darwinPowerStopRunLoop(ctx)
		<-done
	} else if ctx != nil {
		C.darwinPowerClose(ctx)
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
