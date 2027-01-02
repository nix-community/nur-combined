{
  lib,
  stdenv,
  buildGoApplication,
  buildPackages,
  coreutils,
  installShellFiles,
  pname,
  source,
  modules,
}: let
  isStatic = stdenv.hostPlatform.isStatic;
  isMusl = stdenv.hostPlatform.isMusl;
in
  buildGoApplication (
    {
      inherit pname modules;
      inherit (source) src version;

      subPackages = ["cmd/sing-box"];

      # with_naive_outbound links prebuilt cronet-go libcronet.a archives that carry ThinLTO bitcode
      CGO_ENABLED = "1";
      CGO_LDFLAGS = "-fuse-ld=lld";
      # Older cronet-go releases pass -l:libcronet.a, which Go 1.27.4+ rejects unless allowlisted
      CGO_LDFLAGS_ALLOW = "-l:libcronet\\.a";

      tags =
        [
          "with_gvisor"
          "with_quic"
          "with_dhcp"
          "with_wireguard"
          "with_utls"
          "with_acme"
          "with_clash_api"
          "with_tailscale"
          "with_netbird"
          "with_cloudflared"
          "with_ccm"
          "with_ocm"
          "with_naive_outbound"
          "with_usbip"
          "with_grpc"
          "with_awg"
          "with_openvpn"
          "with_openconnect"
          "with_masque"
          "with_kcp"
          "with_sudoku"
          "with_shadowquic"
          "with_bond"
          "with_call"
          "with_xdrive"
          "with_ikev2"
          "with_sstp"
          "with_v2ray_api"
          "with_conntrack"
          "badlinkname"
          "tfogo_checklinkname0"
          "grpcnotrace"
        ]
        ++ lib.optional isMusl "with_musl";

      ldflags =
        [
          "-s"
          "-w"
          "-X=github.com/sagernet/sing-box/constant.Version=${source.version}"
          "-X=runtime.godebugDefault=multipathtcp=0,tlssha1=1"
          "-checklinkname=0"
        ]
        ++ lib.optionals isStatic [
          "-linkmode=external"
          "-extldflags=-static"
        ];

      # pkgsStatic cross bintools misses cache.nixos.org and prefixes ld.lld, while GCC -fuse-ld=lld looks up unprefixed ld.lld
      nativeBuildInputs =
        if isStatic
        then [
          buildPackages.llvmPackages_latest.lld
          buildPackages.removeReferencesTo
        ]
        else [
          installShellFiles
          buildPackages.rustc.llvmPackages.bintools
        ];

      # Omitting pwd avoids cross-platform IFD; pass preBuildScript via passAsFile to stay under Linux's 128 KiB MAX_ARG_STRLEN env limit
      passAsFile = ["preBuildScript"];
      preBuild = ''
        source "$preBuildScriptPath"
      '';
      preBuildScript = ''
                if grep -qF 'b[0] == device.MessageInitiationType' replace/tailscale/wgengine/magicsock/magicsock.go 2>/dev/null; then
                  substituteInPlace replace/tailscale/wgengine/magicsock/magicsock.go \
                    --replace-fail 'b[0] == device.MessageInitiationType' 'binary.LittleEndian.Uint32(b) == device.DefaultMessageInitiationType'
                fi
                # Tailscale magicsock manages its own sockets; wireguard-go BindUpdate closes them without reopening
                if [[ -f replace/wireguard-go/device/h_handshake_rebind.go ]] && ! grep -qF 'if _, ok := device.net.bind.(interface{ Rebind() }); ok {' replace/wireguard-go/device/h_handshake_rebind.go; then
                  substituteInPlace replace/wireguard-go/device/h_handshake_rebind.go \
                    --replace-fail \
                    $'func (peer *Peer) rebindAfterFailedHandshake(trigger string) {\n\tdevice := peer.device\n' \
                    $'func (peer *Peer) rebindAfterFailedHandshake(trigger string) {\n\tdevice := peer.device\n\tif _, ok := device.net.bind.(interface{ Rebind() }); ok {\n\t\treturn\n\t}\n'
                fi
                # Gate /derp behind verify_client_endpoint readiness and remove the unauthenticated /bootstrap-dns proxy route
                if [[ -f service/derp/service.go ]] && ! grep -qF 'd.verifyReady.' service/derp/service.go; then
                  if grep -qF 'httpServer := &http.Server{Handler: server.Handler()}' service/derp/service.go; then
                    if ! grep -qF '"sync/atomic"' service/derp/service.go; then
                      substituteInPlace service/derp/service.go \
                        --replace-fail $'\t"slices"\n' $'\t"slices"\n\t"sync/atomic"\n'
                    fi
                    if grep -qF 'adapter.EndpointManager' service/derp/service.go; then
                      derpLookupBlock=$'\t\t\tendpointManager := service.FromContext[adapter.EndpointManager](d.ctx)\n\t\t\tfor _, endpointTag := range d.verifyClientEndpoint {\n\t\t\t\tendpoint, loaded := endpointManager.Get(endpointTag)\n'
                    else
                      derpLookupBlock=$'\t\t\toutboundManager := service.FromContext[adapter.OutboundManager](d.ctx)\n\t\t\tfor _, endpointTag := range d.verifyClientEndpoint {\n\t\t\t\tendpoint, loaded := outboundManager.Outbound(endpointTag)\n'
                    fi
                    substituteInPlace service/derp/service.go \
                      --replace-fail \
                      $'\tverifyClientEndpoint []string\n' \
                      $'\tverifyClientEndpoint []string\n\tverifyReady          atomic.Bool\n' \
                      --replace-fail \
                      $'\t\tdnsRouter := service.FromContext[adapter.DNSRouter](d.ctx)\n' \
                      "" \
                      --replace-fail \
                      $'\t\t\tLookup: func(ctx context.Context, domain string) ([]netip.Addr, error) {\n\t\t\t\treturn dnsRouter.Lookup(ctx, domain, adapter.DNSQueryOptions{})\n\t\t\t},\n' \
                      "" \
                      --replace-fail \
                      $'\t\thttpServer := &http.Server{Handler: server.Handler()}\n' \
                      $'\t\td.verifyReady.Store(len(d.verifyClientEndpoint) == 0)\n\t\tderpHandler := server.Handler()\n\t\tderpMux := http.NewServeMux()\n\t\tderpMux.Handle("/", derpHandler)\n\t\tderpMux.Handle("/bootstrap-dns", http.NotFoundHandler())\n\t\tderpMux.Handle("/derp", http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {\n\t\t\tif !d.verifyReady.Load() {\n\t\t\t\thttp.Error(w, "DERP client verifier not ready", http.StatusServiceUnavailable)\n\t\t\t\treturn\n\t\t\t}\n\t\t\tderpHandler.ServeHTTP(w, r)\n\t\t}))\n\t\thttpServer := &http.Server{Handler: derpMux}\n' \
                      --replace-fail \
                      $'\tcase adapter.StartStatePostStart:\n\t\tfor _, options := range d.meshWith {\n' \
                      $'\tcase adapter.StartStatePostStart:\n\t\tif len(d.verifyClientEndpoint) > 0 {\n'"''${derpLookupBlock}"$'\t\t\t\tif !loaded {\n\t\t\t\t\treturn E.New("verify_client_endpoint: endpoint not found: ", endpointTag)\n\t\t\t\t}\n\t\t\t\tif err := adapter.StatusError(endpoint); err != nil {\n\t\t\t\t\treturn E.Cause(err, "verify_client_endpoint: endpoint/tailscale[", endpointTag, "] failed to start")\n\t\t\t\t}\n\t\t\t}\n\t\t\td.verifyReady.Store(true)\n\t\t}\n\t\tfor _, options := range d.meshWith {\n'
                  else
                    if ! grep -qF '"sync/atomic"' service/derp/service.go; then
                      substituteInPlace service/derp/service.go \
                        --replace-fail $'\t"strings"\n' $'\t"strings"\n\t"sync/atomic"\n'
                    fi
                    substituteInPlace service/derp/service.go \
                      --replace-fail \
                      $'\tverifyClientEndpoint []string\n' \
                      $'\tverifyClientEndpoint []string\n\tverifyReady          atomic.Bool\n' \
                      --replace-fail \
                      $'\t\tderpHandler = addWebSocketSupport(server, derpHandler)\n\t\tderpMux.Handle("/derp", derpHandler)\n' \
                      $'\t\td.verifyReady.Store(len(d.verifyClientEndpoint) == 0)\n\t\tderpHandler = addWebSocketSupport(server, derpHandler)\n\t\tderpMux.Handle("/derp", http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {\n\t\t\tif !d.verifyReady.Load() {\n\t\t\t\thttp.Error(w, "DERP client verifier not ready", http.StatusServiceUnavailable)\n\t\t\t\treturn\n\t\t\t}\n\t\t\tderpHandler.ServeHTTP(w, r)\n\t\t}))\n' \
                      --replace-fail \
                      $'\t\tderpMux.HandleFunc("/bootstrap-dns", tsweb.BrowserHeaderHandlerFunc(handleBootstrapDNS(d.ctx)))\n' \
                      "" \
                      --replace-fail \
                      $'\t\t\td.server.SetVerifyClientLocalClient(endpoints)\n' \
                      $'\t\t\td.server.SetVerifyClientLocalClient(endpoints)\n\t\t\td.verifyReady.Store(true)\n'
                  fi
                fi
                # Separate myInterfaces from defaultInterfaceAccess to avoid re-entrant deadlocks during interface update callbacks
                if [[ -f experimental/libbox/monitor.go ]] && ! grep -qF 'm.myInterfacesAccess.Lock()' experimental/libbox/monitor.go; then
                  if ! grep -qF '"sync"' experimental/libbox/monitor.go; then
                    substituteInPlace experimental/libbox/monitor.go \
                      --replace-fail $'import (\n' $'import (\n\t"sync"\n'
                  fi
                  sed -i -E 's/^(\tmyInterfaces[ \t]+\[\]string)$/\tmyInterfacesAccess sync.Mutex\n\1/' experimental/libbox/monitor.go
                  grep -qF 'myInterfacesAccess sync.Mutex' experimental/libbox/monitor.go
                  substituteInPlace experimental/libbox/monitor.go \
                    --replace-fail \
                    $'func (m *platformDefaultInterfaceMonitor) RegisterMyInterface(interfaceName string) {\n\tm.defaultInterfaceAccess.Lock()\n\tdefer m.defaultInterfaceAccess.Unlock()\n\tm.myInterfaces = append(m.myInterfaces, interfaceName)\n}\n\nfunc (m *platformDefaultInterfaceMonitor) MyInterfaces() []string {\n\tm.defaultInterfaceAccess.Lock()\n\tdefer m.defaultInterfaceAccess.Unlock()\n\treturn m.myInterfaces\n}' \
                    $'func (m *platformDefaultInterfaceMonitor) RegisterMyInterface(interfaceName string) {\n\tm.myInterfacesAccess.Lock()\n\tdefer m.myInterfacesAccess.Unlock()\n\tm.myInterfaces = append(m.myInterfaces, interfaceName)\n}\n\nfunc (m *platformDefaultInterfaceMonitor) MyInterfaces() []string {\n\tm.myInterfacesAccess.Lock()\n\tdefer m.myInterfacesAccess.Unlock()\n\treturn append([]string(nil), m.myInterfaces...)\n}'
                fi
                # Synchronize netmon's interface getter across hot reloads that start the replacement endpoint before closing the old one
                if [[ -f replace/tailscale/net/netmon/state.go ]] && ! grep -qF 'altNetInterfaces atomic.Pointer' replace/tailscale/net/netmon/state.go; then
                  if ! grep -qF '"sync/atomic"' replace/tailscale/net/netmon/state.go; then
                    substituteInPlace replace/tailscale/net/netmon/state.go \
                      --replace-fail $'\t"strings"\n' $'\t"strings"\n\t"sync/atomic"\n'
                  fi
                  substituteInPlace replace/tailscale/net/netmon/state.go \
                    --replace-fail \
                    $'var altNetInterfaces func() ([]Interface, error)\n\n// RegisterInterfaceGetter sets the function that\'s used to query\n// the system network interfaces.\nfunc RegisterInterfaceGetter(getInterfaces func() ([]Interface, error)) {\n\taltNetInterfaces = getInterfaces\n}' \
                    $'var altNetInterfaces atomic.Pointer[func() ([]Interface, error)]\n\n// RegisterInterfaceGetter sets the function that\'s used to query\n// the system network interfaces.\nfunc RegisterInterfaceGetter(getInterfaces func() ([]Interface, error)) {\n\tif getInterfaces == nil {\n\t\taltNetInterfaces.Store(nil)\n\t\treturn\n\t}\n\taltNetInterfaces.Store(&getInterfaces)\n}' \
                    --replace-fail \
                    $'func netInterfaces() ([]Interface, error) {\n\tif altNetInterfaces != nil {\n\t\treturn altNetInterfaces()\n\t}' \
                    $'func netInterfaces() ([]Interface, error) {\n\tif getInterfaces := altNetInterfaces.Load(); getInterfaces != nil {\n\t\treturn (*getInterfaces)()\n\t}'
                fi
                # Exclude sing-box's own TUN interfaces so Tailscale does not advertise 198.51.100.1 as a local endpoint
                if [[ -f protocol/tailscale/system_binding.go ]] && ! grep -qF 'filterExternalInterfaces' protocol/tailscale/system_binding.go; then
                  if grep -qF 'binding.interfaceFinder = interfaceFinder' protocol/tailscale/system_binding.go; then
                    substituteInPlace protocol/tailscale/system_binding.go \
                      --replace-fail \
                      $'type systemBinding struct {\n\tinterfaceFinder control.InterfaceFinder\n' \
                      $'type systemBinding struct {\n\tinterfaceFinder  control.InterfaceFinder\n\tinterfaceMonitor tun.DefaultInterfaceMonitor\n' \
                      --replace-fail \
                      'common.Map(interfaceFinder.Interfaces(), func(it control.Interface) netmon.Interface {' \
                      'common.Map(filterExternalInterfaces(interfaceFinder.Interfaces(), interfaceMonitor), func(it control.Interface) netmon.Interface {' \
                      --replace-fail \
                      $'\t\tbinding.interfaceFinder = interfaceFinder\n' \
                      $'\t\tbinding.interfaceFinder = interfaceFinder\n\t\tbinding.interfaceMonitor = interfaceMonitor\n' \
                      --replace-fail \
                      $'\tlastInterfaces := b.interfaceFinder.Interfaces()\n\telement := b.interfaceFinder.RegisterInterfaceUpdateCallback(func(interfaces []control.Interface) {\n\t\taccess.Lock()\n\t\tchanged := !slices.EqualFunc(lastInterfaces, interfaces, control.Interface.Equals)\n\t\tlastInterfaces = interfaces\n' \
                      $'\tlastInterfaces := filterExternalInterfaces(b.interfaceFinder.Interfaces(), b.interfaceMonitor)\n\telement := b.interfaceFinder.RegisterInterfaceUpdateCallback(func(interfaces []control.Interface) {\n\t\tfiltered := filterExternalInterfaces(interfaces, b.interfaceMonitor)\n\t\taccess.Lock()\n\t\tchanged := !slices.EqualFunc(lastInterfaces, filtered, control.Interface.Equals)\n\t\tlastInterfaces = filtered\n'
                  elif grep -qF 'network.InterfaceFinder().Interfaces()' protocol/tailscale/system_binding.go; then
                    substituteInPlace protocol/tailscale/system_binding.go \
                      --replace-fail \
                      $'\tif platformInterface != nil && platformInterface.UsePlatformNetworkInterfaces() {\n\t\terr := network.UpdateInterfaces()\n\t\tif err != nil {\n\t\t\treturn systemBinding{}, err\n\t\t}\n\t\tnetmon.RegisterInterfaceGetter(func() ([]netmon.Interface, error) {\n\t\t\treturn common.Map(network.InterfaceFinder().Interfaces(), func(it control.Interface) netmon.Interface {' \
                      $'\tif platformInterface != nil && platformInterface.UsePlatformNetworkInterfaces() {\n\t\terr := network.UpdateInterfaces()\n\t\tif err != nil {\n\t\t\treturn systemBinding{}, err\n\t\t}\n\t}\n\tif interfaceMonitor := network.InterfaceMonitor(); interfaceMonitor != nil {\n\t\tinterfaceFinder := network.InterfaceFinder()\n\t\tnetmon.RegisterInterfaceGetter(func() ([]netmon.Interface, error) {\n\t\t\treturn common.Map(filterExternalInterfaces(interfaceFinder.Interfaces(), interfaceMonitor), func(it control.Interface) netmon.Interface {' \
                      --replace-fail \
                      'defaultInterface := network.InterfaceMonitor().DefaultInterface()' \
                      'defaultInterface := interfaceMonitor.DefaultInterface()'
                  else
                    echo "Unexpected protocol/tailscale/system_binding.go layout" >&2
                    exit 1
                  fi
                  cat >> protocol/tailscale/system_binding.go <<'EOF'

        func filterExternalInterfaces(interfaces []control.Interface, interfaceMonitor tun.DefaultInterfaceMonitor) []control.Interface {
        	if interfaceMonitor == nil {
        		return interfaces
        	}
        	myInterfaces := interfaceMonitor.MyInterfaces()
        	if len(myInterfaces) == 0 {
        		return interfaces
        	}
        	return common.Filter(interfaces, func(it control.Interface) bool {
        		return !common.Contains(myInterfaces, it.Name)
        	})
        }
        EOF
                fi
                # Exclude sing-box's own TUN and bridge interfaces so Tailscale does not advertise 198.51.100.1 as a local endpoint
                if [[ -f protocol/tailscale/environment.go ]] && ! grep -qF 'externalInterfaceFinder' protocol/tailscale/environment.go; then
                  tailscaleNetImport=""
                  if ! grep -qxF $'\t"net"' protocol/tailscale/environment.go; then
                    tailscaleNetImport=$'\t"net"\n'
                  fi
                  substituteInPlace protocol/tailscale/environment.go \
                    --replace-fail \
                    $'\t"net/netip"\n' \
                    "''${tailscaleNetImport}"$'\t"net/netip"\n\t"slices"\n\t"strconv"\n' \
                    --replace-fail \
                    $'\tE "github.com/sagernet/sing/common/exceptions"\n' \
                    $'\t"github.com/sagernet/sing/common"\n\t"github.com/sagernet/sing/common/control"\n\tE "github.com/sagernet/sing/common/exceptions"\n' \
                    --replace-fail \
                    $'\t"github.com/sagernet/sing/common/ntp"\n' \
                    $'\t"github.com/sagernet/sing/common/ntp"\n\t"github.com/sagernet/sing/common/x/list"\n' \
                    --replace-fail \
                    $'\t\tInterfaceFinder: networkManager.InterfaceFinder(),\n' \
                    $'\t\tInterfaceFinder: &externalInterfaceFinder{InterfaceFinder: networkManager.InterfaceFinder(), networkManager: networkManager},\n'
                  cat >> protocol/tailscale/environment.go <<'EOF'

        type externalInterfaceFinder struct {
        	control.InterfaceFinder
        	networkManager adapter.NetworkManager
        }

        func (f *externalInterfaceFinder) excludedNames() []string {
        	var excluded []string
        	if monitor := f.networkManager.InterfaceMonitor(); monitor != nil {
        		excluded = monitor.MyInterfaces()
        	}
        	bridge := f.networkManager.BridgeInterfaces()
        	if len(bridge) == 0 {
        		return excluded
        	}
        	return append(slices.Clone(excluded), bridge...)
        }

        func (f *externalInterfaceFinder) isExcluded(name string) bool {
        	return slices.Contains(f.excludedNames(), name)
        }

        func (f *externalInterfaceFinder) filterInterfaces(interfaces []control.Interface) []control.Interface {
        	excluded := f.excludedNames()
        	if len(excluded) == 0 {
        		return interfaces
        	}
        	return common.Filter(interfaces, func(it control.Interface) bool {
        		return !slices.Contains(excluded, it.Name)
        	})
        }

        func missingInterfaceError(addr net.Addr) error {
        	return &net.OpError{Op: "route", Net: "ip+net", Addr: addr, Err: E.New("no such network interface")}
        }

        func (f *externalInterfaceFinder) Interfaces() []control.Interface {
        	return f.filterInterfaces(f.InterfaceFinder.Interfaces())
        }

        func (f *externalInterfaceFinder) ByName(name string) (*control.Interface, error) {
        	iif, err := f.InterfaceFinder.ByName(name)
        	if err != nil {
        		return nil, err
        	}
        	if f.isExcluded(iif.Name) {
        		return nil, missingInterfaceError(&net.IPAddr{})
        	}
        	return iif, nil
        }

        func (f *externalInterfaceFinder) ByIndex(index int) (*control.Interface, error) {
        	iif, err := f.InterfaceFinder.ByIndex(index)
        	if err != nil {
        		return nil, err
        	}
        	if f.isExcluded(iif.Name) {
        		return nil, missingInterfaceError(&net.IPAddr{})
        	}
        	return iif, nil
        }

        func (f *externalInterfaceFinder) ByAddr(addr netip.Addr) (*control.Interface, error) {
        	if addr.Zone() != "" {
        		index, err := strconv.Atoi(addr.Zone())
        		if err == nil {
        			return f.ByIndex(index)
        		}
        		return f.ByName(addr.Zone())
        	}
        	interfaces := f.Interfaces()
        	for i := range interfaces {
        		iif := &interfaces[i]
        		if iif.Flags&net.FlagRunning == 0 {
        			continue
        		}
        		for _, prefix := range iif.Addresses {
        			if prefix.Addr() == addr {
        				return iif, nil
        			}
        		}
        	}
        	for i := range interfaces {
        		iif := &interfaces[i]
        		if iif.Flags&net.FlagRunning == 0 {
        			continue
        		}
        		for _, prefix := range iif.Addresses {
        			if prefix.Addr().Is6() && prefix.Addr().IsLinkLocalUnicast() {
        				continue
        			}
        			if prefix.Contains(addr) {
        				return iif, nil
        			}
        		}
        	}
        	return nil, missingInterfaceError(&net.IPAddr{IP: addr.AsSlice()})
        }

        func (f *externalInterfaceFinder) RegisterInterfaceUpdateCallback(callback control.InterfaceUpdateCallback) *list.Element[control.InterfaceUpdateCallback] {
        	return f.InterfaceFinder.RegisterInterfaceUpdateCallback(func(interfaces []control.Interface) {
        		callback(f.filterInterfaces(interfaces))
        	})
        }
        EOF
                fi
                # Clear cached history without mutating shared URLTestHistory pointers or keeping FailedDelay metadata
                if [[ -f common/urltest/urltest.go ]] && ! grep -qF 'func (s *HistoryStorage) ClearURLTestHistory(' common/urltest/urltest.go; then
                  substituteInPlace common/urltest/urltest.go \
                    --replace-fail \
                    $'\tdelayHistory map[string]*adapter.URLTestHistory\n' \
                    $'\tdelayHistory map[string]*adapter.URLTestHistory\n\tclearSeq     map[string]uint64\n\towners       map[string]adapter.Outbound\n' \
                    --replace-fail \
                    $'func (s *HistoryStorage) DeleteURLTestHistory(tag string) {\n' \
                    $'func (s *HistoryStorage) ClearURLTestHistoryQuiet(tag string) {\n\tif s == nil {\n\t\treturn\n\t}\n\ts.access.Lock()\n\tif s.clearSeq == nil {\n\t\ts.clearSeq = make(map[string]uint64)\n\t}\n\ts.clearSeq[tag]++\n\tdelete(s.delayHistory, tag)\n\ts.access.Unlock()\n}\n\nfunc (s *HistoryStorage) ClearURLTestHistory(tag string) {\n\tif s == nil {\n\t\treturn\n\t}\n\ts.ClearURLTestHistoryQuiet(tag)\n\ts.notifyUpdated()\n}\n\nfunc (s *HistoryStorage) SyncURLTestOwners(owners map[string]adapter.Outbound) {\n\tif s == nil {\n\t\treturn\n\t}\n\ts.access.Lock()\n\tif s.clearSeq == nil {\n\t\ts.clearSeq = make(map[string]uint64)\n\t}\n\tfor tag, prev := range s.owners {\n\t\tif cur, ok := owners[tag]; !ok || cur != prev {\n\t\t\ts.clearSeq[tag]++\n\t\t}\n\t}\n\ts.owners = owners\n\ts.access.Unlock()\n}\n\nfunc (s *HistoryStorage) URLTestGeneration(tag string, detour adapter.Outbound) (clearSeq uint64, detourEpoch uint64) {\n\tif ep, ok := detour.(interface{ URLTestEpoch() uint64 }); ok {\n\t\tdetourEpoch = ep.URLTestEpoch()\n\t}\n\tif s == nil {\n\t\treturn 0, detourEpoch\n\t}\n\ts.access.RLock()\n\tclearSeq = s.clearSeq[tag]\n\tif ep, ok := detour.(interface{ URLTestEpoch() uint64 }); ok {\n\t\tdetourEpoch = ep.URLTestEpoch()\n\t}\n\ts.access.RUnlock()\n\treturn clearSeq, detourEpoch\n}\n\nfunc (s *HistoryStorage) clearIfDisabled(tag string, clearSeq uint64, detourEpoch uint64, detour adapter.Outbound) {\n\tif s == nil {\n\t\treturn\n\t}\n\tvar changed bool\n\ts.access.Lock()\n\tif s.owners != nil && detour != nil {\n\t\tif owner, ok := s.owners[tag]; !ok || owner != detour {\n\t\t\ts.access.Unlock()\n\t\t\treturn\n\t\t}\n\t}\n\tif _, existed := s.delayHistory[tag]; existed && s.clearSeq[tag] == clearSeq {\n\t\tdisabled := false\n\t\tif checker, ok := detour.(interface{ CanURLTest() bool }); ok && !checker.CanURLTest() {\n\t\t\tdisabled = true\n\t\t}\n\t\tsameEpoch := true\n\t\tif ep, ok := detour.(interface{ URLTestEpoch() uint64 }); ok {\n\t\t\tsameEpoch = ep.URLTestEpoch() == detourEpoch\n\t\t}\n\t\tif disabled && sameEpoch {\n\t\t\tif s.clearSeq == nil {\n\t\t\t\ts.clearSeq = make(map[string]uint64)\n\t\t\t}\n\t\t\ts.clearSeq[tag]++\n\t\t\tdelete(s.delayHistory, tag)\n\t\t\tchanged = true\n\t\t}\n\t}\n\ts.access.Unlock()\n\tif changed {\n\t\ts.notifyUpdated()\n\t}\n}\n\nfunc (s *HistoryStorage) PrepareURLTestProbe(tag string, detour adapter.Outbound) (clearSeq uint64, detourEpoch uint64, ok bool) {\n\tif s == nil {\n\t\tif checker, has := detour.(interface{ CanURLTest() bool }); has && !checker.CanURLTest() {\n\t\t\treturn 0, 0, false\n\t\t}\n\t\tif ep, has := detour.(interface{ URLTestEpoch() uint64 }); has {\n\t\t\tdetourEpoch = ep.URLTestEpoch()\n\t\t}\n\t\treturn 0, detourEpoch, true\n\t}\n\ts.access.RLock()\n\tif s.owners != nil && detour != nil {\n\t\tif owner, exists := s.owners[tag]; !exists || owner != detour {\n\t\t\ts.access.RUnlock()\n\t\t\treturn 0, 0, false\n\t\t}\n\t}\n\tclearSeq = s.clearSeq[tag]\n\t_, hasHistory := s.delayHistory[tag]\n\tdisabled := false\n\tif checker, has := detour.(interface{ CanURLTest() bool }); has && !checker.CanURLTest() {\n\t\tdisabled = true\n\t}\n\tif ep, has := detour.(interface{ URLTestEpoch() uint64 }); has {\n\t\tdetourEpoch = ep.URLTestEpoch()\n\t}\n\ts.access.RUnlock()\n\tif disabled {\n\t\tif hasHistory {\n\t\t\ts.clearIfDisabled(tag, clearSeq, detourEpoch, detour)\n\t\t}\n\t\treturn 0, 0, false\n\t}\n\treturn clearSeq, detourEpoch, true\n}\n\nfunc (s *HistoryStorage) CommitURLTestProbe(tag string, clearSeq uint64, detourEpoch uint64, detour adapter.Outbound, history *adapter.URLTestHistory, failed bool, notify bool) bool {\n\tif s == nil {\n\t\treturn false\n\t}\n\ts.access.Lock()\n\tif s.owners != nil && detour != nil {\n\t\tif owner, ok := s.owners[tag]; !ok || owner != detour {\n\t\t\ts.access.Unlock()\n\t\t\treturn false\n\t\t}\n\t}\n\tif checker, ok := detour.(interface{ CanURLTest() bool }); ok && !checker.CanURLTest() {\n\t\ts.access.Unlock()\n\t\treturn false\n\t}\n\tif ep, ok := detour.(interface{ URLTestEpoch() uint64 }); ok && ep.URLTestEpoch() != detourEpoch {\n\t\ts.access.Unlock()\n\t\treturn false\n\t}\n\tif s.clearSeq[tag] != clearSeq {\n\t\ts.access.Unlock()\n\t\treturn false\n\t}\n\tif failed {\n\t\tnow := time.Now()\n\t\tif history != nil && !history.Time.IsZero() {\n\t\t\tif old, ok := s.delayHistory[tag]; ok && old != nil && old.Time.After(history.Time) {\n\t\t\t\ts.access.Unlock()\n\t\t\t\treturn false\n\t\t\t}\n\t\t\tnow = history.Time\n\t\t}\n\t\tif old, ok := s.delayHistory[tag]; ok && old != nil {\n\t\t\told.Delay = FailedDelay\n\t\t\told.Time = now\n\t\t} else {\n\t\t\ts.delayHistory[tag] = &adapter.URLTestHistory{Delay: FailedDelay, Time: now}\n\t\t}\n\t} else if history != nil {\n\t\tif old, ok := s.delayHistory[tag]; ok && old != nil {\n\t\t\tif !history.Time.IsZero() && old.Time.After(history.Time) {\n\t\t\t\ts.access.Unlock()\n\t\t\t\treturn false\n\t\t\t}\n\t\t\told.Delay = history.Delay\n\t\t\told.Time = history.Time\n\t\t} else {\n\t\t\tcopied := *history\n\t\t\ts.delayHistory[tag] = &copied\n\t\t}\n\t}\n\ts.access.Unlock()\n\tif notify {\n\t\ts.notifyUpdated()\n\t}\n\treturn true\n}\n\nfunc (s *HistoryStorage) DeleteURLTestHistory(tag string) {\n'
                  if sed -n '/^func (s \*HistoryStorage) NotifyUpdated()/,/^}/p' common/urltest/urltest.go | grep -qF 's.access.RLock()'; then
                    substituteInPlace common/urltest/urltest.go \
                      --replace-fail \
                      $'func (s *HistoryStorage) NotifyUpdated() {\n\ts.access.RLock()\n\tdefer s.access.RUnlock()\n\ts.notifyUpdated()\n}\n' \
                      $'func (s *HistoryStorage) NotifyUpdated() {\n\ts.notifyUpdated()\n}\n'
                  fi
                  if grep -qF 'return s.delayHistory[tag]' common/urltest/urltest.go; then
                    substituteInPlace common/urltest/urltest.go \
                      --replace-fail \
                      $'\ts.access.RLock()\n\tdefer s.access.RUnlock()\n\treturn s.delayHistory[tag]\n' \
                      $'\ts.access.RLock()\n\tdefer s.access.RUnlock()\n\thistory := s.delayHistory[tag]\n\tif history == nil {\n\t\treturn nil\n\t}\n\tsnapshot := *history\n\treturn &snapshot\n'
                  fi
                  if ! grep -qF 'func (s *HistoryStorage) ReplaceURLTestHistory(' common/urltest/*.go; then
                    cat >> common/urltest/urltest.go <<'EOF'

        func (s *HistoryStorage) ReplaceURLTestHistory(tag string, history adapter.URLTestHistory) {
        	if s == nil {
        		return
        	}
        	s.access.Lock()
        	s.delayHistory[tag] = &history
        	s.access.Unlock()
        	s.notifyUpdated()
        }
        EOF
                  fi
                fi
                # Avoid nil-pointer panics in failover selection when history is cleared concurrently
                if [[ -f protocol/group/h_urltest_modes.go ]] && ! grep -qF 'currentHistory := g.historyOf(current, network)' protocol/group/h_urltest_modes.go; then
                  substituteInPlace protocol/group/h_urltest_modes.go \
                    --replace-fail \
                    $'func (g *URLTestGroup) historyOf(detour adapter.Outbound, network string) *adapter.URLTestHistory {\n' \
                    $'func (g *URLTestGroup) historyOf(detour adapter.Outbound, network string) *adapter.URLTestHistory {\n\tif _, target := realURLTestTarget(detour, network); !canURLTestDetour(target, network) {\n\t\treturn nil\n\t}\n' \
                    --replace-fail \
                    $'\t\tif current != nil && g.historyOf(current, network) != nil {\n\t\t\tif _, degraded := g.degraded.LoadAndDelete(network); degraded {\n\t\t\t\tif fastest := g.fastestByDelay(network); fastest != nil && fastest != current &&\n\t\t\t\t\tfloat64(g.historyOf(fastest, network).Delay)*degradeMoveRatio < float64(g.historyOf(current, network).Delay) {\n\t\t\t\t\treturn fastest, true\n\t\t\t\t}\n\t\t\t}\n\t\t\treturn current, true\n\t\t}\n' \
                    $'\t\tif current != nil {\n\t\t\tif currentHistory := g.historyOf(current, network); currentHistory != nil {\n\t\t\t\tif _, degraded := g.degraded.LoadAndDelete(network); degraded {\n\t\t\t\t\tif fastest := g.fastestByDelay(network); fastest != nil && fastest != current {\n\t\t\t\t\t\tif fastestHistory := g.historyOf(fastest, network); fastestHistory != nil &&\n\t\t\t\t\t\t\tfloat64(fastestHistory.Delay)*degradeMoveRatio < float64(currentHistory.Delay) {\n\t\t\t\t\t\t\treturn fastest, true\n\t\t\t\t\t\t}\n\t\t\t\t\t}\n\t\t\t\t}\n\t\t\t\treturn current, true\n\t\t\t}\n\t\t}\n'
                  if grep -qF 'if ctx.Err() != nil { // the time is up:' protocol/group/h_urltest_modes.go; then
                    substituteInPlace protocol/group/h_urltest_modes.go \
                      --replace-fail \
                      $'func (g *URLTestGroup) penaltyFailoverDial(ctx context.Context, network string, destination M.Socksaddr, failed adapter.Outbound, dialErr error) (conn net.Conn, ok bool) {\n\tif !isPathDeadDialError(dialErr) {\n\t\treturn nil, false\n\t}\n\tg.history.DeleteURLTestHistory(RealTag(failed, network))\n\tg.penaltyAdd(failed.Tag())\n\tg.maybeForceRetest()\n\tif ctx.Err() != nil { // the time is up: another try would fail at once, and be held against that member\n\t\treturn nil, false\n\t}\n\tfallback := g.fallbackFor(network, failed)\n\tif fallback == nil {\n\t\treturn nil, false\n\t}\n\tconn, err := fallback.DialContext(ctx, network, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback dial via ", fallback.Tag()))\n\t\tif isPathDeadDialError(err) || !E.IsClosedOrCanceled(err) { // not when the app canceled it\n\t\t\tg.history.DeleteURLTestHistory(RealTag(fallback, network))\n\t\t}\n\t\tif isPathDeadDialError(err) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(network, fallback)\n\treturn conn, true\n}\n' \
                      $'func (g *URLTestGroup) penaltyFailoverDial(ctx context.Context, network string, destination M.Socksaddr, failed adapter.Outbound, dialErr error) (conn net.Conn, ok bool) {\n\tfailedTag, failedTarget := realURLTestTarget(failed, network)\n\tclearSeq, detourEpoch := g.history.URLTestGeneration(failedTag, failedTarget)\n\tconn, ok, _ = g.penaltyFailoverDialAt(ctx, network, destination, failed, failedTag, failedTarget, clearSeq, detourEpoch, dialErr)\n\treturn conn, ok\n}\n\nfunc (g *URLTestGroup) penaltyFailoverDialAt(ctx context.Context, network string, destination M.Socksaddr, failed adapter.Outbound, failedTag string, failedTarget adapter.Outbound, clearSeq uint64, detourEpoch uint64, dialErr error) (conn net.Conn, ok bool, primaryCommitted bool) {\n\tif !isPathDeadDialError(dialErr) {\n\t\treturn nil, false, false\n\t}\n\tprimaryCommitted = g.history.CommitURLTestProbe(failedTag, clearSeq, detourEpoch, failedTarget, nil, true, true)\n\tif primaryCommitted {\n\t\tg.penaltyAdd(failed.Tag())\n\t\tg.maybeForceRetest()\n\t}\n\tif ctx.Err() != nil { // the time is up: another try would fail at once, and be held against that member\n\t\treturn nil, false, primaryCommitted\n\t}\n\tfallback := g.fallbackFor(network, failed)\n\tif fallback == nil {\n\t\treturn nil, false, primaryCommitted\n\t}\n\tfallbackTag, fallbackTarget := realURLTestTarget(fallback, network)\n\tfallbackClearSeq, fallbackEpoch := g.history.URLTestGeneration(fallbackTag, fallbackTarget)\n\tconn, err := fallback.DialContext(ctx, network, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback dial via ", fallback.Tag()))\n\t\tcommitted := true\n\t\tif isPathDeadDialError(err) || !E.IsClosedOrCanceled(err) { // not when the app canceled it\n\t\t\tcommitted = g.history.CommitURLTestProbe(fallbackTag, fallbackClearSeq, fallbackEpoch, fallbackTarget, nil, true, true)\n\t\t}\n\t\tif committed && isPathDeadDialError(err) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false, primaryCommitted\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(network, fallback)\n\treturn conn, true, primaryCommitted\n}\n' \
                      --replace-fail \
                      $'func (g *URLTestGroup) penaltyFailoverListen(ctx context.Context, destination M.Socksaddr, failed adapter.Outbound, listenErr error) (conn net.PacketConn, ok bool) {\n\tif !isPathDeadDialError(listenErr) {\n\t\treturn nil, false\n\t}\n\tg.history.DeleteURLTestHistory(RealTag(failed, N.NetworkUDP))\n\tg.penaltyAdd(failed.Tag())\n\tg.maybeForceRetest()\n\tif ctx.Err() != nil {\n\t\treturn nil, false\n\t}\n\tfallback := g.fallbackFor(N.NetworkUDP, failed)\n\tif fallback == nil {\n\t\treturn nil, false\n\t}\n\tconn, err := fallback.ListenPacket(ctx, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback listen via ", fallback.Tag()))\n\t\tif isPathDeadDialError(err) {\n\t\t\tg.history.DeleteURLTestHistory(RealTag(fallback, N.NetworkUDP))\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(N.NetworkUDP, fallback)\n\treturn conn, true\n}\n' \
                      $'func (g *URLTestGroup) penaltyFailoverListen(ctx context.Context, destination M.Socksaddr, failed adapter.Outbound, listenErr error) (conn net.PacketConn, ok bool) {\n\tfailedTag, failedTarget := realURLTestTarget(failed, N.NetworkUDP)\n\tclearSeq, detourEpoch := g.history.URLTestGeneration(failedTag, failedTarget)\n\tconn, ok, _ = g.penaltyFailoverListenAt(ctx, destination, failed, failedTag, failedTarget, clearSeq, detourEpoch, listenErr)\n\treturn conn, ok\n}\n\nfunc (g *URLTestGroup) penaltyFailoverListenAt(ctx context.Context, destination M.Socksaddr, failed adapter.Outbound, failedTag string, failedTarget adapter.Outbound, clearSeq uint64, detourEpoch uint64, listenErr error) (conn net.PacketConn, ok bool, primaryCommitted bool) {\n\tif !isPathDeadDialError(listenErr) {\n\t\treturn nil, false, false\n\t}\n\tprimaryCommitted = g.history.CommitURLTestProbe(failedTag, clearSeq, detourEpoch, failedTarget, nil, true, true)\n\tif primaryCommitted {\n\t\tg.penaltyAdd(failed.Tag())\n\t\tg.maybeForceRetest()\n\t}\n\tif ctx.Err() != nil {\n\t\treturn nil, false, primaryCommitted\n\t}\n\tfallback := g.fallbackFor(N.NetworkUDP, failed)\n\tif fallback == nil {\n\t\treturn nil, false, primaryCommitted\n\t}\n\tfallbackTag, fallbackTarget := realURLTestTarget(fallback, N.NetworkUDP)\n\tfallbackClearSeq, fallbackEpoch := g.history.URLTestGeneration(fallbackTag, fallbackTarget)\n\tconn, err := fallback.ListenPacket(ctx, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback listen via ", fallback.Tag()))\n\t\tif isPathDeadDialError(err) && g.history.CommitURLTestProbe(fallbackTag, fallbackClearSeq, fallbackEpoch, fallbackTarget, nil, true, true) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false, primaryCommitted\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(N.NetworkUDP, fallback)\n\treturn conn, true, primaryCommitted\n}\n'
                  elif grep -qF 'func (g *URLTestGroup) penaltyFailoverListen(' protocol/group/h_urltest_modes.go; then
                    substituteInPlace protocol/group/h_urltest_modes.go \
                      --replace-fail \
                      $'func (g *URLTestGroup) penaltyFailoverDial(ctx context.Context, network string, destination M.Socksaddr, failed adapter.Outbound, dialErr error) (conn net.Conn, ok bool) {\n\tif !isPathDeadDialError(dialErr) {\n\t\treturn nil, false\n\t}\n\tg.history.DeleteURLTestHistory(RealTag(failed, network))\n\tg.penaltyAdd(failed.Tag())\n\tg.maybeForceRetest()\n\tfallback := g.fallbackFor(network, failed)\n\tif fallback == nil {\n\t\treturn nil, false\n\t}\n\tconn, err := fallback.DialContext(ctx, network, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback dial via ", fallback.Tag()))\n\t\tif isPathDeadDialError(err) || !E.IsClosedOrCanceled(err) { // not when the app canceled it\n\t\t\tg.history.DeleteURLTestHistory(RealTag(fallback, network))\n\t\t}\n\t\tif isPathDeadDialError(err) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(network, fallback)\n\treturn conn, true\n}\n' \
                      $'func (g *URLTestGroup) penaltyFailoverDial(ctx context.Context, network string, destination M.Socksaddr, failed adapter.Outbound, dialErr error) (conn net.Conn, ok bool) {\n\tfailedTag, failedTarget := realURLTestTarget(failed, network)\n\tclearSeq, detourEpoch := g.history.URLTestGeneration(failedTag, failedTarget)\n\tconn, ok, _ = g.penaltyFailoverDialAt(ctx, network, destination, failed, failedTag, failedTarget, clearSeq, detourEpoch, dialErr)\n\treturn conn, ok\n}\n\nfunc (g *URLTestGroup) penaltyFailoverDialAt(ctx context.Context, network string, destination M.Socksaddr, failed adapter.Outbound, failedTag string, failedTarget adapter.Outbound, clearSeq uint64, detourEpoch uint64, dialErr error) (conn net.Conn, ok bool, primaryCommitted bool) {\n\tif !isPathDeadDialError(dialErr) {\n\t\treturn nil, false, false\n\t}\n\tprimaryCommitted = g.history.CommitURLTestProbe(failedTag, clearSeq, detourEpoch, failedTarget, nil, true, true)\n\tif primaryCommitted {\n\t\tg.penaltyAdd(failed.Tag())\n\t\tg.maybeForceRetest()\n\t}\n\tfallback := g.fallbackFor(network, failed)\n\tif fallback == nil {\n\t\treturn nil, false, primaryCommitted\n\t}\n\tfallbackTag, fallbackTarget := realURLTestTarget(fallback, network)\n\tfallbackClearSeq, fallbackEpoch := g.history.URLTestGeneration(fallbackTag, fallbackTarget)\n\tconn, err := fallback.DialContext(ctx, network, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback dial via ", fallback.Tag()))\n\t\tcommitted := true\n\t\tif isPathDeadDialError(err) || !E.IsClosedOrCanceled(err) { // not when the app canceled it\n\t\t\tcommitted = g.history.CommitURLTestProbe(fallbackTag, fallbackClearSeq, fallbackEpoch, fallbackTarget, nil, true, true)\n\t\t}\n\t\tif committed && isPathDeadDialError(err) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false, primaryCommitted\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(network, fallback)\n\treturn conn, true, primaryCommitted\n}\n' \
                      --replace-fail \
                      $'func (g *URLTestGroup) penaltyFailoverListen(ctx context.Context, destination M.Socksaddr, failed adapter.Outbound, listenErr error) (conn net.PacketConn, ok bool) {\n\tif !isPathDeadDialError(listenErr) {\n\t\treturn nil, false\n\t}\n\tg.history.DeleteURLTestHistory(RealTag(failed, N.NetworkUDP))\n\tg.penaltyAdd(failed.Tag())\n\tg.maybeForceRetest()\n\tfallback := g.fallbackFor(N.NetworkUDP, failed)\n\tif fallback == nil {\n\t\treturn nil, false\n\t}\n\tconn, err := fallback.ListenPacket(ctx, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback listen via ", fallback.Tag()))\n\t\tif isPathDeadDialError(err) {\n\t\t\tg.history.DeleteURLTestHistory(RealTag(fallback, N.NetworkUDP))\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(N.NetworkUDP, fallback)\n\treturn conn, true\n}\n' \
                      $'func (g *URLTestGroup) penaltyFailoverListen(ctx context.Context, destination M.Socksaddr, failed adapter.Outbound, listenErr error) (conn net.PacketConn, ok bool) {\n\tfailedTag, failedTarget := realURLTestTarget(failed, N.NetworkUDP)\n\tclearSeq, detourEpoch := g.history.URLTestGeneration(failedTag, failedTarget)\n\tconn, ok, _ = g.penaltyFailoverListenAt(ctx, destination, failed, failedTag, failedTarget, clearSeq, detourEpoch, listenErr)\n\treturn conn, ok\n}\n\nfunc (g *URLTestGroup) penaltyFailoverListenAt(ctx context.Context, destination M.Socksaddr, failed adapter.Outbound, failedTag string, failedTarget adapter.Outbound, clearSeq uint64, detourEpoch uint64, listenErr error) (conn net.PacketConn, ok bool, primaryCommitted bool) {\n\tif !isPathDeadDialError(listenErr) {\n\t\treturn nil, false, false\n\t}\n\tprimaryCommitted = g.history.CommitURLTestProbe(failedTag, clearSeq, detourEpoch, failedTarget, nil, true, true)\n\tif primaryCommitted {\n\t\tg.penaltyAdd(failed.Tag())\n\t\tg.maybeForceRetest()\n\t}\n\tfallback := g.fallbackFor(N.NetworkUDP, failed)\n\tif fallback == nil {\n\t\treturn nil, false, primaryCommitted\n\t}\n\tfallbackTag, fallbackTarget := realURLTestTarget(fallback, N.NetworkUDP)\n\tfallbackClearSeq, fallbackEpoch := g.history.URLTestGeneration(fallbackTag, fallbackTarget)\n\tconn, err := fallback.ListenPacket(ctx, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback listen via ", fallback.Tag()))\n\t\tif isPathDeadDialError(err) && g.history.CommitURLTestProbe(fallbackTag, fallbackClearSeq, fallbackEpoch, fallbackTarget, nil, true, true) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false, primaryCommitted\n\t}\n\tg.penaltyReset(fallback.Tag())\n\tg.moveSelection(N.NetworkUDP, fallback)\n\treturn conn, true, primaryCommitted\n}\n'
                  else
                    substituteInPlace protocol/group/h_urltest_modes.go \
                      --replace-fail \
                      $'\tconn, err := fallback.DialContext(ctx, network, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback dial via ", fallback.Tag()))\n\t\tg.history.DeleteURLTestHistory(fallback.Tag())\n\t\tif isPathDeadDialError(err) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false\n\t}\n' \
                      $'\tfallbackTag, fallbackTarget := realURLTestTarget(fallback, network)\n\tfallbackClearSeq, fallbackEpoch := g.history.URLTestGeneration(fallbackTag, fallbackTarget)\n\tconn, err := fallback.DialContext(ctx, network, destination)\n\tif err != nil {\n\t\tg.logger.Error(E.Cause(err, "fallback dial via ", fallback.Tag()))\n\t\tif g.history.CommitURLTestProbe(fallbackTag, fallbackClearSeq, fallbackEpoch, fallbackTarget, nil, true, true) && isPathDeadDialError(err) {\n\t\t\tg.penaltyAdd(fallback.Tag())\n\t\t\tg.maybeForceRetest()\n\t\t}\n\t\treturn nil, false\n\t}\n'
                  fi
                fi
                # Skip explicit URL-test group probes and reject in-flight results on endpoints without an active exit node
                if [[ -f protocol/group/urltest.go ]] && ! grep -qF 'func canURLTestDetour(' protocol/group/urltest.go; then
                  substituteInPlace protocol/group/urltest.go \
                    --replace-fail \
                    $'\tfor _, detour := range g.outbounds {\n\t\tif !common.Contains(detour.Network(), network) {\n\t\t\tcontinue\n\t\t}\n\t\thistory := g.history.LoadURLTestHistory(RealTag(detour, network))\n' \
                    $'\tif minOutbound != nil && !canURLTestDetour(minOutbound, network) {\n\t\tminOutbound = nil\n\t\tminDelay = 0\n\t}\n\tfor _, detour := range g.outbounds {\n\t\tif !common.Contains(detour.Network(), network) || !canURLTestDetour(detour, network) {\n\t\t\tcontinue\n\t\t}\n\t\thistory := g.history.LoadURLTestHistory(RealTag(detour, network))\n'
                  if grep -qF 'penaltyFailoverListen(' protocol/group/urltest.go; then
                    substituteInPlace protocol/group/urltest.go \
                      --replace-fail \
                      $'\tconn, err := outbound.DialContext(ctx, network, destination)\n\tif err == nil {\n\t\ts.group.penaltyReset(outbound.Tag()) //H: proof of life\n\t\treturn s.group.interruptGroup.NewConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\tif conn, ok := s.group.penaltyFailoverDial(ctx, network, destination, outbound, err); ok { //H: one more try through the best other member, before upstream\'s check: it moves the selection without closing live connections\n\t\treturn s.group.interruptGroup.NewConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil //H\n\t} //H\n\tif !E.IsClosedOrCanceled(err) {\n\t\ts.group.history.DeleteURLTestHistory(RealTag(outbound, N.NetworkName(network)))\n\t\ts.PerformUpdateCheck()\n\t}\n' \
                      $'\toutboundTag, target := realURLTestTarget(outbound, network)\n\tclearSeq, detourEpoch := s.group.history.URLTestGeneration(outboundTag, target)\n\tconn, err := outbound.DialContext(ctx, network, destination)\n\tif err == nil {\n\t\ts.group.penaltyReset(outbound.Tag()) //H: proof of life\n\t\treturn s.group.interruptGroup.NewConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\tconn, ok, primaryCommitted := s.group.penaltyFailoverDialAt(ctx, network, destination, outbound, outboundTag, target, clearSeq, detourEpoch, err)\n\tif ok { //H: one more try through the best other member, before upstream\'s check: it moves the selection without closing live connections\n\t\treturn s.group.interruptGroup.NewConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil //H\n\t} //H\n\tif !E.IsClosedOrCanceled(err) && (primaryCommitted || (!isPathDeadDialError(err) && s.group.history.CommitURLTestProbe(outboundTag, clearSeq, detourEpoch, target, nil, true, true))) {\n\t\ts.PerformUpdateCheck()\n\t}\n' \
                      --replace-fail \
                      $'\tconn, err := outbound.ListenPacket(ctx, destination)\n\tif err == nil {\n\t\ts.group.penaltyReset(outbound.Tag()) //H: proof of life\n\t\treturn s.group.interruptGroup.NewPacketConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\tif conn, ok := s.group.penaltyFailoverListen(ctx, destination, outbound, err); ok { //H: as DialContext\n\t\treturn s.group.interruptGroup.NewPacketConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil //H\n\t} //H\n\tif !E.IsClosedOrCanceled(err) {\n\t\ts.group.history.DeleteURLTestHistory(RealTag(outbound, N.NetworkUDP))\n\t\ts.PerformUpdateCheck()\n\t}\n' \
                      $'\toutboundTag, target := realURLTestTarget(outbound, N.NetworkUDP)\n\tclearSeq, detourEpoch := s.group.history.URLTestGeneration(outboundTag, target)\n\tconn, err := outbound.ListenPacket(ctx, destination)\n\tif err == nil {\n\t\ts.group.penaltyReset(outbound.Tag()) //H: proof of life\n\t\treturn s.group.interruptGroup.NewPacketConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\tconn, ok, primaryCommitted := s.group.penaltyFailoverListenAt(ctx, destination, outbound, outboundTag, target, clearSeq, detourEpoch, err)\n\tif ok { //H: as DialContext\n\t\treturn s.group.interruptGroup.NewPacketConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil //H\n\t} //H\n\tif !E.IsClosedOrCanceled(err) && (primaryCommitted || (!isPathDeadDialError(err) && s.group.history.CommitURLTestProbe(outboundTag, clearSeq, detourEpoch, target, nil, true, true))) {\n\t\ts.PerformUpdateCheck()\n\t}\n'
                  else
                    substituteInPlace protocol/group/urltest.go \
                      --replace-fail \
                      $'\tconn, err := outbound.DialContext(ctx, network, destination)\n\tif err == nil {\n\t\ts.group.penaltyReset(outbound.Tag()) //H: proof of life\n\t\treturn s.group.interruptGroup.NewConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\ts.group.history.DeleteURLTestHistory(outbound.Tag())\n' \
                      $'\toutboundTag, target := realURLTestTarget(outbound, network)\n\tclearSeq, detourEpoch := s.group.history.URLTestGeneration(outboundTag, target)\n\tconn, err := outbound.DialContext(ctx, network, destination)\n\tif err == nil {\n\t\ts.group.penaltyReset(outbound.Tag()) //H: proof of life\n\t\treturn s.group.interruptGroup.NewConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\ts.group.history.CommitURLTestProbe(outboundTag, clearSeq, detourEpoch, target, nil, true, true)\n' \
                      --replace-fail \
                      $'\tconn, err := outbound.ListenPacket(ctx, destination)\n\tif err == nil {\n\t\treturn s.group.interruptGroup.NewPacketConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\ts.group.history.DeleteURLTestHistory(outbound.Tag())\n' \
                      $'\toutboundTag, target := realURLTestTarget(outbound, N.NetworkUDP)\n\tclearSeq, detourEpoch := s.group.history.URLTestGeneration(outboundTag, target)\n\tconn, err := outbound.ListenPacket(ctx, destination)\n\tif err == nil {\n\t\treturn s.group.interruptGroup.NewPacketConn(conn, interrupt.IsExternalConnectionFromContext(ctx)), nil\n\t}\n\ts.logger.ErrorContext(ctx, err)\n\ts.group.history.CommitURLTestProbe(outboundTag, clearSeq, detourEpoch, target, nil, true, true)\n'
                  fi
                  if grep -qF 'testBatch.outdated()' protocol/group/urltest.go; then
                    substituteInPlace protocol/group/urltest.go \
                      --replace-fail \
                      $'\tfailedAt map[string]time.Time //H: when each of deleted failed\n' \
                      $'\tfailedAt map[string]time.Time //H: when each of deleted failed\n\tprobes   map[string]urlTestProbe\n' \
                      --replace-fail \
                      $'\t\tfailedAt: make(map[string]time.Time), //H\n' \
                      $'\t\tfailedAt: make(map[string]time.Time), //H\n\t\tprobes:   make(map[string]urlTestProbe),\n' \
                      --replace-fail \
                      $'\thistory.UpdateURLTestHistory(testBatch.stored, testBatch.outdated()) //H: not a result newer than the failure\n' \
                      $'\ttestBatch.commitHistory()\n' \
                      --replace-fail \
                      $'\t\tdefault:\n\t\t\thistory := b.history.LoadURLTestHistory(tag)\n\t\t\tif !force && history != nil && time.Since(history.Time) < interval {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tb.checked[tag] = true\n\t\t\tb.batch.Go(tag, func() (any, error) {\n' \
                      $'\t\tdefault:\n\t\t\tclearSeq, detourEpoch, ok := b.history.PrepareURLTestProbe(tag, detour)\n\t\t\tif !ok {\n\t\t\t\tb.checked[tag] = true\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\thistory := b.history.LoadURLTestHistory(tag)\n\t\t\tif !force && history != nil && time.Since(history.Time) < interval {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tb.checked[tag] = true\n\t\t\tb.access.Lock()\n\t\t\tb.probes[tag] = urlTestProbe{clearSeq: clearSeq, detourEpoch: detourEpoch, detour: detour}\n\t\t\tb.access.Unlock()\n\t\t\tb.batch.Go(tag, func() (any, error) {\n'
                    cat >> protocol/group/urltest.go <<'EOF'

        type urlTestProbe struct {
        	clearSeq    uint64
        	detourEpoch uint64
        	detour      adapter.Outbound
        }

        func (b *urlTestBatch) commitHistory() {
        	b.access.Lock()
        	defer b.access.Unlock()
        	for _, tag := range b.deleted {
        		probe := b.probes[tag]
        		if b.history.CommitURLTestProbe(tag, probe.clearSeq, probe.detourEpoch, probe.detour, &adapter.URLTestHistory{Time: b.failedAt[tag]}, true, false) {
        			delete(b.result, tag)
        		}
        	}
        	for tag, hist := range b.stored {
        		probe := b.probes[tag]
        		if b.history.CommitURLTestProbe(tag, probe.clearSeq, probe.detourEpoch, probe.detour, hist, false, false) {
        			b.result[tag] = hist.Delay
        		} else if latest := b.history.LoadURLTestHistory(tag); latest != nil && latest.Delay != urltest.FailedDelay && latest.Time.After(hist.Time) {
        			b.result[tag] = latest.Delay
        		} else {
        			delete(b.result, tag)
        		}
        	}
        }
        EOF
                  elif grep -qF 'b.deleted = append(b.deleted, tag)' protocol/group/urltest.go; then
                    substituteInPlace protocol/group/urltest.go \
                      --replace-fail \
                      $'\t\tdefault:\n\t\t\thistory := b.history.LoadURLTestHistory(tag)\n\t\t\tif !force && history != nil && time.Since(history.Time) < interval {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tb.checked[tag] = true\n\t\t\tb.batch.Go(tag, func() (any, error) {\n' \
                      $'\t\tdefault:\n\t\t\tclearSeq, detourEpoch, ok := b.history.PrepareURLTestProbe(tag, detour)\n\t\t\tif !ok {\n\t\t\t\tb.checked[tag] = true\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\thistory := b.history.LoadURLTestHistory(tag)\n\t\t\tif !force && history != nil && time.Since(history.Time) < interval {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tb.checked[tag] = true\n\t\t\tb.batch.Go(tag, func() (any, error) {\n' \
                      --replace-fail \
                      $'\t\t\t\tif testResult.err != nil {\n\t\t\t\t\tif b.ctx.Err() != nil {\n\t\t\t\t\t\treturn nil, nil\n\t\t\t\t\t}\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " unavailable: ", testResult.err)\n\t\t\t\t\tb.access.Lock()\n\t\t\t\t\tb.deleted = append(b.deleted, tag)\n\t\t\t\t\tb.access.Unlock()\n\t\t\t\t} else {\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " available: ", testResult.delay, "ms")\n\t\t\t\t\tb.access.Lock()\n\t\t\t\t\tb.stored[tag] = &adapter.URLTestHistory{\n\t\t\t\t\t\tTime:  time.Now(),\n\t\t\t\t\t\tDelay: testResult.delay,\n\t\t\t\t\t}\n\t\t\t\t\tb.result[tag] = testResult.delay\n\t\t\t\t\tb.access.Unlock()\n\t\t\t\t}\n' \
                      $'\t\t\t\tif testResult.err != nil {\n\t\t\t\t\tif b.ctx.Err() != nil {\n\t\t\t\t\t\treturn nil, nil\n\t\t\t\t\t}\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " unavailable: ", testResult.err)\n\t\t\t\t\tb.history.CommitURLTestProbe(tag, clearSeq, detourEpoch, detour, nil, true, false)\n\t\t\t\t} else {\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " available: ", testResult.delay, "ms")\n\t\t\t\t\tif b.history.CommitURLTestProbe(tag, clearSeq, detourEpoch, detour, &adapter.URLTestHistory{\n\t\t\t\t\t\tTime:  time.Now(),\n\t\t\t\t\t\tDelay: testResult.delay,\n\t\t\t\t\t}, false, false) {\n\t\t\t\t\t\tb.access.Lock()\n\t\t\t\t\t\tb.result[tag] = testResult.delay\n\t\t\t\t\t\tb.access.Unlock()\n\t\t\t\t\t}\n\t\t\t\t}\n'
                  else
                    substituteInPlace protocol/group/urltest.go \
                      --replace-fail \
                      $'\t\tdefault:\n\t\t\thistory := b.history.LoadURLTestHistory(tag)\n\t\t\tif !force && history != nil && time.Since(history.Time) < interval {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tb.checked[tag] = true\n\t\t\tb.batch.Go(tag, func() (any, error) {\n' \
                      $'\t\tdefault:\n\t\t\tclearSeq, detourEpoch, ok := b.history.PrepareURLTestProbe(tag, detour)\n\t\t\tif !ok {\n\t\t\t\tb.checked[tag] = true\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\thistory := b.history.LoadURLTestHistory(tag)\n\t\t\tif !force && history != nil && time.Since(history.Time) < interval {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tb.checked[tag] = true\n\t\t\tb.batch.Go(tag, func() (any, error) {\n' \
                      --replace-fail \
                      $'\t\t\t\tif testResult.err != nil {\n\t\t\t\t\tif b.ctx.Err() != nil {\n\t\t\t\t\t\treturn nil, nil\n\t\t\t\t\t}\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " unavailable: ", testResult.err)\n\t\t\t\t\tb.history.DeleteURLTestHistory(tag)\n\t\t\t\t} else {\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " available: ", testResult.delay, "ms")\n\t\t\t\t\tb.history.StoreURLTestHistory(tag, &adapter.URLTestHistory{\n\t\t\t\t\t\tTime:  time.Now(),\n\t\t\t\t\t\tDelay: testResult.delay,\n\t\t\t\t\t})\n\t\t\t\t\tb.access.Lock()\n\t\t\t\t\tb.result[tag] = testResult.delay\n\t\t\t\t\tb.access.Unlock()\n\t\t\t\t}\n' \
                      $'\t\t\t\tif testResult.err != nil {\n\t\t\t\t\tif b.ctx.Err() != nil {\n\t\t\t\t\t\treturn nil, nil\n\t\t\t\t\t}\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " unavailable: ", testResult.err)\n\t\t\t\t\tb.history.CommitURLTestProbe(tag, clearSeq, detourEpoch, detour, nil, true, true)\n\t\t\t\t} else {\n\t\t\t\t\tb.logger.Debug("outbound ", tag, " available: ", testResult.delay, "ms")\n\t\t\t\t\tif b.history.CommitURLTestProbe(tag, clearSeq, detourEpoch, detour, &adapter.URLTestHistory{\n\t\t\t\t\t\tTime:  time.Now(),\n\t\t\t\t\t\tDelay: testResult.delay,\n\t\t\t\t\t}, false, true) {\n\t\t\t\t\t\tb.access.Lock()\n\t\t\t\t\t\tb.result[tag] = testResult.delay\n\t\t\t\t\t\tb.access.Unlock()\n\t\t\t\t\t}\n\t\t\t\t}\n'
                  fi
                  cat >> protocol/group/urltest.go <<'EOF'

        func realURLTestTarget(detour adapter.Outbound, network string) (string, adapter.Outbound) {
        	for {
        		group, isGroup := detour.(adapter.OutboundGroup)
        		if !isGroup {
        			return detour.Tag(), detour
        		}
        		next := group.Selected(network)
        		if next == nil || next == detour {
        			return detour.Tag(), detour
        		}
        		detour = next
        	}
        }

        func canURLTestDetour(detour adapter.Outbound, network string) bool {
        	_, target := realURLTestTarget(detour, network)
        	if checker, ok := target.(interface{ CanURLTest() bool }); ok {
        		return checker.CanURLTest()
        	}
        	return true
        }
        EOF
                fi
                # Skip public-internet monitoring URL tests on Tailscale endpoints without an active exit node
                if [[ -f protocol/tailscale/endpoint.go ]] && ! grep -qF 'func (t *Endpoint) CanURLTest()' protocol/tailscale/endpoint.go; then
                  if grep -qF 't.client.SetExitNode(ctx, stableID)' protocol/tailscale/endpoint.go; then
                    sed -i -E 's/^(\tstarted[ \t]+atomic\.Bool)$/\1\n\turlTestEpoch      atomic.Uint64\n\turlTestAccess     sync.Mutex\n\tlastExitNodeID    string/' protocol/tailscale/endpoint.go
                    grep -qF 'lastExitNodeID' protocol/tailscale/endpoint.go
                    substituteInPlace protocol/tailscale/endpoint.go \
                      --replace-fail \
                      $'\t"github.com/sagernet/sing-box/common/iponly"\n' \
                      $'\t"github.com/sagernet/sing-box/common/iponly"\n\t"github.com/sagernet/sing-box/common/monitoring"\n' \
                      --replace-fail \
                      $'\tt.started.Store(true)\n\tscope.Add(func() error {\n\t\tt.started.Store(false)\n\t\treturn nil\n\t})\n' \
                      $'\tt.started.Store(true)\n\tt.syncMonitoringState(!t.CanURLTest())\n\tgo t.watchExitNode(scope.Context())\n\tscope.Add(func() error {\n\t\tt.started.Store(false)\n\t\tt.urlTestEpoch.Add(1)\n\t\treturn nil\n\t})\n' \
                      --replace-fail \
                      $'\treturn t.client.SetExitNode(ctx, stableID)\n' \
                      $'\terr := t.client.SetExitNode(ctx, stableID)\n\tif err == nil {\n\t\tt.syncMonitoringState(false)\n\t}\n\treturn err\n' \
                      --replace-fail \
                      $'\terr := t.client.Logout(ctx)\n\tif err != nil {\n\t\treturn E.Cause(err, "tailscale logout")\n\t}\n\treturn nil\n' \
                      $'\terr := t.client.Logout(ctx)\n\tif err != nil {\n\t\treturn E.Cause(err, "tailscale logout")\n\t}\n\tt.syncMonitoringState(false)\n\treturn nil\n'
                    cat >> protocol/tailscale/endpoint.go <<'EOF'

        func (t *Endpoint) activeExitNodeID() string {
        	if !t.started.Load() || t.client == nil {
        		return ""
        	}
        	snapshot := t.client.Snapshot()
        	if snapshot == nil || snapshot.ExitNode == nil {
        		return ""
        	}
        	return cmp.Or(snapshot.ExitNode.StableID, "active")
        }

        func (t *Endpoint) CanURLTest() bool {
        	return t.activeExitNodeID() != ""
        }

        func (t *Endpoint) URLTestEpoch() uint64 {
        	return t.urlTestEpoch.Load()
        }

        func (t *Endpoint) syncMonitoringState(forceNotify bool) {
        	t.urlTestAccess.Lock()
        	exitNodeID := t.activeExitNodeID()
        	changed := exitNodeID != t.lastExitNodeID
        	t.lastExitNodeID = exitNodeID
        	if !changed && !forceNotify {
        		t.urlTestAccess.Unlock()
        		return
        	}
        	t.urlTestEpoch.Add(1)
        	t.urlTestAccess.Unlock()
        	if monitor := monitoring.Get(t.ctx); monitor != nil {
        		monitor.ResetURLTestFor(t)
        	}
        }

        func (t *Endpoint) watchExitNode(ctx context.Context) {
        	for {
        		snapshot := t.client.Snapshot()
        		t.syncMonitoringState(false)
        		select {
        		case <-ctx.Done():
        			return
        		case <-snapshot.Changed:
        		}
        	}
        }
        EOF
                  else
                    substituteInPlace protocol/tailscale/endpoint.go \
                      --replace-fail \
                      $'\t"github.com/sagernet/sing-box/common/dialer"\n' \
                      $'\t"github.com/sagernet/sing-box/common/dialer"\n\t"github.com/sagernet/sing-box/common/monitoring"\n' \
                      --replace-fail \
                      $'\tstarted             atomic.Bool\n\tsystemDialer        *dialer.DefaultDialer\n' \
                      $'\tstarted             atomic.Bool\n\turlTestEpoch        atomic.Uint64\n\tsystemDialer        *dialer.DefaultDialer\n' \
                      --replace-fail \
                      $'\tgo t.watchState(scope.Context())\n\tt.started.Store(true)\n' \
                      $'\tgo t.watchState(scope.Context())\n\tt.started.Store(true)\n\tif t.exitNode == "" && !t.CanURLTest() {\n\t\tt.notifyMonitoring()\n\t}\n' \
                      --replace-fail \
                      $'\tscope.Add(func() error {\n\t\tt.started.Store(false)\n\t\treturn nil\n\t})\n' \
                      $'\tscope.Add(func() error {\n\t\tt.started.Store(false)\n\t\tt.urlTestEpoch.Add(1)\n\t\treturn nil\n\t})\n' \
                      --replace-fail \
                      $'\t_, err = t.server.ExportLocalBackend().EditPrefs(perfs)\n\treturn err\n}\n\nfunc (t *Endpoint) SetTailscaleExitNode(' \
                      $'\t_, err = t.server.ExportLocalBackend().EditPrefs(perfs)\n\tif err == nil {\n\t\tt.notifyMonitoring()\n\t}\n\treturn err\n}\n\nfunc (t *Endpoint) SetTailscaleExitNode(' \
                      --replace-fail \
                      $'\t_, err := t.server.ExportLocalBackend().EditPrefs(perfs)\n\tif err != nil {\n\t\treturn E.Cause(err, "update prefs")\n\t}\n\treturn nil\n}\n\nfunc (t *Endpoint) Logout(' \
                      $'\t_, err := t.server.ExportLocalBackend().EditPrefs(perfs)\n\tif err != nil {\n\t\treturn E.Cause(err, "update prefs")\n\t}\n\tt.notifyMonitoring()\n\treturn nil\n}\n\nfunc (t *Endpoint) Logout(' \
                      --replace-fail \
                      $'\terr := common.Must1(t.server.LocalClient()).Logout(ctx)\n\tif err != nil {\n\t\treturn E.Cause(err, "tailscale logout")\n\t}\n' \
                      $'\terr := common.Must1(t.server.LocalClient()).Logout(ctx)\n\tif err != nil {\n\t\treturn E.Cause(err, "tailscale logout")\n\t}\n\tdefer t.notifyMonitoring()\n'
                    cat >> protocol/tailscale/endpoint.go <<'EOF'

        func (t *Endpoint) CanURLTest() bool {
        	localBackend := t.localBackend.Load()
        	if localBackend == nil {
        		return false
        	}
        	prefs := localBackend.Prefs()
        	return prefs.Valid() && (prefs.ExitNodeID() != "" || prefs.ExitNodeIP().IsValid())
        }

        func (t *Endpoint) URLTestEpoch() uint64 {
        	return t.urlTestEpoch.Load()
        }

        func (t *Endpoint) notifyMonitoring() {
        	t.urlTestEpoch.Add(1)
        	if monitor := monitoring.Get(t.ctx); monitor != nil {
        		monitor.ResetURLTestFor(t)
        	}
        }
        EOF
                  fi
                fi
                if [[ -f common/monitoring/h_registry_carry.go ]]; then
                  if ! grep -qF 'state.resetSeq = old.resetSeq' common/monitoring/h_registry_carry.go; then
                    substituteInPlace common/monitoring/h_registry_carry.go \
                      --replace-fail \
                      $'func (state *outboundState) takeLocked(old *outboundState) {\n' \
                      $'func (state *outboundState) takeLocked(old *outboundState) {\n\tstate.resetSeq = old.resetSeq\n\tstate.takeRunningTestLocked(old)\n' \
                      --replace-fail \
                      $'\t\tif state.tentative && !old.tentative || old.history.Time.After(state.history.Time) {\n' \
                      $'\t\tif old.resetSeq > state.resetSeq || (old.resetSeq == state.resetSeq && (state.tentative && !old.tentative || old.history.Time.After(state.history.Time))) {\n'
                  fi
                elif [[ -f common/monitoring/h_registry.go ]] && ! grep -qF 'state.resetSeq = old.resetSeq' common/monitoring/h_registry.go; then
                  substituteInPlace common/monitoring/h_registry.go \
                    --replace-fail \
                    $'\t\t\tif old.outbound == outbound {\n\t\t\t\tstate.invalid = old.invalid\n' \
                    $'\t\t\tif old.outbound == outbound {\n\t\t\t\tstate.resetSeq = old.resetSeq\n\t\t\t\tstate.takeRunningTestLocked(old)\n\t\t\t\tstate.invalid = old.invalid\n'
                fi
                if [[ -f common/monitoring/h_registry.go ]] && ! grep -qF 'state.resetSeq = old.resetSeq + 1' common/monitoring/h_registry.go; then
                  if grep -qF 'if old.tentative {' common/monitoring/h_registry.go; then
                    substituteInPlace common/monitoring/h_registry.go \
                      --replace-fail \
                      $'\t\t\t} else {\n\t\t\t\tstate.history = old.history\n' \
                      $'\t\t\t} else {\n\t\t\t\tstate.resetSeq = old.resetSeq + 1\n\t\t\t\tstate.history = old.history\n'
                  else
                    substituteInPlace common/monitoring/h_registry.go \
                      --replace-fail \
                      $'\t\t\t} else {\n\t\t\t\tstate.from_cache = state.history.Delay != 0\n' \
                      $'\t\t\t} else {\n\t\t\t\tstate.resetSeq = old.resetSeq + 1\n\t\t\t\tstate.from_cache = state.history.Delay != 0\n'
                  fi
                fi
                if [[ -f common/monitoring/h_registry.go ]] && grep -qF '} else if _, isGroup := outbound.(adapter.OutboundGroup); !isGroup {' common/monitoring/h_registry.go; then
                  substituteInPlace common/monitoring/h_registry.go \
                    --replace-fail \
                    $'\t\t} else if _, isGroup := outbound.(adapter.OutboundGroup); !isGroup {\n' \
                    $'\t\t} else if _, isGroup := outbound.(adapter.OutboundGroup); !isGroup && canURLTest(outbound) {\n'
                fi
                if [[ -f common/monitoring/h_registry.go ]] && ! grep -qF 'm.resetAccess.Lock()' common/monitoring/h_registry.go; then
                  if grep -qF 'carryLate(previous, registry)' common/monitoring/h_registry.go; then
                    substituteInPlace common/monitoring/h_registry.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) Reload() error {\n\tm.reloadAccess.Lock()\n\tdefer m.reloadAccess.Unlock()\n\tprevious := m.reg()\n\tregistry, err := m.buildRegistry(previous)\n\tif err != nil {\n\t\treturn err\n\t}\n\tm.registry.Store(registry)\n\tcarryLate(previous, registry)\n' \
                      $'func (m *OutboundMonitoring) Reload() error {\n\tm.reloadAccess.Lock()\n\tdefer m.reloadAccess.Unlock()\n\tm.resetAccess.Lock()\n\tprevious := m.reg()\n\tregistry, err := m.buildRegistry(previous)\n\tif err != nil {\n\t\tm.resetAccess.Unlock()\n\t\treturn err\n\t}\n\tm.registry.Store(registry)\n\tcarryLate(previous, registry)\n\tclearedDisabled := m.purgeDisabledLocked(previous, registry)\n\tm.resetAccess.Unlock()\n\tif clearedDisabled {\n\t\tif notifier, ok := m.history.(interface{ NotifyUpdated() }); ok {\n\t\t\tnotifier.NotifyUpdated()\n\t\t}\n\t\tif m.cache != nil && m.cacheDirty.Load() {\n\t\t\t_ = m.saveHistory()\n\t\t}\n\t}\n'
                  else
                    substituteInPlace common/monitoring/h_registry.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) Reload() error {\n\tm.reloadAccess.Lock()\n\tdefer m.reloadAccess.Unlock()\n\tprevious := m.reg()\n\tregistry, err := m.buildRegistry(previous)\n\tif err != nil {\n\t\treturn err\n\t}\n\tm.registry.Store(registry)\n' \
                      $'func (m *OutboundMonitoring) Reload() error {\n\tm.reloadAccess.Lock()\n\tdefer m.reloadAccess.Unlock()\n\tm.resetAccess.Lock()\n\tprevious := m.reg()\n\tregistry, err := m.buildRegistry(previous)\n\tif err != nil {\n\t\tm.resetAccess.Unlock()\n\t\treturn err\n\t}\n\tm.registry.Store(registry)\n\tclearedDisabled := m.purgeDisabledLocked(previous, registry)\n\tm.resetAccess.Unlock()\n\tif clearedDisabled {\n\t\tif notifier, ok := m.history.(interface{ NotifyUpdated() }); ok {\n\t\t\tnotifier.NotifyUpdated()\n\t\t}\n\t\tif m.cache != nil && m.cacheDirty.Load() {\n\t\t\t_ = m.saveHistory()\n\t\t}\n\t}\n'
                  fi
                fi
                if [[ -f common/monitoring/h_ipv6.go ]] && ! grep -qF 'm.resetAccess.RLock()' common/monitoring/h_ipv6.go; then
                  substituteInPlace common/monitoring/h_ipv6.go \
                    --replace-fail \
                    $'func (m *OutboundMonitoring) ObserveIPv6(tag string, carried bool) {\n\treg := m.reg()\n\tif reg == nil || tag == "" {\n\t\treturn\n\t}\n\tleaf := m.ipv6Leaf(reg, tag)\n' \
                    $'func (m *OutboundMonitoring) ObserveIPv6(tag string, carried bool) {\n\tm.resetAccess.RLock()\n\tdefer m.resetAccess.RUnlock()\n\treg := m.reg()\n\tif reg == nil || tag == "" {\n\t\treturn\n\t}\n\tleaf := m.ipv6Leaf(reg, tag)\n\tif state, ok := reg.outbounds[leaf]; ok && !canURLTest(state.outbound) {\n\t\treturn\n\t}\n'
                fi
                if [[ -f common/monitoring/h_settle.go ]] && ! grep -qF 'resetSeq:    task.resetSeq,' common/monitoring/h_settle.go; then
                  substituteInPlace common/monitoring/h_settle.go \
                    --replace-fail \
                    $'\toutcome := testOutcome{\n\t\toutboundTag: task.outboundTag,\n' \
                    $'\toutcome := testOutcome{\n\t\toutboundTag: task.outboundTag,\n\t\toutbound:    state.outbound,\n\t\tresetSeq:    task.resetSeq,\n' \
                    --replace-fail \
                    $'func (m *OutboundMonitoring) applyInterim(task *testTask, state *outboundState, history adapter.URLTestHistory, tentative bool) {\n\tif task.settled.Load() {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n' \
                    $'func (m *OutboundMonitoring) applyInterim(task *testTask, state *outboundState, history adapter.URLTestHistory, tentative bool) {\n\tif task.settled.Load() {\n\t\treturn\n\t}\n\tm.resetAccess.RLock()\n\tresetLocked := true\n\tdefer func() {\n\t\tif resetLocked {\n\t\t\tm.resetAccess.RUnlock()\n\t\t}\n\t}()\n\tcurrent := m.getState(task.outboundTag)\n\tif current == nil || current.outbound != state.outbound || !canURLTest(current.outbound) {\n\t\treturn\n\t}\n\tstate = current\n\tstate.mu.Lock()\n\tif task.settled.Load() || task.resetSeq != state.resetSeq {\n\t\tstate.mu.Unlock()\n\t\treturn\n\t}\n' \
                    --replace-fail \
                    $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tm.emitGroupEvent(groupTags)\n' \
                    $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tresetLocked = false\n\tm.resetAccess.RUnlock()\n\tm.emitGroupEvent(groupTags)\n'
                  if grep -qF 'm.history.StoreURLTestHistory(task.outboundTag, &state.history)' common/monitoring/h_settle.go; then
                    substituteInPlace common/monitoring/h_settle.go \
                      --replace-fail \
                      $'\tif !tentative {\n\t\tm.history.StoreURLTestHistory(task.outboundTag, &state.history)\n\t}\n' \
                      $'\tif !tentative {\n\t\tm.storeHistory(task.outboundTag, state.history)\n\t}\n'
                  fi
                  if grep -qF 'recorded := m.withCurrent(' common/monitoring/h_settle.go; then
                    substituteInPlace common/monitoring/h_settle.go \
                      --replace-fail \
                      $'\trecorded := m.withCurrent(state, func(current *outboundState) {\n\t\tif err != nil {\n\t\t\tcurrent.answeredConn.Store(false)\n\t\t}\n\t\tm.applyResult(outcome)\n\t})\n\tif !recorded { // a reload removed or replaced it: this is the old instance\'s result\n\t\tm.handResult(task, outcome)\n\t\treturn\n\t}\n' \
                      $'\tapplied := false\n\trecorded := m.withCurrent(state, func(current *outboundState) {\n\t\tapplied = m.applyResult(outcome) != nil\n\t})\n\tif !recorded || !applied {\n\t\toutcome.history = adapter.URLTestHistory{Time: time.Now(), Delay: TimeoutDelay}\n\t\toutcome.err = errNotRegistered\n\t\tm.handResult(task, outcome)\n\t\treturn\n\t}\n'
                  else
                    substituteInPlace common/monitoring/h_settle.go \
                      --replace-fail \
                      $'\tm.applyResult(outcome)\n\tm.keepTopNoted(task.outboundTag)\n' \
                      $'\tif m.applyResult(outcome) == nil {\n\t\toutcome.history = adapter.URLTestHistory{Time: time.Now(), Delay: TimeoutDelay}\n\t\toutcome.err = errNotRegistered\n\t\tm.handResult(task, outcome)\n\t\treturn\n\t}\n\tm.keepTopNoted(task.outboundTag)\n'
                  fi
                fi
                if [[ -f common/monitoring/h_join.go ]] && ! grep -qF 'state.testResetSeq != task.resetSeq' common/monitoring/h_join.go; then
                  substituteInPlace common/monitoring/h_join.go \
                    --replace-fail \
                    $'func (m *OutboundMonitoring) joinRunningTest(task *testTask, state *outboundState) {\n\tstate.mu.Lock()\n\tdone := state.testDone\n\tstate.mu.Unlock()\n\tm.logger.Info("MONITORING test ", task.outboundTag, ": ", task.reason, ": a test of it runs, taking its result")\n\tselect {\n\tcase <-m.ctx.Done():\n\t\treturn\n\tcase <-done:\n\t}\n\tstate.mu.Lock()\n\tif task.priority {\n\t\tstate.priorityQueued = false\n\t} else {\n\t\tstate.queued = false\n\t\tstate.enqueuedCycle = 0\n\t}\n\thistory := state.history\n\tstate.mu.Unlock()\n\tvar err error\n\tif history.Error != "" || history.Delay >= TimeoutDelay {\n\t\terr = errors.New(history.Error)\n\t}\n' \
                    $'func (m *OutboundMonitoring) joinRunningTest(task *testTask, state *outboundState) {\n\tstate.mu.Lock()\n\tif task.resetSeq != state.resetSeq || (state.testing && state.testResetSeq != task.resetSeq) {\n\t\tstate.mu.Unlock()\n\t\tm.abandon(task, errNotRegistered)\n\t\treturn\n\t}\n\tdone := state.testDone\n\tstate.mu.Unlock()\n\tm.logger.Info("MONITORING test ", task.outboundTag, ": ", task.reason, ": a test of it runs, taking its result")\n\tif done != nil {\n\t\tselect {\n\t\tcase <-m.ctx.Done():\n\t\t\treturn\n\t\tcase <-done:\n\t\t}\n\t}\n\tcurrent := m.getState(task.outboundTag)\n\tif current == nil || current.outbound != state.outbound || !canURLTest(current.outbound) {\n\t\tm.abandon(task, errNotRegistered)\n\t\treturn\n\t}\n\tif current != state {\n\t\tstate.mu.Lock()\n\t\tif task.resetSeq == state.resetSeq {\n\t\t\tif task.priority {\n\t\t\t\tstate.priorityQueued = false\n\t\t\t} else {\n\t\t\t\tstate.queued = false\n\t\t\t\tstate.enqueuedCycle = 0\n\t\t\t}\n\t\t}\n\t\tstate.mu.Unlock()\n\t}\n\tcurrent.mu.Lock()\n\tif task.resetSeq != current.resetSeq {\n\t\tcurrent.mu.Unlock()\n\t\tm.abandon(task, errNotRegistered)\n\t\treturn\n\t}\n\tif task.priority {\n\t\tcurrent.priorityQueued = false\n\t} else {\n\t\tcurrent.queued = false\n\t\tcurrent.enqueuedCycle = 0\n\t}\n\thistory := current.history\n\tinvalid := current.invalid\n\tcurrent.mu.Unlock()\n\tvar err error\n\tif invalid || history.Error != "" || history.Delay == 0 || history.Delay >= TimeoutDelay {\n\t\tif history.Error != "" {\n\t\t\terr = errors.New(history.Error)\n\t\t} else {\n\t\t\terr = errNotRegistered\n\t\t}\n\t\tif history.Delay == 0 {\n\t\t\thistory.Delay = TimeoutDelay\n\t\t}\n\t}\n'
                fi
                if [[ -f common/monitoring/h_exit_ipinfo.go ]] && ! grep -qF 'learnIpInfoAt(' common/monitoring/h_exit_ipinfo.go; then
                  if grep -qF 'q := &m.ipWaiting' common/monitoring/h_exit_ipinfo.go; then
                    if grep -qF 'adapter.AcquireOutbound(m.ctx,' common/monitoring/h_exit_ipinfo.go; then
                      acquireOutboundCall='adapter.AcquireOutbound(m.ctx, lookup.out.outbound)'
                    else
                      acquireOutboundCall='adapter.AcquireOutbound(lookup.out.outbound)'
                    fi
                    substituteInPlace common/monitoring/h_exit_ipinfo.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) learnIpInfo(tag string, out *outboundState, due bool, hold func()) {\n\tq := &m.ipWaiting\n\tif m.pause != nil && m.pause.IsDevicePaused() {\n\t\thold()\n\t\treturn\n\t}\n\tq.access.Lock()\n\tif q.asleep || m.ctx.Err() != nil {\n\t\tq.access.Unlock()\n\t\thold()\n\t\treturn\n\t}\n\tif q.awake == nil {\n\t\tq.awake, q.cancel = context.WithCancel(m.ctx)\n\t}\n\tctx := q.awake\n\tif !due {\n\t\tq.access.Unlock()\n\t\tm.learnServerIpInfo(ctx, tag, out, nil)\n\t\thold()\n\t\treturn\n\t}\n\tlookup := ipLookup{ctx, tag, out}\n\t_, running := m.ipLookingUp.LoadOrStore(out.outbound, ctx)\n\tqueued := !running && q.add(m.ipLookups, lookup)\n\tq.access.Unlock()\n\tif running || queued {\n\t\thold()\n\t\treturn\n\t}\n\tgo m.runIpLookup(lookup, hold)\n}\n' \
                      $'func (m *OutboundMonitoring) learnIpInfo(tag string, out *outboundState, due bool, hold func()) {\n\tout.mu.Lock()\n\tseq := out.resetSeq\n\tout.mu.Unlock()\n\tm.learnIpInfoAt(tag, out, seq, due, hold)\n}\n\nfunc (m *OutboundMonitoring) learnIpInfoAt(tag string, out *outboundState, seq uint64, due bool, hold func()) {\n\tif !canURLTest(out.outbound) || (m.pause != nil && m.pause.IsDevicePaused()) {\n\t\thold()\n\t\treturn\n\t}\n\tq := &m.ipWaiting\n\tq.access.Lock()\n\tif q.asleep || m.ctx.Err() != nil {\n\t\tq.access.Unlock()\n\t\thold()\n\t\treturn\n\t}\n\tif q.awake == nil {\n\t\tq.awake, q.cancel = context.WithCancel(m.ctx)\n\t}\n\tctx := q.awake\n\tif !due {\n\t\tq.access.Unlock()\n\t\tm.learnServerIpInfoAt(ctx, tag, out, seq, nil)\n\t\thold()\n\t\treturn\n\t}\n\tlookup := ipLookup{ctx, tag, out, seq}\n\ttoken := ipLookupToken{ctx: ctx, seq: seq}\n\trunning := false\n\tfor {\n\t\tprev, loaded := m.ipLookingUp.LoadOrStore(out.outbound, token)\n\t\tif !loaded {\n\t\t\tbreak\n\t\t}\n\t\tif prevToken, ok := prev.(ipLookupToken); ok && prevToken.ctx == ctx && prevToken.seq >= seq {\n\t\t\trunning = true\n\t\t\tbreak\n\t\t}\n\t\tif m.ipLookingUp.CompareAndSwap(out.outbound, prev, token) {\n\t\t\tbreak\n\t\t}\n\t}\n\tqueued := !running && q.add(m.ipLookups, lookup)\n\tq.access.Unlock()\n\tif running || queued {\n\t\thold()\n\t\treturn\n\t}\n\tgo m.runIpLookup(lookup, hold)\n}\n' \
                      --replace-fail \
                      $'type ipLookup struct {\n\tctx context.Context\n\ttag string\n\tout *outboundState\n}\n' \
                      $'type ipLookup struct {\n\tctx context.Context\n\ttag string\n\tout *outboundState\n\tseq uint64\n}\n\ntype ipLookupToken struct {\n\tctx context.Context\n\tseq uint64\n}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) runIpLookup(lookup ipLookup, hold func()) {\n\tdefer hold()\n\ttag, out := lookup.tag, lookup.out\n\tinfo := m.lookUpExit(lookup.ctx, tag, out)\n\tm.ipLookingUp.CompareAndDelete(out.outbound, lookup.ctx)\n\tif lookup.ctx.Err() != nil {\n\t\tinfo = nil\n\t}\n\tif info != nil {\n\t\tm.recordExitIpInfo(lookup.ctx, tag, out, info)\n\t}\n\tm.nextIpLookup()\n\tif info != nil {\n\t\tm.saveLateIpInfo()\n\t}\n\tif lookup.ctx.Err() != nil {\n\t\treturn\n\t}\n\tif !m.registeredNow(tag, out) {\n\t\treturn // a hot reload meanwhile replaced it: the server to learn is the new one\'s\n\t}\n\tm.learnServerIpInfo(lookup.ctx, tag, out, info) // the exit tells whether the server is it; held still\n}\n' \
                      $'func (m *OutboundMonitoring) runIpLookup(lookup ipLookup, hold func()) {\n\tdefer hold()\n\ttag, out, seq := lookup.tag, lookup.out, lookup.seq\n\ttoken := ipLookupToken{ctx: lookup.ctx, seq: seq}\n\tinfo := m.lookUpExitAt(lookup.ctx, tag, out, seq)\n\tm.ipLookingUp.CompareAndDelete(out.outbound, token)\n\tif lookup.ctx.Err() != nil {\n\t\tinfo = nil\n\t}\n\trecorded := false\n\tif info != nil {\n\t\trecorded = m.recordExitIpInfoAt(lookup.ctx, tag, out, seq, info)\n\t} else {\n\t\trecorded = m.currentAt(tag, out, seq)\n\t}\n\tm.nextIpLookup()\n\tif info != nil && recorded {\n\t\tm.saveLateIpInfo()\n\t}\n\tif lookup.ctx.Err() != nil || !recorded {\n\t\treturn\n\t}\n\tm.learnServerIpInfoAt(lookup.ctx, tag, out, seq, info) // the exit tells whether the server is it; held still\n}\n' \
                      --replace-fail \
                      $'\t\tif lookup.ctx.Err() == nil && m.registeredNow(lookup.tag, lookup.out) {\n\t\t\tgo m.runIpLookup(lookup, '"''${acquireOutboundCall}"$')\n\t\t\treturn\n\t\t}\n\t\tm.ipLookingUp.CompareAndDelete(lookup.out.outbound, lookup.ctx) // closed, asleep or replaced while it waited\n' \
                      $'\t\tif lookup.ctx.Err() == nil && m.currentAt(lookup.tag, lookup.out, lookup.seq) {\n\t\t\tgo m.runIpLookup(lookup, '"''${acquireOutboundCall}"$')\n\t\t\treturn\n\t\t}\n\t\tm.ipLookingUp.CompareAndDelete(lookup.out.outbound, ipLookupToken{ctx: lookup.ctx, seq: lookup.seq}) // closed, asleep or replaced while it waited\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) registeredNow(tag string, out *outboundState) bool {\n\tstate, registered := m.reg().outbounds[tag]\n\treturn registered && state.outbound == out.outbound\n}\n' \
                      $'func (m *OutboundMonitoring) currentAt(tag string, out *outboundState, seq uint64) bool {\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil || !canURLTest(state.outbound) {\n\t\treturn false\n\t}\n\tstate.mu.Lock()\n\tsame := state.resetSeq == seq\n\tstate.mu.Unlock()\n\treturn same\n}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) lookUpExit(parent context.Context, tag string, out *outboundState) *ipinfo.IpInfo {\n\tctx, cancel := context.WithTimeout(parent, ipinfo.LookupTries*m.timeoutFactor(out.outbound)*m.urlTestTimeout)\n' \
                      $'func (m *OutboundMonitoring) lookUpExit(parent context.Context, tag string, out *outboundState) *ipinfo.IpInfo {\n\tout.mu.Lock()\n\tseq := out.resetSeq\n\tout.mu.Unlock()\n\treturn m.lookUpExitAt(parent, tag, out, seq)\n}\n\nfunc (m *OutboundMonitoring) lookUpExitAt(parent context.Context, tag string, out *outboundState, seq uint64) *ipinfo.IpInfo {\n\tif !m.currentAt(tag, out, seq) {\n\t\treturn nil\n\t}\n\tctx, cancel := context.WithTimeout(parent, ipinfo.LookupTries*m.timeoutFactor(out.outbound)*m.urlTestTimeout)\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) recordExitIpInfo(ctx context.Context, tag string, out *outboundState, info *ipinfo.IpInfo) {\n\t// the state of now: a hot reload meanwhile gave every outbound a new one (buildRegistry), and\n\t// what is written to the old one is lost\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil {\n\t\treturn // removed or replaced meanwhile: the answer is about the old one\'s exit\n\t}\n\tstate.mu.Lock()\n\t// Sleep cancels this context before wake can start a newer lookup.\n\tif ctx.Err() != nil {\n\t\tstate.mu.Unlock()\n\t\treturn\n\t}\n' \
                      $'func (m *OutboundMonitoring) recordExitIpInfo(ctx context.Context, tag string, out *outboundState, info *ipinfo.IpInfo) {\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tseq := state.resetSeq\n\tstate.mu.Unlock()\n\tm.recordExitIpInfoAt(ctx, tag, out, seq, info)\n}\n\nfunc (m *OutboundMonitoring) recordExitIpInfoAt(ctx context.Context, tag string, out *outboundState, seq uint64, info *ipinfo.IpInfo) bool {\n\tm.resetAccess.RLock()\n\tresetLocked := true\n\tdefer func() {\n\t\tif resetLocked {\n\t\t\tm.resetAccess.RUnlock()\n\t\t}\n\t}()\n\t// the state of now: a hot reload meanwhile gave every outbound a new one (buildRegistry), and\n\t// what is written to the old one is lost\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil || !canURLTest(state.outbound) {\n\t\treturn false // removed or replaced meanwhile: the answer is about the old one\'s exit\n\t}\n\tstate.mu.Lock()\n\t// Sleep cancels this context before wake can start a newer lookup.\n\tif ctx.Err() != nil || state.resetSeq != seq {\n\t\tstate.mu.Unlock()\n\t\treturn false\n\t}\n' \
                      --replace-fail \
                      $'\tgroupTags := state.groupTags\n\thistory := state.history\n\tstate.mu.Unlock()\n\tm.cacheDirty.Store(true)\n' \
                      $'\tgroupTags := state.groupTags\n\thistory := state.history\n\tstate.mu.Unlock()\n\tresetLocked = false\n\tm.resetAccess.RUnlock()\n\tm.cacheDirty.Store(true)\n' \
                      --replace-fail \
                      $'\tm.keepTopPlaceLearned(tag, out.outbound, history)\n}\n' \
                      $'\tm.keepTopPlaceLearned(tag, out.outbound, history)\n\treturn true\n}\n'
                  else
                    substituteInPlace common/monitoring/h_exit_ipinfo.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) learnIpInfo(tag string, out *outboundState, due bool, hold func()) {\n\tif !due {\n\t\tm.learnServerIpInfo(tag, out, nil) // holds it on its own, before the test lets it go\n\t\thold()\n\t\treturn\n\t}\n\tif _, running := m.ipLookingUp.LoadOrStore(out.outbound, struct{}{}); running {\n\t\thold()\n\t\treturn // its end learns the server too\n\t}\n\tgo func() {\n\t\tdefer hold()\n\t\tinfo := m.lookUpExit(tag, out)\n\t\tm.ipLookingUp.Delete(out.outbound)\n\t\tif info != nil {\n\t\t\tm.recordExitIpInfo(tag, out, info)\n\t\t\tm.saveLateIpInfo()\n\t\t}\n\t\tif m.ctx.Err() != nil {\n\t\t\treturn\n\t\t}\n\t\t// a hot reload meanwhile replaced it: the server to learn is the new one\'s\n\t\tif state, registered := m.reg().outbounds[tag]; !registered || state.outbound != out.outbound {\n\t\t\treturn\n\t\t}\n\t\tm.learnServerIpInfo(tag, out, info) // the exit tells whether the server is it; held still\n\t}()\n}' \
                      $'func (m *OutboundMonitoring) learnIpInfo(tag string, out *outboundState, due bool, hold func()) {\n\tout.mu.Lock()\n\tseq := out.resetSeq\n\tout.mu.Unlock()\n\tm.learnIpInfoAt(tag, out, seq, due, hold)\n}\n\nfunc (m *OutboundMonitoring) learnIpInfoAt(tag string, out *outboundState, seq uint64, due bool, hold func()) {\n\tif !due {\n\t\tm.learnServerIpInfoAt(tag, out, seq, nil) // holds it on its own, before the test lets it go\n\t\thold()\n\t\treturn\n\t}\n\tfor {\n\t\tprev, running := m.ipLookingUp.LoadOrStore(out.outbound, seq)\n\t\tif !running {\n\t\t\tbreak\n\t\t}\n\t\tif prevSeq, ok := prev.(uint64); ok && prevSeq >= seq {\n\t\t\thold()\n\t\t\treturn // its end learns the server too\n\t\t}\n\t\tif m.ipLookingUp.CompareAndSwap(out.outbound, prev, seq) {\n\t\t\tbreak\n\t\t}\n\t}\n\tgo func() {\n\t\tdefer hold()\n\t\tinfo := m.lookUpExitAt(tag, out, seq)\n\t\tm.ipLookingUp.CompareAndDelete(out.outbound, seq)\n\t\trecorded := false\n\t\tif info != nil {\n\t\t\trecorded = m.recordExitIpInfoAt(tag, out, seq, info)\n\t\t\tif recorded {\n\t\t\t\tm.saveLateIpInfo()\n\t\t\t}\n\t\t} else if state, registered := m.reg().outbounds[tag]; registered && state.outbound == out.outbound && canURLTest(state.outbound) {\n\t\t\tstate.mu.Lock()\n\t\t\trecorded = state.resetSeq == seq\n\t\t\tstate.mu.Unlock()\n\t\t}\n\t\tif m.ctx.Err() != nil || !recorded {\n\t\t\treturn\n\t\t}\n\t\tm.learnServerIpInfoAt(tag, out, seq, info) // the exit tells whether the server is it; held still\n\t}()\n}' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) lookUpExit(tag string, out *outboundState) *ipinfo.IpInfo {\n\tselect {\n\tcase m.ipLookups <- struct{}{}:\n\t\tdefer func() { <-m.ipLookups }()\n\tcase <-m.ctx.Done():\n\t\treturn nil\n\t}\n' \
                      $'func (m *OutboundMonitoring) lookUpExit(tag string, out *outboundState) *ipinfo.IpInfo {\n\tout.mu.Lock()\n\tseq := out.resetSeq\n\tout.mu.Unlock()\n\treturn m.lookUpExitAt(tag, out, seq)\n}\n\nfunc (m *OutboundMonitoring) lookUpExitAt(tag string, out *outboundState, seq uint64) *ipinfo.IpInfo {\n\tisCurrent := func() bool {\n\t\tstate, registered := m.reg().outbounds[tag]\n\t\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil || !canURLTest(state.outbound) {\n\t\t\treturn false\n\t\t}\n\t\tstate.mu.Lock()\n\t\tsame := state.resetSeq == seq\n\t\tstate.mu.Unlock()\n\t\treturn same\n\t}\n\tif !isCurrent() {\n\t\treturn nil\n\t}\n\tselect {\n\tcase m.ipLookups <- struct{}{}:\n\t\tdefer func() { <-m.ipLookups }()\n\tcase <-m.ctx.Done():\n\t\treturn nil\n\t}\n\tif !isCurrent() {\n\t\treturn nil\n\t}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) recordExitIpInfo(tag string, out *outboundState, info *ipinfo.IpInfo) {\n\t// the state of now: a hot reload meanwhile gave every outbound a new one (buildRegistry), and\n\t// what is written to the old one is lost\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil {\n\t\treturn // removed or replaced meanwhile: the answer is about the old one\'s exit\n\t}\n\tstate.mu.Lock()\n' \
                      $'func (m *OutboundMonitoring) recordExitIpInfo(tag string, out *outboundState, info *ipinfo.IpInfo) {\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tseq := state.resetSeq\n\tstate.mu.Unlock()\n\tm.recordExitIpInfoAt(tag, out, seq, info)\n}\n\nfunc (m *OutboundMonitoring) recordExitIpInfoAt(tag string, out *outboundState, seq uint64, info *ipinfo.IpInfo) bool {\n\tm.resetAccess.RLock()\n\tresetLocked := true\n\tdefer func() {\n\t\tif resetLocked {\n\t\t\tm.resetAccess.RUnlock()\n\t\t}\n\t}()\n\t// the state of now: a hot reload meanwhile gave every outbound a new one (buildRegistry), and\n\t// what is written to the old one is lost\n\tstate, registered := m.reg().outbounds[tag]\n\tif !registered || state.outbound != out.outbound || m.ctx.Err() != nil || !canURLTest(state.outbound) {\n\t\treturn false // removed or replaced meanwhile: the answer is about the old one\'s exit\n\t}\n\tstate.mu.Lock()\n\tif state.resetSeq != seq {\n\t\tstate.mu.Unlock()\n\t\treturn false\n\t}\n' \
                      --replace-fail \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tm.cacheDirty.Store(true)\n' \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tresetLocked = false\n\tm.resetAccess.RUnlock()\n\tm.cacheDirty.Store(true)\n' \
                      --replace-fail \
                      $'\tm.keepTopCountryLearned(tag, out.outbound, country)\n}\n' \
                      $'\tm.keepTopCountryLearned(tag, out.outbound, country)\n\treturn true\n}\n'
                  fi
                  if grep -qF 'if m.cacheDirty.Swap(false) {' common/monitoring/h_exit_ipinfo.go; then
                    substituteInPlace common/monitoring/h_exit_ipinfo.go \
                      --replace-fail \
                      $'\tif m.cacheDirty.Swap(false) {\n\t\tm.saveHistory()\n\t}\n' \
                      $'\tif m.cacheDirty.Load() {\n\t\tm.saveHistory()\n\t}\n'
                  fi
                fi
                if [[ -f common/monitoring/h_keep_top.go ]] && grep -qF 'm.cacheDirty.Store(false)' common/monitoring/h_keep_top.go; then
                  substituteInPlace common/monitoring/h_keep_top.go \
                    --replace-fail \
                    $'\t\t\tm.cacheDirty.Store(false)\n\t\t\tk.saved = now\n\t\t\t_ = m.saveHistory()\n' \
                    $'\t\t\tk.saved = now\n\t\t\t_ = m.saveHistory()\n'
                fi
                if [[ -f common/monitoring/h_failure_check.go ]] && ! grep -qF 'm.resetAccess.RLock()' common/monitoring/h_failure_check.go; then
                  if grep -qF 'm.wayAnswered(state)' common/monitoring/h_failure_check.go; then
                    substituteInPlace common/monitoring/h_failure_check.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) ObserveDial(outboundTag string, destination string, err error) {\n\tif err == nil {\n\t\tif state := m.getState(outboundTag); state != nil {\n\t\t\tif !state.answeredConn.Load() {\n\t\t\t\tstate.answeredConn.Store(true) // see asksAgain\n\t\t\t}\n\t\t\tm.wayAnswered(state)\n\t\t}\n\t\tm.outageAnswered(outboundTag)\n\t}\n\tm.siteFailures.observe(outboundTag, destination, err, time.Now())\n\tif err == nil && !m.answersOnlyPing(destination) {\n\t\tif state := m.getState(outboundTag); state != nil {\n\t\t\tstate.dropWaiting() // it works: no test for the failures before\n\t\t}\n\t}\n\tcheck := m.failureCheck.Load()\n\tif check == nil || outboundTag == "" {\n\t\treturn\n\t}\n\tif err == nil {\n\t\tm.answered.add(destination)\n\t\tif m.answersOnlyPing(destination) {\n\t\t\treturn // no more than its URL test says\n\t\t}\n\t\tif state := m.getState(outboundTag); state != nil && state.failedSites.Load() != nil {\n\t\t\tstate.failedSites.Store(nil)\n\t\t}\n\t\tif _, counted := m.dialFailures.Load(outboundTag); counted {\n\t\t\tm.dialFailures.Delete(outboundTag)\n\t\t}\n\t\treturn\n\t}\n' \
                      $'func (m *OutboundMonitoring) ObserveDial(outboundTag string, destination string, err error) {\n\tif outboundTag == "" {\n\t\treturn\n\t}\n\tcheck := m.failureCheck.Load()\n\tonlyPing := err == nil && m.answersOnlyPing(destination)\n\tm.resetAccess.RLock()\n\tstate := m.getState(outboundTag)\n\tif state != nil && !canURLTest(state.outbound) {\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\t}\n\tif err == nil {\n\t\tif state != nil && !state.answeredConn.Load() {\n\t\t\tstate.answeredConn.Store(true) // see asksAgain\n\t\t}\n\t\tif check != nil && !onlyPing {\n\t\t\tif state != nil && state.failedSites.Load() != nil {\n\t\t\t\tstate.failedSites.Store(nil)\n\t\t\t}\n\t\t\tif _, counted := m.dialFailures.Load(outboundTag); counted {\n\t\t\t\tm.dialFailures.Delete(outboundTag)\n\t\t\t}\n\t\t}\n\t}\n\tm.resetAccess.RUnlock()\n\tif err == nil {\n\t\tif state != nil {\n\t\t\tm.wayAnswered(state)\n\t\t}\n\t\tm.outageAnswered(outboundTag)\n\t}\n\tm.siteFailures.observe(outboundTag, destination, err, time.Now())\n\tif err == nil && !onlyPing && state != nil {\n\t\tstate.dropWaiting() // it works: no test for the failures before\n\t}\n\tif check == nil {\n\t\treturn\n\t}\n\tif err == nil {\n\t\tm.answered.add(destination)\n\t\treturn\n\t}\n' \
                      --replace-fail \
                      $'if state := m.getState(outboundTag); state != nil && state.outbound.Type() == C.TypeDirect {' \
                      $'if state := m.getState(outboundTag); state != nil && (state.outbound.Type() == C.TypeDirect || !canURLTest(state.outbound)) {' \
                      --replace-fail \
                      $'\tif m.Parked(outboundTag) || needProof && !comparable {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tlast, fromCache := state.history, state.from_cache\n\tif state.tentative { // a staged test\'s early miss: the last result is the confirmed one\n\t\tlast, fromCache = state.confirmed, state.confirmed.IsFromCache\n\t}\n\tsince := time.Since(last.Time)\n\tswitch {\n\tcase !Worked(last.Delay, fromCache):\n\t\tstate.mu.Unlock()\n\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): its last result did not answer")\n\t\treturn\n\tcase state.testing:\n\t\tstate.mu.Unlock()\n\t\treturn // the running test tells\n\tcase time.Since(state.failureChecked) < check.minInterval:\n\t\tstate.mu.Unlock()\n\t\treturn\n\tcase since < check.minInterval && !needProof:\n\t\tif !comparable {\n\t\t\tstate.mu.Unlock()\n\t\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): tested ", since.Round(time.Second), " ago")\n\t\t\treturn\n\t\t}\n\t\tneedProof = true\n\t}\n\tstate.failureChecked = time.Now()\n\tstate.mu.Unlock()\n' \
                      $'\tif !canURLTest(state.outbound) || m.Parked(outboundTag) || needProof && !comparable {\n\t\treturn\n\t}\n\tm.resetAccess.RLock()\n\tif current := m.getState(outboundTag); current != state || !canURLTest(state.outbound) {\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tlast, fromCache := state.history, state.from_cache\n\tif state.tentative { // a staged test\'s early miss: the last result is the confirmed one\n\t\tlast, fromCache = state.confirmed, state.confirmed.IsFromCache\n\t}\n\tsince := time.Since(last.Time)\n\tswitch {\n\tcase !Worked(last.Delay, fromCache):\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): its last result did not answer")\n\t\treturn\n\tcase state.testing:\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\treturn // the running test tells\n\tcase time.Since(state.failureChecked) < check.minInterval:\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\tcase since < check.minInterval && !needProof:\n\t\tif !comparable {\n\t\t\tstate.mu.Unlock()\n\t\t\tm.resetAccess.RUnlock()\n\t\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): tested ", since.Round(time.Second), " ago")\n\t\t\treturn\n\t\t}\n\t\tneedProof = true\n\t}\n\tresetSeq := state.resetSeq\n\texpected := state.outbound\n\tstate.failureChecked = time.Now()\n\tstate.mu.Unlock()\n\tm.resetAccess.RUnlock()\n' \
                      --replace-fail \
                      $'\ttask := &testTask{\n\t\toutboundTag: outboundTag,\n\t\tcycleID:     m.cycleSeq.Load(),\n\t\tpriority:    true,\n\t\treason:      "failure check: " + reason,\n\t\tsites:       sites,\n\t\tneedProof:   needProof,\n\t}\n' \
                      $'\ttask := &testTask{\n\t\tresetSeq:    resetSeq,\n\t\thasResetSeq: true,\n\t\texpected:    expected,\n\t\toutboundTag: outboundTag,\n\t\tcycleID:     m.cycleSeq.Load(),\n\t\tpriority:    true,\n\t\treason:      "failure check: " + reason,\n\t\tsites:       sites,\n\t\tneedProof:   needProof,\n\t}\n'
                  elif grep -qF 'state.answeredConn.Store(true)' common/monitoring/h_failure_check.go; then
                    substituteInPlace common/monitoring/h_failure_check.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) ObserveDial(outboundTag string, destination string, err error) {\n\tif err == nil {\n\t\tif state := m.getState(outboundTag); state != nil && !state.answeredConn.Load() {\n\t\t\tstate.answeredConn.Store(true) // see asksAgain\n\t\t}\n\t}\n\tcheck := m.failureCheck.Load()\n\tif check == nil || outboundTag == "" {\n\t\treturn\n\t}\n\tif err == nil {\n\t\tm.answered.add(destination)\n\t\tif m.answersOnlyPing(destination) {\n\t\t\treturn // no more than its URL test says\n\t\t}\n\t\tif state := m.getState(outboundTag); state != nil && state.failedSites.Load() != nil {\n\t\t\tstate.failedSites.Store(nil)\n\t\t}\n\t\tif _, counted := m.dialFailures.Load(outboundTag); counted {\n\t\t\tm.dialFailures.Delete(outboundTag)\n\t\t}\n\t\treturn\n\t}\n' \
                      $'func (m *OutboundMonitoring) ObserveDial(outboundTag string, destination string, err error) {\n\tif outboundTag == "" {\n\t\treturn\n\t}\n\tif err == nil {\n\t\tm.resetAccess.RLock()\n\t\tif state := m.getState(outboundTag); state != nil && canURLTest(state.outbound) && !state.answeredConn.Load() {\n\t\t\tstate.answeredConn.Store(true) // see asksAgain\n\t\t}\n\t\tm.resetAccess.RUnlock()\n\t}\n\tcheck := m.failureCheck.Load()\n\tif check == nil {\n\t\treturn\n\t}\n\tif err == nil {\n\t\tm.answered.add(destination)\n\t\tif m.answersOnlyPing(destination) {\n\t\t\treturn // no more than its URL test says\n\t\t}\n\t\tm.resetAccess.RLock()\n\t\tif state := m.getState(outboundTag); state != nil && canURLTest(state.outbound) {\n\t\t\tif state.failedSites.Load() != nil {\n\t\t\t\tstate.failedSites.Store(nil)\n\t\t\t}\n\t\t\tif _, counted := m.dialFailures.Load(outboundTag); counted {\n\t\t\t\tm.dialFailures.Delete(outboundTag)\n\t\t\t}\n\t\t}\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\t}\n' \
                      --replace-fail \
                      $'if state := m.getState(outboundTag); state != nil && state.outbound.Type() == C.TypeDirect {' \
                      $'if state := m.getState(outboundTag); state != nil && (state.outbound.Type() == C.TypeDirect || !canURLTest(state.outbound)) {' \
                      --replace-fail \
                      $'\tif m.Parked(outboundTag) || needProof && !comparable {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tlast, fromCache := state.history, state.from_cache\n\tif state.tentative { // a staged test\'s early miss: the last result is the confirmed one\n\t\tlast, fromCache = state.confirmed, state.confirmed.IsFromCache\n\t}\n\tsince := time.Since(last.Time)\n\tswitch {\n\tcase !Worked(last.Delay, fromCache):\n\t\tstate.mu.Unlock()\n\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): its last result did not answer")\n\t\treturn\n\tcase state.testing:\n\t\tstate.mu.Unlock()\n\t\treturn // the running test tells\n\tcase time.Since(state.failureChecked) < check.minInterval:\n\t\tstate.mu.Unlock()\n\t\treturn\n\tcase since < check.minInterval && !needProof:\n\t\tif !comparable {\n\t\t\tstate.mu.Unlock()\n\t\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): tested ", since.Round(time.Second), " ago")\n\t\t\treturn\n\t\t}\n\t\tneedProof = true\n\t}\n\tstate.failureChecked = time.Now()\n\tif needProof {\n\t\tstate.mu.Unlock()\n' \
                      $'\tif !canURLTest(state.outbound) || m.Parked(outboundTag) || needProof && !comparable {\n\t\treturn\n\t}\n\tm.resetAccess.RLock()\n\tif current := m.getState(outboundTag); current != state || !canURLTest(state.outbound) {\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tlast, fromCache := state.history, state.from_cache\n\tif state.tentative { // a staged test\'s early miss: the last result is the confirmed one\n\t\tlast, fromCache = state.confirmed, state.confirmed.IsFromCache\n\t}\n\tsince := time.Since(last.Time)\n\tswitch {\n\tcase !Worked(last.Delay, fromCache):\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): its last result did not answer")\n\t\treturn\n\tcase state.testing:\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\treturn // the running test tells\n\tcase time.Since(state.failureChecked) < check.minInterval:\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\tcase since < check.minInterval && !needProof:\n\t\tif !comparable {\n\t\t\tstate.mu.Unlock()\n\t\t\tm.resetAccess.RUnlock()\n\t\t\tm.logger.Debug("MONITORING ", outboundTag, ": not tested for its failures (", reason, "): tested ", since.Round(time.Second), " ago")\n\t\t\treturn\n\t\t}\n\t\tneedProof = true\n\t}\n\tstate.failureChecked = time.Now()\n\tif needProof {\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n' \
                      --replace-fail \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tm.logger.Warn("MONITORING ", outboundTag, ": ", reason, ": unavailable for now, testing it")\n' \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tm.resetAccess.RUnlock()\n\tm.logger.Warn("MONITORING ", outboundTag, ": ", reason, ": unavailable for now, testing it")\n'
                  else
                    substituteInPlace common/monitoring/h_failure_check.go \
                      --replace-fail \
                      $'\tif err == nil {\n\t\tif _, counted := m.dialFailures.Load(outboundTag); counted {\n\t\t\tm.dialFailures.Delete(outboundTag)\n\t\t}\n\t\treturn\n\t}\n' \
                      $'\tif err == nil {\n\t\tm.resetAccess.RLock()\n\t\tif state := m.getState(outboundTag); state != nil && canURLTest(state.outbound) {\n\t\t\tif _, counted := m.dialFailures.Load(outboundTag); counted {\n\t\t\t\tm.dialFailures.Delete(outboundTag)\n\t\t\t}\n\t\t}\n\t\tm.resetAccess.RUnlock()\n\t\treturn\n\t}\n\tif state := m.getState(outboundTag); state != nil && !canURLTest(state.outbound) {\n\t\treturn\n\t}\n' \
                      --replace-fail \
                      $'\tif m.Parked(outboundTag) {\n\t\treturn\n\t}\n' \
                      $'\tif !canURLTest(state.outbound) || m.Parked(outboundTag) {\n\t\treturn\n\t}\n'
                  fi
                fi
                if [[ -f common/monitoring/h_server_ipinfo.go ]] && ! grep -qF 'func (m *OutboundMonitoring) learnServerIpInfoAt(' common/monitoring/h_server_ipinfo.go; then
                  if grep -qF 'learnServerIpInfo(parent context.Context,' common/monitoring/h_server_ipinfo.go; then
                    substituteInPlace common/monitoring/h_server_ipinfo.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) learnServerIpInfo(parent context.Context, tag string, out *outboundState, exit *ipinfo.IpInfo) {\n\tif parent.Err() != nil || adapter.ServerAddress(m.outboundManager, tag) == "" {\n' \
                      $'func (m *OutboundMonitoring) learnServerIpInfo(parent context.Context, tag string, out *outboundState, exit *ipinfo.IpInfo) {\n\tout.mu.Lock()\n\tseq := out.resetSeq\n\tout.mu.Unlock()\n\tm.learnServerIpInfoAt(parent, tag, out, seq, exit)\n}\n\nfunc (m *OutboundMonitoring) learnServerIpInfoAt(parent context.Context, tag string, out *outboundState, seq uint64, exit *ipinfo.IpInfo) {\n\tif parent.Err() != nil || !canURLTest(out.outbound) || adapter.ServerAddress(m.outboundManager, tag) == "" {\n' \
                      --replace-fail \
                      $'\t\tstate, registered := m.reg().outbounds[tag]\n\t\tif !registered || state.outbound != out.outbound {\n\t\t\treturn // removed or replaced meanwhile: the answer is about the old one\'s server\n\t\t}\n\t\tstate.mu.Lock()\n\t\tif parent.Err() != nil {\n\t\t\tstate.mu.Unlock()\n\t\t\treturn\n\t\t}\n' \
                      $'\t\tm.resetAccess.RLock()\n\t\tresetLocked := true\n\t\tdefer func() {\n\t\t\tif resetLocked {\n\t\t\t\tm.resetAccess.RUnlock()\n\t\t\t}\n\t\t}()\n\t\tstate, registered := m.reg().outbounds[tag]\n\t\tif !registered || state.outbound != out.outbound || !canURLTest(state.outbound) {\n\t\t\treturn // removed or replaced meanwhile: the answer is about the old one\'s server\n\t\t}\n\t\tstate.mu.Lock()\n\t\tif parent.Err() != nil || state.resetSeq != seq {\n\t\t\tstate.mu.Unlock()\n\t\t\treturn\n\t\t}\n' \
                      --replace-fail \
                      $'\t\tgroupTags := state.groupTags\n\t\thistory := state.history\n\t\tstate.mu.Unlock()\n\t\tm.cacheDirty.Store(true)\n' \
                      $'\t\tgroupTags := state.groupTags\n\t\thistory := state.history\n\t\tstate.mu.Unlock()\n\t\tresetLocked = false\n\t\tm.resetAccess.RUnlock()\n\t\tm.cacheDirty.Store(true)\n'
                  else
                    substituteInPlace common/monitoring/h_server_ipinfo.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) learnServerIpInfo(tag string, out *outboundState, exit *ipinfo.IpInfo) {\n\tif adapter.ServerAddress(m.outboundManager, tag) == "" {\n' \
                      $'func (m *OutboundMonitoring) learnServerIpInfo(tag string, out *outboundState, exit *ipinfo.IpInfo) {\n\tout.mu.Lock()\n\tseq := out.resetSeq\n\tout.mu.Unlock()\n\tm.learnServerIpInfoAt(tag, out, seq, exit)\n}\n\nfunc (m *OutboundMonitoring) learnServerIpInfoAt(tag string, out *outboundState, seq uint64, exit *ipinfo.IpInfo) {\n\tif !canURLTest(out.outbound) || adapter.ServerAddress(m.outboundManager, tag) == "" {\n' \
                      --replace-fail \
                      $'\t\tstate, registered := m.reg().outbounds[tag]\n\t\tif !registered || state.outbound != out.outbound {\n\t\t\treturn // removed or replaced meanwhile: the answer is about the old one\'s server\n\t\t}\n\t\tstate.mu.Lock()\n' \
                      $'\t\tm.resetAccess.RLock()\n\t\tresetLocked := true\n\t\tdefer func() {\n\t\t\tif resetLocked {\n\t\t\t\tm.resetAccess.RUnlock()\n\t\t\t}\n\t\t}()\n\t\tstate, registered := m.reg().outbounds[tag]\n\t\tif !registered || state.outbound != out.outbound || !canURLTest(state.outbound) {\n\t\t\treturn // removed or replaced meanwhile: the answer is about the old one\'s server\n\t\t}\n\t\tstate.mu.Lock()\n\t\tif state.resetSeq != seq {\n\t\t\tstate.mu.Unlock()\n\t\t\treturn\n\t\t}\n' \
                      --replace-fail \
                      $'\t\tgroupTags := state.groupTags\n\t\tstate.mu.Unlock()\n\t\tm.cacheDirty.Store(true)\n' \
                      $'\t\tgroupTags := state.groupTags\n\t\tstate.mu.Unlock()\n\t\tresetLocked = false\n\t\tm.resetAccess.RUnlock()\n\t\tm.cacheDirty.Store(true)\n'
                  fi
                fi
                if [[ -f common/monitoring/h_transfer.go ]] && ! grep -qF 'func (m *OutboundMonitoring) transferOfAt(' common/monitoring/h_transfer.go; then
                  if grep -qF 'transferOf(parent context.Context,' common/monitoring/h_transfer.go; then
                    substituteInPlace common/monitoring/h_transfer.go \
                      --replace-fail \
                      $'\tresults := make([]transferResult, len(tags))\n\ttook := make([]time.Duration, len(tags))       // how long the transfers of a candidate that passed took\n\tthrough := make([]adapter.Outbound, len(tags)) // the instances checked: a reload may replace one meanwhile\n' \
                      $'\tresults := make([]transferResult, len(tags))\n\ttook := make([]time.Duration, len(tags))       // how long the transfers of a candidate that passed took\n\tthrough := make([]adapter.Outbound, len(tags)) // the instances checked: a reload may replace one meanwhile\n\tseqs := make([]uint64, len(tags))\n' \
                      --replace-fail \
                      $'\t\t\tresults[i], took[i], busy, through[i] = m.transferOf(ctx, tag, plan)\n' \
                      $'\t\t\tresults[i], took[i], busy, through[i], seqs[i] = m.transferOfAt(ctx, tag, plan)\n' \
                      --replace-fail \
                      $'\t\tm.setTransfer(tag, transfer, transferTime, through[i])\n' \
                      $'\t\tm.setTransferAt(tag, transfer, transferTime, through[i], seqs[i], true)\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) transferCandidate(reg *monitoringRegistry, tag string) (uint16, bool) {\n\tstate, ok := reg.outbounds[tag]\n\tif !ok {\n\t\treturn 0, false\n\t}\n' \
                      $'func (m *OutboundMonitoring) transferCandidate(reg *monitoringRegistry, tag string) (uint16, bool) {\n\tstate, ok := reg.outbounds[tag]\n\tif !ok || !canURLTest(state.outbound) {\n\t\treturn 0, false\n\t}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) transferOf(parent context.Context, tag string, plan *transferPlan) (result transferResult, took time.Duration, busy time.Duration, through adapter.Outbound) {\n\tstate := m.getState(tag)\n\tif state == nil {\n\t\treturn transferUnknown, 0, 0, nil\n\t}\n' \
                      $'func (m *OutboundMonitoring) transferOf(parent context.Context, tag string, plan *transferPlan) (result transferResult, took time.Duration, busy time.Duration, through adapter.Outbound) {\n\tresult, took, busy, through, _ = m.transferOfAt(parent, tag, plan)\n\treturn result, took, busy, through\n}\n\nfunc (m *OutboundMonitoring) transferOfAt(parent context.Context, tag string, plan *transferPlan) (result transferResult, took time.Duration, busy time.Duration, through adapter.Outbound, seq uint64) {\n\tstate := m.getState(tag)\n\tif state == nil || !canURLTest(state.outbound) {\n\t\treturn transferUnknown, 0, 0, nil, 0\n\t}\n\tstate.mu.Lock()\n\tseq = state.resetSeq\n\tstate.mu.Unlock()\n\tisCurrent := func() bool {\n\t\tcurrent := m.getState(tag)\n\t\tif current == nil || current.outbound != state.outbound || m.ctx.Err() != nil || !canURLTest(current.outbound) {\n\t\t\treturn false\n\t\t}\n\t\tcurrent.mu.Lock()\n\t\tsame := current.resetSeq == seq\n\t\tcurrent.mu.Unlock()\n\t\treturn same\n\t}\n\tif !isCurrent() {\n\t\treturn transferUnknown, 0, 0, nil, 0\n\t}\n' \
                      --replace-fail \
                      $'\tfor _, endpoint := range plan.endpoints {\n\t\tctx, cancel := context.WithTimeout(parent, timeout)\n' \
                      $'\tfor _, endpoint := range plan.endpoints {\n\t\tif !isCurrent() {\n\t\t\treturn transferUnknown, 0, busy, nil, 0\n\t\t}\n\t\tctx, cancel := context.WithTimeout(parent, timeout)\n' \
                      --replace-fail \
                      $'\t\tif err == nil {\n\t\t\tm.logger.Debug("outbound ", tag, ": transfer check at ", endpoint, " passed in ", took)\n\t\t\treturn transferPassed, took, busy, state.outbound\n\t\t}\n' \
                      $'\t\tif err == nil {\n\t\t\tm.logger.Debug("outbound ", tag, ": transfer check at ", endpoint, " passed in ", took)\n\t\t\treturn transferPassed, took, busy, state.outbound, seq\n\t\t}\n' \
                      --replace-fail \
                      $'\treturn result, 0, busy, state.outbound\n}\n' \
                      $'\treturn result, 0, busy, state.outbound, seq\n}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) setTransfer(tag string, transfer *bool, transferTime uint32, through adapter.Outbound) {\n\tstate := m.getState(tag)\n\tif state == nil || (through != nil && state.outbound != through) {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n' \
                      $'func (m *OutboundMonitoring) setTransfer(tag string, transfer *bool, transferTime uint32, through adapter.Outbound) {\n\tm.setTransferAt(tag, transfer, transferTime, through, 0, false)\n}\n\nfunc (m *OutboundMonitoring) setTransferAt(tag string, transfer *bool, transferTime uint32, through adapter.Outbound, seq uint64, checkSeq bool) {\n\tm.resetAccess.RLock()\n\tresetLocked := true\n\tdefer func() {\n\t\tif resetLocked {\n\t\t\tm.resetAccess.RUnlock()\n\t\t}\n\t}()\n\tstate := m.getState(tag)\n\tif state == nil || (through != nil && (state.outbound != through || !canURLTest(state.outbound))) {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tif checkSeq && state.resetSeq != seq {\n\t\tstate.mu.Unlock()\n\t\treturn\n\t}\n' \
                      --replace-fail \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tif transfer != nil && !*transfer && (known == nil || *known) {\n' \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tresetLocked = false\n\tm.resetAccess.RUnlock()\n\tif transfer != nil && !*transfer && (known == nil || *known) {\n'
                  else
                    substituteInPlace common/monitoring/h_transfer.go \
                      --replace-fail \
                      $'\tresults := make([]transferResult, len(tags))\n\ttook := make([]time.Duration, len(tags))       // how long the transfers of a candidate that passed took\n\tthrough := make([]adapter.Outbound, len(tags)) // the instances checked: a reload may replace one meanwhile\n' \
                      $'\tresults := make([]transferResult, len(tags))\n\ttook := make([]time.Duration, len(tags))       // how long the transfers of a candidate that passed took\n\tthrough := make([]adapter.Outbound, len(tags)) // the instances checked: a reload may replace one meanwhile\n\tseqs := make([]uint64, len(tags))\n' \
                      --replace-fail \
                      $'\t\t\tresults[i], took[i], through[i] = m.transferOf(tag, plan)\n' \
                      $'\t\t\tresults[i], took[i], through[i], seqs[i] = m.transferOfAt(tag, plan)\n' \
                      --replace-fail \
                      $'\t\tm.setTransfer(tag, transfer, transferTime, through[i])\n' \
                      $'\t\tm.setTransferAt(tag, transfer, transferTime, through[i], seqs[i], true)\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) transferCandidate(reg *monitoringRegistry, tag string) (uint16, bool) {\n\tstate, ok := reg.outbounds[tag]\n\tif !ok {\n\t\treturn 0, false\n\t}\n' \
                      $'func (m *OutboundMonitoring) transferCandidate(reg *monitoringRegistry, tag string) (uint16, bool) {\n\tstate, ok := reg.outbounds[tag]\n\tif !ok || !canURLTest(state.outbound) {\n\t\treturn 0, false\n\t}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) transferOf(tag string, plan *transferPlan) (transferResult, time.Duration, adapter.Outbound) {\n\tstate := m.getState(tag)\n\tif state == nil {\n\t\treturn transferUnknown, 0, nil\n\t}\n' \
                      $'func (m *OutboundMonitoring) transferOf(tag string, plan *transferPlan) (transferResult, time.Duration, adapter.Outbound) {\n\tresult, took, through, _ := m.transferOfAt(tag, plan)\n\treturn result, took, through\n}\n\nfunc (m *OutboundMonitoring) transferOfAt(tag string, plan *transferPlan) (transferResult, time.Duration, adapter.Outbound, uint64) {\n\tstate := m.getState(tag)\n\tif state == nil || !canURLTest(state.outbound) {\n\t\treturn transferUnknown, 0, nil, 0\n\t}\n\tstate.mu.Lock()\n\tseq := state.resetSeq\n\tstate.mu.Unlock()\n\tisCurrent := func() bool {\n\t\tcurrent := m.getState(tag)\n\t\tif current == nil || current.outbound != state.outbound || m.ctx.Err() != nil || !canURLTest(current.outbound) {\n\t\t\treturn false\n\t\t}\n\t\tcurrent.mu.Lock()\n\t\tsame := current.resetSeq == seq\n\t\tcurrent.mu.Unlock()\n\t\treturn same\n\t}\n\tif !isCurrent() {\n\t\treturn transferUnknown, 0, nil, 0\n\t}\n' \
                      --replace-fail \
                      $'\tfor _, endpoint := range plan.endpoints {\n\t\tctx, cancel := context.WithTimeout(m.ctx, timeout)\n' \
                      $'\tfor _, endpoint := range plan.endpoints {\n\t\tif !isCurrent() {\n\t\t\treturn transferUnknown, 0, nil, 0\n\t\t}\n\t\tctx, cancel := context.WithTimeout(m.ctx, timeout)\n' \
                      --replace-fail \
                      $'\t\tif err == nil {\n\t\t\tm.logger.Debug("outbound ", tag, ": transfer check at ", endpoint, " passed in ", took)\n\t\t\treturn transferPassed, took, state.outbound\n\t\t}\n' \
                      $'\t\tif err == nil {\n\t\t\tm.logger.Debug("outbound ", tag, ": transfer check at ", endpoint, " passed in ", took)\n\t\t\treturn transferPassed, took, state.outbound, seq\n\t\t}\n' \
                      --replace-fail \
                      $'\treturn result, 0, state.outbound\n}\n' \
                      $'\treturn result, 0, state.outbound, seq\n}\n' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) setTransfer(tag string, transfer *bool, transferTime uint32, through adapter.Outbound) {\n\tstate := m.getState(tag)\n\tif state == nil || (through != nil && state.outbound != through) {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n' \
                      $'func (m *OutboundMonitoring) setTransfer(tag string, transfer *bool, transferTime uint32, through adapter.Outbound) {\n\tm.setTransferAt(tag, transfer, transferTime, through, 0, false)\n}\n\nfunc (m *OutboundMonitoring) setTransferAt(tag string, transfer *bool, transferTime uint32, through adapter.Outbound, seq uint64, checkSeq bool) {\n\tm.resetAccess.RLock()\n\tresetLocked := true\n\tdefer func() {\n\t\tif resetLocked {\n\t\t\tm.resetAccess.RUnlock()\n\t\t}\n\t}()\n\tstate := m.getState(tag)\n\tif state == nil || (through != nil && (state.outbound != through || !canURLTest(state.outbound))) {\n\t\treturn\n\t}\n\tstate.mu.Lock()\n\tif checkSeq && state.resetSeq != seq {\n\t\tstate.mu.Unlock()\n\t\treturn\n\t}\n' \
                      --replace-fail \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tif transfer != nil && !*transfer {\n' \
                      $'\tgroupTags := state.groupTags\n\tstate.mu.Unlock()\n\tresetLocked = false\n\tm.resetAccess.RUnlock()\n\tif transfer != nil && !*transfer {\n'
                  fi
                fi
                if [[ -f common/monitoring/h_failure_proof.go ]] && ! grep -qF 'storeFailedSites := func(' common/monitoring/h_failure_proof.go; then
                  substituteInPlace common/monitoring/h_failure_proof.go \
                    --replace-fail \
                    $'func (m *OutboundMonitoring) carriesSites(state *outboundState, history adapter.URLTestHistory, sites []string, needProof bool) (adapter.URLTestHistory, error) {\n' \
                    $'func (m *OutboundMonitoring) carriesSites(state *outboundState, history adapter.URLTestHistory, sites []string, needProof bool) (adapter.URLTestHistory, error) {\n\tstate.mu.Lock()\n\tseq := state.resetSeq\n\tif state.testing {\n\t\tseq = state.testResetSeq\n\t}\n\tstate.mu.Unlock()\n\treturn m.carriesSitesAt(nil, state, seq, history, sites, needProof)\n}\n\nfunc (m *OutboundMonitoring) carriesSitesAt(task *testTask, state *outboundState, seq uint64, history adapter.URLTestHistory, sites []string, needProof bool) (adapter.URLTestHistory, error) {\n\tif task != nil && task.settled.Load() {\n\t\treturn adapter.URLTestHistory{Time: history.Time, Delay: TimeoutDelay}, errNotRegistered\n\t}\n\tm.resetAccess.RLock()\n\tcurrent := m.getState(state.outbound.Tag())\n\tvalid := current != nil && current.outbound == state.outbound && canURLTest(current.outbound)\n\tif valid {\n\t\tcurrent.mu.Lock()\n\t\tvalid = (task == nil || !task.settled.Load()) && current.resetSeq == seq\n\t\tcurrent.mu.Unlock()\n\t}\n\tm.resetAccess.RUnlock()\n\tif !valid {\n\t\treturn adapter.URLTestHistory{Time: history.Time, Delay: TimeoutDelay}, errNotRegistered\n\t}\n\tstoreFailedSites := func(value *[]string) {\n\t\tif task != nil && task.settled.Load() {\n\t\t\treturn\n\t\t}\n\t\tm.resetAccess.RLock()\n\t\tdefer m.resetAccess.RUnlock()\n\t\tcurrent := m.getState(state.outbound.Tag())\n\t\tif current == nil || current.outbound != state.outbound || !canURLTest(current.outbound) {\n\t\t\treturn\n\t\t}\n\t\tcurrent.mu.Lock()\n\t\tif (task == nil || !task.settled.Load()) && current.resetSeq == seq {\n\t\t\tcurrent.failedSites.Store(value)\n\t\t}\n\t\tcurrent.mu.Unlock()\n\t}\n' \
                    --replace-fail \
                    $'\tif err != nil {\n\t\tm.withCurrent(state, func(current *outboundState) { current.failedSites.Store(&sites) })\n\t\tm.logger.Warn("MONITORING result ", state.outbound.Tag(), ": failed: ", err)\n\t\treturn failed, err\n\t}\n\tm.withCurrent(state, func(current *outboundState) { current.failedSites.Store(nil) })\n' \
                    $'\tif err != nil {\n\t\tstoreFailedSites(&sites)\n\t\tm.logger.Warn("MONITORING result ", state.outbound.Tag(), ": failed: ", err)\n\t\treturn failed, err\n\t}\n\tstoreFailedSites(nil)\n'
                  if grep -qF '// a notice is no result either' common/monitoring/h_failure_proof.go; then
                    substituteInPlace common/monitoring/h_failure_proof.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) dropCheck(task *testTask, state *outboundState) {\n\tm.logger.Info("MONITORING ", task.outboundTag, ": failed its test, as the others did: the network\'s, kept")\n\tm.withCurrent(state, func(current *outboundState) {\n\t\tcurrent.mu.Lock()\n\t\tcurrent.priorityQueued = false\n\t\tif current.tentative { // a notice is no result either\n\t\t\tcurrent.history = current.confirmed\n\t\t\tcurrent.history.IsFromCache = false\n\t\t\tcurrent.tentative = false\n\t\t}\n\t\tgroupTags := current.groupTags\n\t\tcurrent.mu.Unlock()\n\t\tm.emitGroupEvent(groupTags)\n\t})\n\tm.abandon(task, errNothingProved)\n}\n' \
                      $'func (m *OutboundMonitoring) dropCheck(task *testTask, state *outboundState) {\n\tif task.settled.Load() {\n\t\treturn\n\t}\n\tm.logger.Info("MONITORING ", task.outboundTag, ": failed its test, as the others did: the network\'s, kept")\n\tvar groupTags []string\n\tm.resetAccess.RLock()\n\tif current := m.getState(task.outboundTag); current != nil && current.outbound == state.outbound && canURLTest(current.outbound) {\n\t\tcurrent.mu.Lock()\n\t\tif !task.settled.Load() && task.resetSeq == current.resetSeq {\n\t\t\tcurrent.priorityQueued = false\n\t\t\tif current.tentative { // a notice is no result either\n\t\t\t\tcurrent.history = current.confirmed\n\t\t\t\tcurrent.history.IsFromCache = false\n\t\t\t\tcurrent.tentative = false\n\t\t\t}\n\t\t\tgroupTags = current.groupTags\n\t\t}\n\t\tcurrent.mu.Unlock()\n\t}\n\tm.resetAccess.RUnlock()\n\tif len(groupTags) > 0 {\n\t\tm.emitGroupEvent(groupTags)\n\t}\n\tm.abandon(task, errNothingProved)\n}\n'
                  else
                    substituteInPlace common/monitoring/h_failure_proof.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) dropCheck(task *testTask, state *outboundState) {\n\tm.logger.Info("MONITORING ", task.outboundTag, ": failed its test, as the others did: the network\'s, kept")\n\tm.withCurrent(state, func(current *outboundState) {\n\t\tcurrent.mu.Lock()\n\t\tcurrent.priorityQueued = false\n\t\tif current.tentative { // the miss before its second test (missedOnce)\n\t\t\tcurrent.history = current.confirmed\n\t\t\tcurrent.history.IsFromCache = false\n\t\t\tcurrent.tentative = false\n\t\t}\n\t\tgroupTags := current.groupTags\n\t\tcurrent.mu.Unlock()\n\t\tm.emitGroupEvent(groupTags)\n\t})\n\tm.abandon(task, errNothingProved)\n}\n' \
                      $'func (m *OutboundMonitoring) dropCheck(task *testTask, state *outboundState) {\n\tif task.settled.Load() {\n\t\treturn\n\t}\n\tm.logger.Info("MONITORING ", task.outboundTag, ": failed its test, as the others did: the network\'s, kept")\n\tvar groupTags []string\n\tm.resetAccess.RLock()\n\tif current := m.getState(task.outboundTag); current != nil && current.outbound == state.outbound && canURLTest(current.outbound) {\n\t\tcurrent.mu.Lock()\n\t\tif !task.settled.Load() && task.resetSeq == current.resetSeq {\n\t\t\tcurrent.priorityQueued = false\n\t\t\tif current.tentative { // the miss before its second test (missedOnce)\n\t\t\t\tcurrent.history = current.confirmed\n\t\t\t\tcurrent.history.IsFromCache = false\n\t\t\t\tcurrent.tentative = false\n\t\t\t}\n\t\t\tgroupTags = current.groupTags\n\t\t}\n\t\tcurrent.mu.Unlock()\n\t}\n\tm.resetAccess.RUnlock()\n\tif len(groupTags) > 0 {\n\t\tm.emitGroupEvent(groupTags)\n\t}\n\tm.abandon(task, errNothingProved)\n}\n'
                  fi
                fi
                if [[ -f common/monitoring/h_outage.go ]] && ! grep -qF 'canURLTest(state.outbound)' common/monitoring/h_outage.go; then
                  substituteInPlace common/monitoring/h_outage.go \
                    --replace-fail \
                    $'\treturn !isGroup && state.outbound.Type() != C.TypeDirect\n' \
                    $'\treturn !isGroup && state.outbound.Type() != C.TypeDirect && canURLTest(state.outbound)\n'
                fi
                if [[ -f common/monitoring/h_read_history.go ]] && ! grep -qF '!canURLTest(state.outbound)' common/monitoring/h_read_history.go; then
                  substituteInPlace common/monitoring/h_read_history.go \
                    --replace-fail \
                    $'\tstate, known := registry.outbounds[outboundTag]\n\tif !known {\n\t\treturn false\n\t}\n\tif !m.readUrlTest(outboundTag, history) {\n' \
                    $'\tstate, known := registry.outbounds[outboundTag]\n\tif !known {\n\t\treturn false\n\t}\n\tif !canURLTest(state.outbound) {\n\t\t*history = adapter.URLTestHistory{}\n\t\treturn true\n\t}\n\tif !m.readUrlTest(outboundTag, history) {\n' \
                    --replace-fail \
                    $'\tstate.mu.Lock()\n\tdefer state.mu.Unlock()\n' \
                    $'\tif !canURLTest(state.outbound) {\n\t\t*history = adapter.URLTestHistory{}\n\t\treturn true\n\t}\n\tstate.mu.Lock()\n\tdefer state.mu.Unlock()\n'
                fi
                if [[ -f common/monitoring/outbound_monitoring.go ]] && ! grep -qF 'func canURLTest(' common/monitoring/outbound_monitoring.go; then
                  if grep -qF 'state.testURL = m.currentURL()' common/monitoring/outbound_monitoring.go; then
                    oldTestUrlGuard=$'\t\tif state.testURL != m.currentURL() { // but not one against another URL\n\t\t\tgo m.testAfter(state.testDone, task)\n\t\t\tstate.mu.Unlock()\n\t\t\treturn\n\t\t}\n'
                    oldTestUrlAssign=$'\tstate.testURL = m.currentURL()       //H\n'
                    prevSameUrlDecl=$'\t\t\tvar sameURL bool\n'
                    prevSameUrlRead=$'\t\t\t\tsameURL = prev.testURL == m.currentURL()\n'
                    prevSameUrlGuard=$'\t\t\t\tif !sameURL {\n\t\t\t\t\tgo m.testAfter(prevDone, task)\n\t\t\t\t\treturn\n\t\t\t\t}\n'
                    startTestUrl=$'\t\t\tstate.testURL = m.currentURL()       //H\n'
                    joinSameUrlRead=$'\t\t\tdone := state.testDone\n\t\t\tsameURL := state.testURL == m.currentURL()\n'
                    joinSameUrlGuard=$'\t\t\tif !sameURL {\n\t\t\t\tgo m.testAfter(done, task)\n\t\t\t\treturn\n\t\t\t}\n'
                  else
                    oldTestUrlGuard=""
                    oldTestUrlAssign=""
                    prevSameUrlDecl=""
                    prevSameUrlRead=""
                    prevSameUrlGuard=""
                    startTestUrl=""
                    joinSameUrlRead=""
                    joinSameUrlGuard=""
                  fi
                  oldExecuteTask=$'\tstate := m.reg().outbounds[task.outboundTag]\n\tif state == nil {\n\t\tm.abandon(task, errNotRegistered) //H: a reload removed it while it was queued; see abandon\n\t\treturn\n\t}\n\n\tstate.mu.Lock()\n\tif state.testing { //H: a test of it runs: its result is this one\'s, see joinRunningTest\n'"''${oldTestUrlGuard}"$'\t\tstate.mu.Unlock()\n\t\tif task.priority {\n\t\t\tm.joinRunningTest(task, state)\n\t\t} else {\n\t\t\tgo m.joinRunningTest(task, state) // the worker is not held for the running test\n\t\t}\n\t\treturn\n\t}\n\tstate.testing = true\n\tstate.testDone = make(chan struct{}) //H\n'"''${oldTestUrlAssign}"$'\tstate.mu.Unlock()\n'
                  newExecuteTask=$'\tvar state *outboundState\n\tfor {\n\t\tm.resetAccess.RLock()\n\t\tstate = m.reg().outbounds[task.outboundTag]\n\t\tif state == nil {\n\t\t\tm.resetAccess.RUnlock()\n\t\t\tm.abandon(task, errNotRegistered) //H: a reload removed it while it was queued; see abandon\n\t\t\treturn\n\t\t}\n\t\tcanTest := canURLTest(state.outbound)\n\t\tstate.mu.Lock()\n\t\tif !canTest || task.resetSeq != state.resetSeq || (task.expected != nil && state.outbound != task.expected) {\n\t\t\tif task.resetSeq == state.resetSeq && (task.expected == nil || state.outbound == task.expected) {\n\t\t\t\tif task.priority {\n\t\t\t\t\tstate.priorityQueued = false\n\t\t\t\t} else {\n\t\t\t\t\tstate.queued = false\n\t\t\t\t\tstate.enqueuedCycle = 0\n\t\t\t\t}\n\t\t\t}\n\t\t\tstate.mu.Unlock()\n\t\t\tm.resetAccess.RUnlock()\n\t\t\tm.abandon(task, errNotRegistered)\n\t\t\treturn\n\t\t}\n\t\tprev := state.prevState\n\t\tif prev != nil {\n\t\t\tstate.mu.Unlock()\n\t\t\tprev.mu.Lock()\n\t\t\tvar prevDone chan struct{}\n\t\t\tvar sameSeq bool\n'"''${prevSameUrlDecl}"$'\t\t\tif prev.testing {\n\t\t\t\tprevDone = prev.testDone\n\t\t\t\tsameSeq = prev.testResetSeq == task.resetSeq\n'"''${prevSameUrlRead}"$'\t\t\t}\n\t\t\tprev.mu.Unlock()\n\t\t\tif prevDone == nil {\n\t\t\t\tstate.mu.Lock()\n\t\t\t\tif state.prevState == prev {\n\t\t\t\t\tstate.prevState = nil\n\t\t\t\t}\n\t\t\t\tstate.mu.Unlock()\n\t\t\t\tm.resetAccess.RUnlock()\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tm.resetAccess.RUnlock()\n\t\t\tif sameSeq {\n'"''${prevSameUrlGuard}"$'\t\t\t\tif task.priority {\n\t\t\t\t\tm.joinRunningTest(task, prev)\n\t\t\t\t} else {\n\t\t\t\t\tgo m.joinRunningTest(task, prev)\n\t\t\t\t}\n\t\t\t\treturn\n\t\t\t}\n\t\t\tselect {\n\t\t\tcase <-m.ctx.Done():\n\t\t\t\treturn\n\t\t\tcase <-prevDone:\n\t\t\t}\n\t\t\tcontinue\n\t\t}\n\t\tif !state.testing {\n\t\t\tstate.testing = true\n\t\t\tstate.testResetSeq = task.resetSeq\n\t\t\tstate.testDone = make(chan struct{}) //H\n'"''${startTestUrl}"$'\t\t\tstate.mu.Unlock()\n\t\t\tm.resetAccess.RUnlock()\n\t\t\tbreak\n\t\t}\n\t\tif state.testResetSeq == task.resetSeq {\n'"''${joinSameUrlRead}"$'\t\t\tstate.mu.Unlock()\n\t\t\tm.resetAccess.RUnlock()\n'"''${joinSameUrlGuard}"$'\t\t\tif task.priority {\n\t\t\t\tm.joinRunningTest(task, state)\n\t\t\t} else {\n\t\t\t\tgo m.joinRunningTest(task, state) // the worker is not held for the running test\n\t\t\t}\n\t\t\treturn\n\t\t}\n\t\tdone := state.testDone\n\t\tstate.mu.Unlock()\n\t\tm.resetAccess.RUnlock()\n\t\tselect {\n\t\tcase <-m.ctx.Done():\n\t\t\treturn\n\t\tcase <-done:\n\t\t}\n\t}\n'
                  substituteInPlace common/monitoring/outbound_monitoring.go \
                    --replace-fail \
                    $'type testTask struct {\n' \
                    $'type testTask struct {\n\tresetSeq    uint64\n\thasResetSeq bool\n\texpected    adapter.Outbound\n' \
                    --replace-fail \
                    $'\tregistry     atomic.Pointer[monitoringRegistry]\n\treloadAccess sync.Mutex\n' \
                    $'\tregistry     atomic.Pointer[monitoringRegistry]\n\treloadAccess sync.Mutex\n\tresetAccess  sync.RWMutex\n\tsaveAccess   sync.Mutex\n\tresetGen     atomic.Uint64\n' \
                    --replace-fail \
                    $'type testOutcome struct {\n' \
                    $'type testOutcome struct {\n\toutbound    adapter.Outbound\n\tresetSeq    uint64\n' \
                    --replace-fail \
                    $'\tenqueuedCycle  uint64\n' \
                    $'\tenqueuedCycle  uint64\n\tresetSeq       uint64\n\ttestResetSeq   uint64\n\tprevState      *outboundState\n' \
                    --replace-fail \
                    $'\t\tm.registry.Store(registry)\n\t\tm.logger.Info("registered ", len(registry.outbounds), " outbounds for monitoring")\n' \
                    $'\t\tm.registry.Store(registry)\n\t\tm.syncHistoryOwners(registry)\n\t\tm.logger.Info("registered ", len(registry.outbounds), " outbounds for monitoring")\n' \
                    --replace-fail \
                    $'\tstate.mu.Lock()\n\this := state.history\n\this.IsFromCache = state.from_cache\n\tstate.mu.Unlock()\n\treturn &his\n' \
                    $'\tif !canURLTest(state.outbound) {\n\t\treturn &adapter.URLTestHistory{}\n\t}\n\tstate.mu.Lock()\n\this := state.history\n\this.IsFromCache = state.from_cache\n\tstate.mu.Unlock()\n\treturn &his\n' \
                    --replace-fail \
                    $'\t\tstate := m.getState(outboundTag)\n\t\tif state == nil {\n\t\t\treturn errors.New("outbound not registered")\n\t\t}\n' \
                    $'\t\tstate := m.getState(outboundTag)\n\t\tif state == nil {\n\t\t\treturn errors.New("outbound not registered")\n\t\t}\n\t\tif !canURLTest(state.outbound) {\n\t\t\treturn nil\n\t\t}\n' \
                    --replace-fail \
                    $'func (m *OutboundMonitoring) InvalidateTest(outboundTag string) error {\n\tstate := m.getState(outboundTag)\n\tif state == nil {\n\t\treturn errors.New("outbound not registered")\n\t}\n' \
                    $'func (m *OutboundMonitoring) InvalidateTest(outboundTag string) error {\n\tstate := m.getState(outboundTag)\n\tif state == nil {\n\t\treturn errors.New("outbound not registered")\n\t}\n\tif !canURLTest(state.outbound) {\n\t\treturn nil\n\t}\n' \
                    --replace-fail \
                    "''${oldExecuteTask}" \
                    "''${newExecuteTask}" \
                    --replace-fail \
                    $'\t\t\tstate.mu.Lock()\n\t\t\ttask.waits++ //H\n\t\t\ttask.cycleID++\n\t\t\tstate.priorityQueued = false // H: the retry queues it again; left set, every URL test of it was dropped\n\t\t\tstate.mu.Unlock()\n' \
                    $'\t\t\tcurrent := m.getState(task.outboundTag)\n\t\t\tif current == nil || current.outbound != state.outbound || !canURLTest(current.outbound) {\n\t\t\t\tm.abandon(task, errNotRegistered)\n\t\t\t\treturn\n\t\t\t}\n\t\t\tif current != state {\n\t\t\t\tstate.mu.Lock()\n\t\t\t\tif task.resetSeq == state.resetSeq {\n\t\t\t\t\tstate.priorityQueued = false\n\t\t\t\t}\n\t\t\t\tstate.mu.Unlock()\n\t\t\t}\n\t\t\tcurrent.mu.Lock()\n\t\t\tif task.resetSeq != current.resetSeq {\n\t\t\t\tcurrent.mu.Unlock()\n\t\t\t\tm.abandon(task, errNotRegistered)\n\t\t\t\treturn\n\t\t\t}\n\t\t\ttask.waits++ //H\n\t\t\ttask.cycleID++\n\t\t\tcurrent.priorityQueued = false // H: the retry queues it again; left set, every URL test of it was dropped\n\t\t\tcurrent.mu.Unlock()\n' \
                    --replace-fail \
                    $'\tstate, ok := m.reg().outbounds[task.outboundTag]\n\tif !ok {\n\t\treturn false\n\t}\n\tstate.mu.Lock()\n\tdefer state.mu.Unlock()\n\n\tif task.priority {\n' \
                    $'\tm.resetAccess.RLock()\n\tdefer m.resetAccess.RUnlock()\n\tstate, ok := m.reg().outbounds[task.outboundTag]\n\tif !ok || !canURLTest(state.outbound) {\n\t\treturn false\n\t}\n\tstate.mu.Lock()\n\tdefer state.mu.Unlock()\n\tif task.hasResetSeq {\n\t\tif task.resetSeq != state.resetSeq || (task.expected != nil && state.outbound != task.expected) {\n\t\t\treturn false\n\t\t}\n\t} else {\n\t\ttask.resetSeq = state.resetSeq\n\t\ttask.expected = state.outbound\n\t\ttask.hasResetSeq = true\n\t}\n\n\tif task.priority {\n' \
                    --replace-fail \
                    $'\tstate, ok := m.reg().outbounds[outcome.outboundTag]\n\tif !ok {\n\t\treturn nil\n\t}\n\tstate.mu.Lock()\n\tdefer state.mu.Unlock()\n\n\tstate.queued = false\n' \
                    $'\tm.resetAccess.RLock()\n\tdefer m.resetAccess.RUnlock()\n\tstate, ok := m.reg().outbounds[outcome.outboundTag]\n\tif !ok || (outcome.outbound != nil && state.outbound != outcome.outbound) {\n\t\treturn nil\n\t}\n\tcanTest := canURLTest(state.outbound)\n\tstate.mu.Lock()\n\tdefer state.mu.Unlock()\n\tif outcome.resetSeq != state.resetSeq {\n\t\treturn nil\n\t}\n\tif !canTest {\n\t\tstate.queued = false\n\t\tstate.priorityQueued = false\n\t\tstate.enqueuedCycle = 0\n\t\treturn nil\n\t}\n\n\tstate.queued = false\n' \
                    --replace-fail \
                    $'\t\tif !isGroup {\n\t\t\treturn adapter.IsReady(state.outbound) && state.tested()\n\t\t}\n' \
                    $'\t\tif !isGroup {\n\t\t\treturn adapter.IsReady(state.outbound) && (!canURLTest(state.outbound) || state.tested())\n\t\t}\n' \
                    --replace-fail \
                    $'\t\t\tfor member := range grp.outbounds {\n\t\t\t\tif memberState, ok := reg.outbounds[member]; ok && memberState.tested() {\n\t\t\t\t\treturn true\n\t\t\t\t}\n\t\t\t}\n' \
                    $'\t\t\tfor member := range grp.outbounds {\n\t\t\t\tif memberState, ok := reg.outbounds[member]; ok && (memberState.tested() || (!canURLTest(memberState.outbound) && adapter.IsReady(memberState.outbound))) {\n\t\t\t\t\treturn true\n\t\t\t\t}\n\t\t\t}\n' \
                    --replace-fail \
                    $'\tdefer func() {\n\t\tif m.cacheDirty.Swap(false) {\n\t\t\tm.saveHistory()\n\t\t}\n\t}()\n' \
                    $'\tdefer func() {\n\t\tif m.cacheDirty.Load() {\n\t\t\tm.saveHistory()\n\t\t}\n\t}()\n'
                  if grep -qF 'outbounds := m.reg().outbounds //H' common/monitoring/outbound_monitoring.go; then
                    oldSaveHistoryBody=$'\toutbounds := m.reg().outbounds //H\n\thistory := &History{\n\t\tOutboundData: make(map[string]*adapter.URLTestHistory, len(outbounds)), //H\n\t}\n\tfor tag, state := range outbounds { //H\n'
                  else
                    oldSaveHistoryBody=$'\thistory := &History{\n\t\tOutboundData: make(map[string]*adapter.URLTestHistory),\n\t}\n\tfor tag, state := range m.reg().outbounds {\n'
                  fi
                  if grep -qF 'savedResults(history.OutboundData)' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) saveHistory() error {\n\tif m.cache == nil {\n\t\treturn nil\n\t}\n'"''${oldSaveHistoryBody}"$'\t\tstate.mu.Lock()\n\t\th := state.history\n\t\tstate.mu.Unlock()\n\t\thistory.OutboundData[tag] = &h\n\t}\n\thistory.OutboundData = savedResults(history.OutboundData) //H: of an encrypted profile, without its servers\n\tm.remembered.putInto(history.OutboundData)                //H\n\tcontent, err := json.Marshal(history)\n\tif err != nil {\n\t\tm.logger.Error("failed to marshal outbound monitoring history: ", err)\n\t\treturn err\n\t}\n\tm.cache.SaveBinary("outbound_monitoring_history", &adapter.SavedBinary{\n\t\tLastUpdated: time.Now(),\n\t\tContent:     content,\n\t})\n\treturn nil\n}' \
                      $'func (m *OutboundMonitoring) saveHistory() error {\n\tif m.cache == nil {\n\t\treturn nil\n\t}\n\tm.saveAccess.Lock()\n\tdefer m.saveAccess.Unlock()\n\tfor {\n\t\tgen := m.resetGen.Load()\n\t\tm.cacheDirty.Store(false)\n\t\tm.resetAccess.RLock()\n\t\toutbounds := m.reg().outbounds\n\t\thistory := &History{\n\t\t\tOutboundData: make(map[string]*adapter.URLTestHistory, len(outbounds)),\n\t\t}\n\t\tfor tag, state := range outbounds {\n\t\t\tif !canURLTest(state.outbound) {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tstate.mu.Lock()\n\t\t\th := state.history\n\t\t\tstate.mu.Unlock()\n\t\t\thistory.OutboundData[tag] = &h\n\t\t}\n\t\tm.resetAccess.RUnlock()\n\t\thistory.OutboundData = savedResults(history.OutboundData) //H: of an encrypted profile, without its servers\n\t\tm.remembered.putInto(history.OutboundData)                //H\n\t\tcontent, err := json.Marshal(history)\n\t\tif err != nil {\n\t\t\tm.logger.Error("failed to marshal outbound monitoring history: ", err)\n\t\t\treturn err\n\t\t}\n\t\tm.cache.SaveBinary("outbound_monitoring_history", &adapter.SavedBinary{\n\t\t\tLastUpdated: time.Now(),\n\t\t\tContent:     content,\n\t\t})\n\t\tif m.resetGen.Load() == gen {\n\t\t\treturn nil\n\t\t}\n\t}\n}'
                  else
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) saveHistory() error {\n\tif m.cache == nil {\n\t\treturn nil\n\t}\n'"''${oldSaveHistoryBody}"$'\t\tstate.mu.Lock()\n\t\th := state.history\n\t\tstate.mu.Unlock()\n\t\thistory.OutboundData[tag] = &h\n\t}\n\tcontent, err := json.Marshal(history)\n\tif err != nil {\n\t\tm.logger.Error("failed to marshal outbound monitoring history: ", err)\n\t\treturn err\n\t}\n\tm.cache.SaveBinary("outbound_monitoring_history", &adapter.SavedBinary{\n\t\tLastUpdated: time.Now(),\n\t\tContent:     content,\n\t})\n\treturn nil\n}' \
                      $'func (m *OutboundMonitoring) saveHistory() error {\n\tif m.cache == nil {\n\t\treturn nil\n\t}\n\tm.saveAccess.Lock()\n\tdefer m.saveAccess.Unlock()\n\tfor {\n\t\tgen := m.resetGen.Load()\n\t\tm.cacheDirty.Store(false)\n\t\tm.resetAccess.RLock()\n\t\toutbounds := m.reg().outbounds\n\t\thistory := &History{\n\t\t\tOutboundData: make(map[string]*adapter.URLTestHistory, len(outbounds)),\n\t\t}\n\t\tfor tag, state := range outbounds {\n\t\t\tif !canURLTest(state.outbound) {\n\t\t\t\tcontinue\n\t\t\t}\n\t\t\tstate.mu.Lock()\n\t\t\th := state.history\n\t\t\tstate.mu.Unlock()\n\t\t\thistory.OutboundData[tag] = &h\n\t\t}\n\t\tm.resetAccess.RUnlock()\n\t\tcontent, err := json.Marshal(history)\n\t\tif err != nil {\n\t\t\tm.logger.Error("failed to marshal outbound monitoring history: ", err)\n\t\t\treturn err\n\t\t}\n\t\tm.cache.SaveBinary("outbound_monitoring_history", &adapter.SavedBinary{\n\t\t\tLastUpdated: time.Now(),\n\t\t\tContent:     content,\n\t\t})\n\t\tif m.resetGen.Load() == gen {\n\t\t\treturn nil\n\t\t}\n\t}\n}'
                  fi
                  if grep -qF 'takeSaved(history.OutboundData, tag)' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\t\tif his := takeSaved(history.OutboundData, tag); his != nil { //H\n\t\t\tif _, ok := m.reg().groups[tag]; ok {\n' \
                      $'\t\tif his := takeSaved(history.OutboundData, tag); his != nil { //H\n\t\t\tif _, ok := m.reg().groups[tag]; ok || !canURLTest(state.outbound) {\n'
                  else
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\tfor tag, his := range history.OutboundData {\n\t\tif state, ok := m.reg().outbounds[tag]; ok && his != nil {\n' \
                      $'\tfor tag, his := range history.OutboundData {\n\t\tif state, ok := m.reg().outbounds[tag]; ok && his != nil && canURLTest(state.outbound) {\n'
                  fi
                  if grep -qF 'm.learnIpInfo(tag, out, known.IpInfo == nil || known.IpInfoFromCache, release) //H' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\tout.mu.Lock() //H: results of other tests of this outbound are stored meanwhile\n\tknown := out.history\n\tout.mu.Unlock()\n' \
                      $'\tcurrent := m.getState(tag)\n\tif current == nil || current.outbound != out.outbound || !canURLTest(current.outbound) {\n\t\treturn adapter.URLTestHistory{Delay: TimeoutDelay}, errNotRegistered\n\t}\n\tcurrent.mu.Lock()\n\tif current.resetSeq != seq {\n\t\tcurrent.mu.Unlock()\n\t\treturn adapter.URLTestHistory{Delay: TimeoutDelay}, errNotRegistered\n\t}\n\tknown := current.history\n\tcurrent.mu.Unlock()\n' \
                      --replace-fail \
                      'm.learnIpInfo(tag, out, known.IpInfo == nil || known.IpInfoFromCache, release) //H' \
                      'm.learnIpInfoAt(tag, out, seq, known.IpInfo == nil || known.IpInfoFromCache, release) //H'
                  elif grep -qF 'if m.verifyIPv6 && (out.history.IPv6 == nil || out.history.IPv6FromCache)' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\tif m.verifyIPv6 && (out.history.IPv6 == nil || out.history.IPv6FromCache) { //H: once per run, like the IP lookup\n\t\this.IPv6 = m.verifyIPv6Of(parent, out, m.urls[idx]) //H\n\t} //H\n\tif out.history.IpInfo == nil || out.history.IpInfoFromCache { //H: until looked up in this run\n\n\t\tctx, cancel2 := context.WithTimeout(parent, factor*m.urlTestTimeout) //H\n\t\tdefer cancel2()\n\n\t\tnewip, t, err := ipinfo.GetIpInfo(m.logger, ctx, out.outbound, m.ipInfoURL)\n\t\tif err == nil {\n\t\t\this.IpInfo = mergeIpInfo(out.history.IpInfo, newip)\n' \
                      $'\tcurrent := m.getState(tag)\n\tif current == nil || current.outbound != out.outbound || !canURLTest(current.outbound) {\n\t\treturn adapter.URLTestHistory{Delay: TimeoutDelay}, errNotRegistered\n\t}\n\tcurrent.mu.Lock()\n\tif current.resetSeq != seq {\n\t\tcurrent.mu.Unlock()\n\t\treturn adapter.URLTestHistory{Delay: TimeoutDelay}, errNotRegistered\n\t}\n\tknown := current.history\n\tcurrent.mu.Unlock()\n\tif m.verifyIPv6 && (known.IPv6 == nil || known.IPv6FromCache) { //H: once per run, like the IP lookup\n\t\this.IPv6 = m.verifyIPv6Of(parent, out, m.urls[idx]) //H\n\t} //H\n\tif known.IpInfo == nil || known.IpInfoFromCache { //H: until looked up in this run\n\n\t\tctx, cancel2 := context.WithTimeout(parent, factor*m.urlTestTimeout) //H\n\t\tdefer cancel2()\n\n\t\tnewip, t, err := ipinfo.GetIpInfo(m.logger, ctx, out.outbound, m.ipInfoURL)\n\t\tif err == nil {\n\t\t\this.IpInfo = mergeIpInfo(known.IpInfo, newip)\n'
                  fi
                  if grep -qF 'if _, ok := registry.groups[tag]; ok { //H' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\t\tif _, ok := registry.groups[tag]; ok { //H\n\t\t\tcontinue\n\t\t}\n' \
                      $'\t\tif _, ok := registry.groups[tag]; ok { //H\n\t\t\tcontinue\n\t\t}\n\t\tif !canURLTest(state.outbound) {\n\t\t\tcontinue\n\t\t}\n'
                  elif grep -qF 'for tag, state := range m.reg().outbounds {' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\tfor tag, state := range m.reg().outbounds {\n\t\tif _, ok := m.reg().groups[tag]; ok {\n\t\t\tcontinue\n\t\t}\n' \
                      $'\tfor tag, state := range m.reg().outbounds {\n\t\tif _, ok := m.reg().groups[tag]; ok {\n\t\t\tcontinue\n\t\t}\n\t\tif !canURLTest(state.outbound) {\n\t\t\tcontinue\n\t\t}\n'
                  else
                    echo "Unexpected common/monitoring/outbound_monitoring.go collectCycleTargets layout" >&2
                    exit 1
                  fi
                  if grep -qF 'm.history.StoreURLTestHistory(outcome.outboundTag, &state.history)' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\tm.history.StoreURLTestHistory(outcome.outboundTag, &state.history)\n' \
                      $'\tm.storeHistory(outcome.outboundTag, state.history)\n'
                  fi
                  if grep -qF 'pingOnly bool)' common/monitoring/outbound_monitoring.go; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      'delay, err := m.tester(m.ctx, task.outboundTag, interim, task.staged, worked, task.pingOnly)' \
                      'delay, err := m.testerAt(state, task.resetSeq, true, m.ctx, task.outboundTag, interim, task.staged, worked, task.pingOnly)' \
                      --replace-fail \
                      'delay, err = m.tester(m.ctx, task.outboundTag, interim, task.staged, worked, task.pingOnly)' \
                      'delay, err = m.testerAt(state, task.resetSeq, true, m.ctx, task.outboundTag, interim, task.staged, worked, task.pingOnly)' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) tester(parent context.Context, tag string, interim func(adapter.URLTestHistory, bool), staged bool, worked bool, pingOnly bool) (adapter.URLTestHistory, error) { //H: pingOnly\n\tout, ok := m.reg().outbounds[tag]\n\tif !ok {\n\t\treturn adapter.URLTestHistory{Delay: 0}, errors.New("outbound not registered")\n\t}\n' \
                      $'func (m *OutboundMonitoring) tester(parent context.Context, tag string, interim func(adapter.URLTestHistory, bool), staged bool, worked bool, pingOnly bool) (adapter.URLTestHistory, error) { //H: pingOnly\n\treturn m.testerAt(nil, 0, false, parent, tag, interim, staged, worked, pingOnly)\n}\n\nfunc (m *OutboundMonitoring) testerAt(expected *outboundState, expectedSeq uint64, hasSeq bool, parent context.Context, tag string, interim func(adapter.URLTestHistory, bool), staged bool, worked bool, pingOnly bool) (adapter.URLTestHistory, error) {\n\tout, ok := m.reg().outbounds[tag]\n\tif !ok || !canURLTest(out.outbound) || (expected != nil && out.outbound != expected.outbound) {\n\t\treturn adapter.URLTestHistory{Delay: 0}, errors.New("outbound not registered")\n\t}\n\tout.mu.Lock()\n\tseq := expectedSeq\n\tif !hasSeq {\n\t\tseq = out.resetSeq\n\t\tif out.testing {\n\t\t\tseq = out.testResetSeq\n\t\t}\n\t}\n\tstale := out.resetSeq != seq\n\tout.mu.Unlock()\n\tif stale {\n\t\treturn adapter.URLTestHistory{Delay: TimeoutDelay}, errNotRegistered\n\t}\n'
                  else
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      'delay, err := m.tester(m.ctx, task.outboundTag, interim, task.staged, worked)' \
                      'delay, err := m.testerAt(state, task.resetSeq, true, m.ctx, task.outboundTag, interim, task.staged, worked)' \
                      --replace-fail \
                      'delay, err = m.tester(m.ctx, task.outboundTag, interim, task.staged, worked)' \
                      'delay, err = m.testerAt(state, task.resetSeq, true, m.ctx, task.outboundTag, interim, task.staged, worked)' \
                      --replace-fail \
                      $'func (m *OutboundMonitoring) tester(parent context.Context, tag string, interim func(adapter.URLTestHistory, bool), staged bool, worked bool) (adapter.URLTestHistory, error) {\n\tout, ok := m.reg().outbounds[tag]\n\tif !ok {\n\t\treturn adapter.URLTestHistory{Delay: 0}, errors.New("outbound not registered")\n\t}\n' \
                      $'func (m *OutboundMonitoring) tester(parent context.Context, tag string, interim func(adapter.URLTestHistory, bool), staged bool, worked bool) (adapter.URLTestHistory, error) {\n\treturn m.testerAt(nil, 0, false, parent, tag, interim, staged, worked)\n}\n\nfunc (m *OutboundMonitoring) testerAt(expected *outboundState, expectedSeq uint64, hasSeq bool, parent context.Context, tag string, interim func(adapter.URLTestHistory, bool), staged bool, worked bool) (adapter.URLTestHistory, error) {\n\tout, ok := m.reg().outbounds[tag]\n\tif !ok || !canURLTest(out.outbound) || (expected != nil && out.outbound != expected.outbound) {\n\t\treturn adapter.URLTestHistory{Delay: 0}, errors.New("outbound not registered")\n\t}\n\tout.mu.Lock()\n\tseq := expectedSeq\n\tif !hasSeq {\n\t\tseq = out.resetSeq\n\t\tif out.testing {\n\t\t\tseq = out.testResetSeq\n\t\t}\n\t}\n\tstale := out.resetSeq != seq\n\tout.mu.Unlock()\n\tif stale {\n\t\treturn adapter.URLTestHistory{Delay: TimeoutDelay}, errNotRegistered\n\t}\n'
                  fi
                  if [[ -f common/monitoring/h_failure_proof.go ]]; then
                    substituteInPlace common/monitoring/outbound_monitoring.go \
                      --replace-fail \
                      $'\t\tif err == nil && len(sites) > 0 { //H\n\t\t\tdelay, err = m.carriesSites(state, delay, sites, needProof) //H\n\t\t} //H\n' \
                      $'\t\tif err == nil && len(sites) > 0 { //H\n\t\t\tdelay, err = m.carriesSitesAt(task, state, task.resetSeq, delay, sites, needProof) //H\n\t\t} //H\n' \
                      --replace-fail \
                      $'\tstate.enqueuedCycle = 0\n\tstate.invalid = outcome.err != nil\n' \
                      $'\tstate.enqueuedCycle = 0\n\tstate.invalid = outcome.err != nil\n\tif outcome.err != nil {\n\t\tstate.answeredConn.Store(false)\n\t}\n'
                  fi
                  reset_failure_fields=""
                  reset_dial_failures=""
                  reset_ip_lookup=""
                  clear_removed_failures=""
                  reset_way_fields=""
                  reset_drop_waiting=""
                  store_history_fn=""
                  if [[ -f common/monitoring/h_exit_ipinfo.go ]]; then
                    reset_ip_lookup=$'\tm.ipLookingUp.Delete(state.outbound)\n'
                  fi
                  if [[ -f common/monitoring/h_way.go ]]; then
                    reset_way_fields=$'\tstate.wayRetests = 0\n'
                  fi
                  if [[ -f common/monitoring/h_retest_gap.go ]]; then
                    reset_drop_waiting=$'\tstate.dropWaiting()\n'
                  fi
                  if [[ -f common/monitoring/h_failure_proof.go ]]; then
                    reset_failure_fields=$'\tstate.failureChecked = time.Time{}\n\tstate.answeredConn.Store(false)\n\tstate.failedSites.Store(nil)\n'
                    reset_dial_failures=$'\tm.dialFailures.Delete(outboundTag)\n'
                    clear_removed_failures=$'\t\tm.dialFailures.Delete(tag)\n'
                  elif [[ -f common/monitoring/h_failure_check.go ]]; then
                    reset_dial_failures=$'\tm.dialFailures.Delete(outboundTag)\n'
                    clear_removed_failures=$'\t\tm.dialFailures.Delete(tag)\n'
                  fi
                  if [[ ! -f common/monitoring/h_store_history.go ]]; then
                    store_history_fn=$'\nfunc (m *OutboundMonitoring) storeHistory(tag string, history adapter.URLTestHistory) {\n\tif replacer, ok := m.history.(interface {\n\t\tReplaceURLTestHistory(tag string, history adapter.URLTestHistory)\n\t}); ok {\n\t\treplacer.ReplaceURLTestHistory(tag, history)\n\t\treturn\n\t}\n\tm.history.StoreURLTestHistory(tag, &history)\n}\n'
                  fi
                  cat >> common/monitoring/outbound_monitoring.go <<EOF

        func (state *outboundState) takeRunningTestLocked(old *outboundState) {
        	if old.testing {
        		state.prevState = old
        	} else if prev := old.prevState; prev != nil {
        		prev.mu.Lock()
        		if prev.testing {
        			state.prevState = prev
        		}
        		prev.mu.Unlock()
        	}
        }

        func (m *OutboundMonitoring) syncHistoryOwners(registry *monitoringRegistry) {
        	syncer, ok := m.history.(interface {
        		SyncURLTestOwners(map[string]adapter.Outbound)
        	})
        	if !ok {
        		return
        	}
        	owners := make(map[string]adapter.Outbound, len(registry.outbounds))
        	for tag, state := range registry.outbounds {
        		owners[tag] = state.outbound
        	}
        	syncer.SyncURLTestOwners(owners)
        }

        func (m *OutboundMonitoring) clearStateLocked(outboundTag string, state *outboundState) bool {
        	m.resetGen.Add(1)
        	state.mu.Lock()
        	state.resetSeq++
        	state.invalid = true
        	state.queued = false
        	state.priorityQueued = false
        	state.enqueuedCycle = 0
        	state.tentative = false
        	state.confirmed = adapter.URLTestHistory{}
        	state.history = adapter.URLTestHistory{}
        	state.from_cache = false
        ''${reset_way_fields}''${reset_failure_fields}	state.mu.Unlock()
        ''${reset_drop_waiting}''${reset_ip_lookup}''${reset_dial_failures}	m.ipv6Access.Lock()
        	delete(m.ipv6, outboundTag)
        	m.ipv6Access.Unlock()
        	notifyHistory := false
        	if clearer, ok := m.history.(interface{ ClearURLTestHistoryQuiet(string) }); ok {
        		clearer.ClearURLTestHistoryQuiet(outboundTag)
        		notifyHistory = true
        	} else if clearer, ok := m.history.(interface{ ClearURLTestHistory(string) }); ok {
        		clearer.ClearURLTestHistory(outboundTag)
        	}
        	m.cacheDirty.Store(true)
        	return notifyHistory
        }

        func (m *OutboundMonitoring) purgeDisabledLocked(previous, registry *monitoringRegistry) bool {
        	m.syncHistoryOwners(registry)
        	if previous != nil {
        		for tag, old := range previous.outbounds {
        			cur, kept := registry.outbounds[tag]
        			if !kept || cur.outbound != old.outbound {
        ''${clear_removed_failures}				m.ipv6Access.Lock()
        				delete(m.ipv6, tag)
        				m.ipv6Access.Unlock()
        			}
        		}
        	}
        	notifyHistory := false
        	for tag, state := range registry.outbounds {
        		if canURLTest(state.outbound) {
        			continue
        		}
        		state.mu.Lock()
        		hasState := state.history.Delay != 0 || !state.history.Time.IsZero() || state.history.Error != "" || state.history.IpInfo != nil || state.history.IPv6 != nil || state.history.LastGood != 0 || state.confirmed.Delay != 0 || state.from_cache || state.tentative || state.queued || state.priorityQueued
        		state.mu.Unlock()
        		m.ipv6Access.Lock()
        		_, hasIPv6 := m.ipv6[tag]
        		m.ipv6Access.Unlock()
        		hasHistory := m.history != nil && m.history.LoadURLTestHistory(tag) != nil
        		if hasState || hasIPv6 || hasHistory {
        			if m.clearStateLocked(tag, state) {
        				notifyHistory = true
        			}
        		}
        	}
        	return notifyHistory
        }

        func (m *OutboundMonitoring) ResetURLTest(outboundTag string) {
        	m.resetURLTest(outboundTag, nil)
        }

        func (m *OutboundMonitoring) ResetURLTestFor(outbound adapter.Outbound) {
        	if outbound == nil {
        		return
        	}
        	m.resetURLTest(outbound.Tag(), outbound)
        }

        func (m *OutboundMonitoring) resetURLTest(outboundTag string, expected adapter.Outbound) {
        	m.reloadAccess.Lock()
        	m.resetAccess.Lock()
        	state := m.getState(outboundTag)
        	if state == nil || (expected != nil && state.outbound != expected) {
        		m.resetAccess.Unlock()
        		m.reloadAccess.Unlock()
        		return
        	}
        	canTest := canURLTest(state.outbound)
        	notifyHistory := m.clearStateLocked(outboundTag, state)
        	m.resetAccess.Unlock()
        	m.reloadAccess.Unlock()
        	if notifyHistory {
        		if notifier, ok := m.history.(interface{ NotifyUpdated() }); ok {
        			notifier.NotifyUpdated()
        		}
        	}
        	if m.cache != nil && m.cacheDirty.Load() {
        		_ = m.saveHistory()
        	}
        	if canTest {
        		_ = m.TestNow(outboundTag)
        	} else {
        		m.emitAllGroupEvents(m.reg())
        	}
        }

        func canURLTest(outbound adapter.Outbound) bool {
        	if checker, ok := outbound.(interface{ CanURLTest() bool }); ok {
        		return checker.CanURLTest()
        	}
        	return true
        }
        EOF
                  if [[ -n "$store_history_fn" ]]; then
                    printf '%s' "$store_history_fn" >> common/monitoring/outbound_monitoring.go
                  fi
                fi
                install -m 0644 ${./power_darwin.go} route/power_darwin.go
                install -m 0644 ${./power_linux.go} route/power_linux.go
                install -m 0644 ${./power_other.go} route/power_other.go
                if ! grep -qF 'newPlatformPowerListener(' route/network.go; then
                  substituteInPlace route/network.go \
                    --replace-fail 'if runtime.GOOS == "windows" {' 'if runtime.GOOS == "windows" || runtime.GOOS == "darwin" || runtime.GOOS == "linux" || runtime.GOOS == "android" {' \
                    --replace-fail 'winpowrprof.NewEventListener(r.notifyWindowsPowerEvent)' 'newPlatformPowerListener(r.notifyWindowsPowerEvent)'
                fi
                # Emit ICMP/ICMPv6 Port Unreachable for TPROXY UDP rejections carrying R.ErrReset and unwrap v4-mapped destinations
                if [[ -d protocol/redirect ]]; then
                  install -m 0644 ${./tproxy_icmp_linux.go} protocol/redirect/tproxy_icmp_linux.go
                  install -m 0644 ${./tproxy_icmp_other.go} protocol/redirect/tproxy_icmp_other.go
                  install -m 0644 ${./tproxy_icmp_linux_test.go} protocol/redirect/tproxy_icmp_linux_test.go
                  if [[ -f protocol/redirect/tproxy.go ]]; then
                    if ! grep -qF 'M.SocksaddrFromNetIP(destination).Unwrap()' protocol/redirect/tproxy.go; then
                      substituteInPlace protocol/redirect/tproxy.go \
                        --replace-fail 'M.SocksaddrFromNetIP(destination)' 'M.SocksaddrFromNetIP(destination).Unwrap()'
                    fi
                    if ! grep -qF 'icmpSender' protocol/redirect/tproxy.go; then
                      substituteInPlace protocol/redirect/tproxy.go \
                        --replace-fail \
                        $'\tudpNat   *tun.UDPNat\n' \
                        $'\tudpNat     *tun.UDPNat\n\ticmpSender *tproxyICMPSender\n' \
                        --replace-fail \
                        $'\t\tlogger:  logger,\n\t}\n' \
                        $'\t\tlogger:     logger,\n\t\ticmpSender: newTProxyICMPSender(ctx, options.ListenOptions),\n\t}\n' \
                        --replace-fail \
                        $'\tscope.Add(t.listener.Close)\n' \
                        $'\tscope.Add(t.listener.Close)\n\tscope.Add(t.icmpSender.close)\n' \
                        --replace-fail \
                        $'\treturn true, ctx, writer, func(it error) {\n' \
                        $'\treturn true, ctx, writer, func(it error) {\n\t\tt.icmpSender.send(writer.source, writer.destination.AddrPort(), it)\n'
                    fi
                  fi
                fi
                # Prefer Mark==0 0xFFFF rules and live unicast default routes when detecting Android's default interface without PlatformInterface
                if [[ -f replace/sing-tun/monitor_android.go ]] && ! grep -qF 'fallbackTableIndex' replace/sing-tun/monitor_android.go; then
                  if ! grep -qF '"golang.org/x/sys/unix"' replace/sing-tun/monitor_android.go; then
                    substituteInPlace replace/sing-tun/monitor_android.go \
                      --replace-fail \
                      $'\tE "github.com/sagernet/sing/common/exceptions"\n)' \
                      $'\tE "github.com/sagernet/sing/common/exceptions"\n\n\t"golang.org/x/sys/unix"\n)'
                  fi
                  substituteInPlace replace/sing-tun/monitor_android.go \
                    --replace-fail \
                    $'\tvar defaultTableIndex int\n\tvar vpnEnabled bool\n' \
                    $'\tvar defaultTableIndex int\n\tvar fallbackTableIndex int\n\tvar vpnEnabled bool\n' \
                    --replace-fail \
                    $'\t\tif rule.Mask == 0xFFFF {\n\t\t\tdefaultTableIndex = rule.Table\n\t\t\tbreak\n\t\t}\n\t}\n' \
                    $'\t\tif rule.UIDRange != nil || rule.Table == 0 {\n\t\t\tcontinue\n\t\t}\n\t\tif rule.Mask == 0xFFFF {\n\t\t\tif rule.Mark == 0 {\n\t\t\t\tdefaultTableIndex = rule.Table\n\t\t\t\tbreak\n\t\t\t}\n\t\t\tif fallbackTableIndex == 0 {\n\t\t\t\tfallbackTableIndex = rule.Table\n\t\t\t}\n\t\t}\n\t}\n\tif defaultTableIndex == 0 {\n\t\tdefaultTableIndex = fallbackTableIndex\n\t}\n' \
                    --replace-fail \
                    $'\tvar link netlink.Link\n\tlink, err = netlink.LinkByIndex(routes[0].LinkIndex)\n' \
                    $'\tlinkIndex := selectDefaultRouteLinkIndex(routes)\n\tif linkIndex == 0 {\n\t\treturn E.Extend(ErrNoRoute, "no usable route in default table ", defaultTableIndex)\n\t}\n\n\tvar link netlink.Link\n\tlink, err = netlink.LinkByIndex(linkIndex)\n'
                  cat >> replace/sing-tun/monitor_android.go <<'EOF'

        func selectDefaultRouteLinkIndex(routes []netlink.Route) int {
        	for _, route := range routes {
        		if route.Type != unix.RTN_UNICAST || route.Flags&unix.RTNH_F_DEAD != 0 {
        			continue
        		}
        		linkIndex := route.LinkIndex
        		if linkIndex == 0 {
        			for _, nexthop := range route.MultiPath {
        				if nexthop.Flags&unix.RTNH_F_DEAD == 0 && nexthop.LinkIndex > 0 {
        					linkIndex = nexthop.LinkIndex
        					break
        				}
        			}
        		}
        		if linkIndex <= 0 {
        			continue
        		}
        		if route.Dst == nil {
        			return linkIndex
        		}
        		if ones, _ := route.Dst.Mask.Size(); ones == 0 {
        			return linkIndex
        		}
        	}
        	return 0
        }
        EOF
                fi
                # Compare -hiddify-<semver> suffixes so update checks distinguish fork releases sharing a base version
                if [[ -f common/badversion/version.go ]] && ! grep -qF 'forkVersion' common/badversion/version.go; then
                  substituteInPlace common/badversion/version.go \
                    --replace-fail \
                    $'\tPreReleaseVersion    int\n}\n' \
                    $'\tPreReleaseVersion    int\n\t// Value type keeps Version comparable with ==\n\tfork                 forkVersion\n}\n' \
                    --replace-fail \
                    $'\t\tif preReleaseIdentifier < anotherPreReleaseIdentifier {\n\t\t\treturn true\n\t\t} else if preReleaseIdentifier > anotherPreReleaseIdentifier {\n\t\t\treturn false\n\t\t}\n\t}\n\treturn false\n}\n' \
                    $'\t\tif preReleaseIdentifier < anotherPreReleaseIdentifier {\n\t\t\treturn true\n\t\t} else if preReleaseIdentifier > anotherPreReleaseIdentifier {\n\t\t\treturn false\n\t\t}\n\t}\n\tif v.PreReleaseIdentifier == anotherVersion.PreReleaseIdentifier {\n\t\treturn compareForkVersion(v.fork, anotherVersion.fork)\n\t}\n\treturn false\n}\n' \
                    --replace-fail \
                    $'\t} else if strings.HasPrefix(identifier, "alpha") {\n\t\treturn 3\n\t}\n\treturn 0\n' \
                    $'\t} else if strings.HasPrefix(identifier, "alpha") {\n\t\treturn 3\n\t} else if strings.HasPrefix(identifier, "dev") {\n\t\treturn 4\n\t}\n\treturn 0\n' \
                    --replace-fail \
                    'func Parse(versionName string) (version Version) {' \
                    'func parseBaseVersion(versionName string) (version Version) {'
                  cat >> common/badversion/version.go <<'EOF'

        type forkVersion struct {
        	has                  bool
        	major                int
        	minor                int
        	patch                int
        	commit               string
        	preReleaseIdentifier string
        	preReleaseVersion    int
        }

        func (f forkVersion) toVersion() Version {
        	return Version{
        		Major:                f.major,
        		Minor:                f.minor,
        		Patch:                f.patch,
        		Commit:               f.commit,
        		PreReleaseIdentifier: f.preReleaseIdentifier,
        		PreReleaseVersion:    f.preReleaseVersion,
        	}
        }

        func compareForkVersion(left, right forkVersion) bool {
        	if left.has != right.has {
        		return left.has
        	}
        	if !left.has {
        		return false
        	}
        	return left.toVersion().GreaterThan(right.toVersion())
        }

        func Parse(versionName string) Version {
        	versionName = strings.TrimPrefix(versionName, "v")
        	basePart, forkPart, hasFork := strings.Cut(versionName, "-hiddify-")
        	version := parseBaseVersion(basePart)
        	if hasFork && forkPart != "" {
        		fork := parseBaseVersion(forkPart)
        		version.fork = forkVersion{
        			has:                  true,
        			major:                fork.Major,
        			minor:                fork.Minor,
        			patch:                fork.Patch,
        			commit:               fork.Commit,
        			preReleaseIdentifier: fork.PreReleaseIdentifier,
        			preReleaseVersion:    fork.PreReleaseVersion,
        		}
        	}
        	return version
        }
        EOF
                  if [[ -f common/badversion/version_test.go ]] && ! grep -qF 'TestCompareForkVersion' common/badversion/version_test.go; then
                    cat >> common/badversion/version_test.go <<'EOF'

        func TestCompareForkVersion(t *testing.T) {
        	t.Parallel()
        	cases := [][2]string{
        		{"1.15.0-beta.4-hiddify-6.2.1", "1.15.0-beta.4-hiddify-6.2.0"},
        		{"1.15.0-beta.4-hiddify-6.2.1", "1.15.0-beta.4-hiddify-6.2.1-dev.1"},
        		{"1.15.0-beta.4-hiddify-6.2.1-alpha.2", "1.15.0-beta.4-hiddify-6.2.1-dev.1"},
        		{"1.15.0-beta.4-hiddify-6.2.1", "1.15.0-beta.4"},
        		{"1.15.0-beta.5-hiddify-6.0.0", "1.15.0-beta.4-hiddify-6.2.1"},
        	}
        	for _, pair := range cases {
        		newer := Parse(pair[0])
        		older := Parse(pair[1])
        		if !newer.GreaterThan(older) {
        			t.Fatalf("expected %q > %q", pair[0], pair[1])
        		}
        		if older.GreaterThan(newer) || older.GreaterThanOrEqual(newer) {
        			t.Fatalf("expected %q < %q", pair[1], pair[0])
        		}
        	}
        	if Parse("v1.15.0-beta.4-hiddify-6.2.1") != Parse("1.15.0-beta.4-hiddify-6.2.1") {
        		t.Fatal("expected v-prefixed fork version to parse identically")
        	}
        }
        EOF
                  fi
                fi
                localReplaceRegex='^[[:space:]]*(replace[[:space:]]+)?([^[:space:]]+)([[:space:]]+[^[:space:]]+)?[[:space:]]*=>[[:space:]]*\./([^[:space:]]+)'
                while IFS= read -r line; do
                  line="''${line%%//*}"
                  if [[ "$line" =~ $localReplaceRegex ]]; then
                    module="''${BASH_REMATCH[2]}"
                    rel="''${BASH_REMATCH[4]}"
                    mkdir -p "vendor/$(dirname "$module")"
                    rm -rf "vendor/$module"
                    ln -s "$PWD/$rel" "vendor/$module"
                  fi
                done < go.mod
                # Replace sing-netbird's nacl/box zero-peer init probe, which panics under x/crypto v0.62.0
                netbirdDir="vendor/github.com/sagernet/sing-netbird"
                netbirdBox="$netbirdDir/key/box.go"
                if [[ -f "$netbirdBox" ]] && grep -qF 'var lowOrderBoxKey =' "$netbirdBox"; then
                  netbirdSrc="$(realpath "$netbirdDir")"
                  rm -rf "$netbirdDir"
                  cp -rL --no-preserve=mode "$netbirdSrc" "$netbirdDir"
                  substituteInPlace "$netbirdBox" \
                    --replace-fail $'\t"crypto/subtle"\n' "" \
                    --replace-fail \
                    $'\t"golang.org/x/crypto/nacl/box"\n' \
                    $'\t"golang.org/x/crypto/curve25519"\n\t"golang.org/x/crypto/nacl/box"\n\t"golang.org/x/crypto/salsa20/salsa"\n' \
                    --replace-fail \
                    $'var lowOrderBoxKey = func() [Size]byte {\n\tvar shared, zeroPeer, anyPrivate [Size]byte\n\tanyPrivate[0] = 1\n\tbox.Precompute(&shared, &zeroPeer, &anyPrivate)\n\treturn shared\n}()\n\n' \
                    "" \
                    --replace-fail \
                    $'func (k Private) Shared(peer Public) (Shared, error) {\n\tvar shared Shared\n\tbox.Precompute(&shared.key, (*[Size]byte)(&peer), (*[Size]byte)(&k))\n\tif subtle.ConstantTimeCompare(shared.key[:], lowOrderBoxKey[:]) == 1 {\n\t\treturn Shared{}, E.Cause(ErrLowOrderKey, "derive shared key with ", peer)\n\t}\n\treturn shared, nil\n}' \
                    $'func (k Private) Shared(peer Public) (Shared, error) {\n\tsecret, err := curve25519.X25519(k[:], peer[:])\n\tif err != nil {\n\t\treturn Shared{}, E.Cause(ErrLowOrderKey, "derive shared key with ", peer)\n\t}\n\tvar shared Shared\n\tsalsa.HSalsa20(&shared.key, &[16]byte{}, (*[Size]byte)(secret), &salsa.Sigma)\n\treturn shared, nil\n}'
                  netbirdKeyTest="$netbirdDir/key/key_test.go"
                  if [[ -f "$netbirdKeyTest" ]] && grep -qF 'attacker := key.NewPrivate()' "$netbirdKeyTest"; then
                    substituteInPlace "$netbirdKeyTest" \
                      --replace-fail $'\t"crypto/rand"\n' "" \
                      --replace-fail $'\tattacker := key.NewPrivate()\n' "" \
                      --replace-fail \
                      $'\t\t\tvar forgedNonce [key.NonceSize]byte\n\t\t\trand.Read(forgedNonce[:])\n\t\t\tforged := box.Seal(forgedNonce[:], plaintext, &forgedNonce, (*[32]byte)(&badPeer), (*[32]byte)(&attacker))\n\n\t\t\tif _, err = alice.Decrypt(badPeer, forged); !errors.Is(err, key.ErrLowOrderKey) {' \
                      $'\t\t\tif _, err = alice.Decrypt(badPeer, ciphertext); !errors.Is(err, key.ErrLowOrderKey) {' \
                      --replace-fail \
                      'if _, err = cache.Decrypt(badPeer, forged); !errors.Is(err, key.ErrLowOrderKey) {' \
                      'if _, err = cache.Decrypt(badPeer, ciphertext); !errors.Is(err, key.ErrLowOrderKey) {'
                  fi
                fi
      '';

      doCheck = true;
      # subPackages narrows goCheckHook to ./cmd/sing-box; run patched package unit tests explicitly
      postCheck = ''
        buildGoDir test ./common/badversion
        if [[ -d protocol/redirect ]]; then
          buildGoDir test ./protocol/redirect
        fi
      '';

      postInstall =
        (
          if isStatic
          then ''
            # buildPackages.go patches stdlib time/mime/net with build-platform store paths; scrubbing them preserves /usr and /etc or built-in fallbacks
            remove-references-to \
              -t ${buildPackages.tzdata} \
              -t ${buildPackages.mailcap} \
              -t ${buildPackages.iana-etc} \
              $out/bin/sing-box
          ''
          else ''
            installShellCompletion release/completions/sing-box.{bash,fish,zsh}

            substituteInPlace release/config/sing-box{,@}.service \
              --replace-fail "/usr/bin/sing-box" "$out/bin/sing-box" \
              --replace-fail "/bin/kill" "${coreutils}/bin/kill"
            install -Dm444 -t "$out/lib/systemd/system/" release/config/sing-box{,@}.service

            install -Dm444 release/config/sing-box-split-dns.xml $out/share/dbus-1/system.d/sing-box-split-dns.conf
          ''
        )
        + ''
          install -Dm644 LICENSE README.md -t $out/share/doc/${pname}
        '';

      doInstallCheck = true;
      installCheckPhase =
        ''
          runHook preInstallCheck

          singBoxVersion="$($out/bin/sing-box version)"
          echo "$singBoxVersion"

          echo "$singBoxVersion" | grep -F 'sing-box version ${source.version}'
          echo "$singBoxVersion" | grep -F 'with_naive_outbound'
          echo "$singBoxVersion" | grep -F 'CGO: enabled'
        ''
        + lib.optionalString isMusl ''
          echo "$singBoxVersion" | grep -F 'with_musl'
        ''
        + ''
          $out/bin/sing-box --help >/dev/null

          test -f $out/share/doc/${pname}/LICENSE
          test -f $out/share/doc/${pname}/README.md

          runHook postInstallCheck
        '';

      meta = {
        description = "Hiddify fork of the universal proxy platform sing-box";
        homepage = "https://github.com/hiddify/hiddify-sing-box";
        changelog = "https://github.com/hiddify/hiddify-sing-box/commits/${source.rev}";
        license = lib.licenses.gpl3Plus;
        mainProgram = "sing-box";
        maintainers = [
          {
            name = "mzwing";
          }
        ];
        platforms =
          if isStatic
          then [
            "x86_64-linux"
            "aarch64-linux"
          ]
          else [
            "x86_64-linux"
            "aarch64-linux"
            "aarch64-darwin"
          ];
      };
    }
    // lib.optionalAttrs isStatic {
      allowedReferences = [];
    }
  )
