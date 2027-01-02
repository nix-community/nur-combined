// vim: set shiftwidth=2 :
use errors;
use errors::ext;
use io;
use log;
use path;
use resources;
use restrict::ns;
use rt;

export fn restrict(what: *resources::resources) void = {
  // map the user-requested networking into internal mechanisms:
  let (any_net, do_set_lo_up, pasta_net): (bool, bool, (void | resources::net_subset))
    = match (what.net)
  {
    case resources::net_none =>
      yield (false, false, void);
    case resources::net_private_lo =>
      yield (false, true, void);
    case let subset: resources::net_subset =>
      yield (true, false, subset);
    case resources::net_all =>
      yield (true, false, void);
  };

  // map the user-requested dbus settings into internal mechanisms:
  // also, obtain a handle to the bus *before* entering the outer sandbox,
  // so that we can proxy it into the main sandbox.
  let dbus_proxy: (void | dbus_details) = match (what.dbus) {
    case let res: resources::dbus_subset => yield match (get_dbus_session_path()) {
      case let session: path::buffer =>
        // one can't `open` a unix socket, so instead open its parent and later
        // on i can refer to it by path relative to that parent
        let session_parent = path::parent(&session)!;
        log::printfln("[restrict] attempting to open parent(DBUS_SESSION_BUS_ADDRESS={})={}", path::string(&session), session_parent);
        yield match (rt::open(session_parent, rt::O_RDONLY | rt::O_CLOEXEC, 0o400)) {
          case let outer_fd: int => yield dbus_details {
            outer_parent_fd = outer_fd,
            session_path = session,
            resources = res,
          };
          case let err: rt::errno =>
            errors::ext::swallow("[restrict] open($DBUS_SESSION_BUS_ADDRESS={})", err, path::string(&session));
            yield void;
        };
      case let e: path::error =>
        errors::ext::swallow("[restrict] dbus requested, but failed to parse dbus session path", e);
        yield void;
    };
    case void => yield void;
  };

  // sandbox the entire process early, now, before any forking/exec'ing.
  // PID unshares are costly (requires an entire extra long-running supervisor process),
  // so prefer to do that only once, as needed, instead of additionally at the top layer.
  // in turn, this means we have to bind all of `/proc`, both to access
  // `/proc/self` and the proc entries of children (required by e.g. pasta)
  //
  // TODO(2026-12-31): ALSO DROP CAPABILITIES HERE.
  //   if running as root we *likely* have raised capabilities, and that causes
  //   some surprises, mostly in terms of re-entrancy.
  //   - `write("/proc/self/uid_map", "0 0 1")` from the child namespace only
  //     succeeds if CAP_SETFCAP is effective in the parent. hence, `sudo
  //     bunpen` succeeds as `sudo bunpen bunpen` fails (the first `bunpen` has
  //     CAP_SETFCAP, the second `bunpen` doesn't).
  //   - similar re-entrancy likely affects exec'd helpers like `pasta`.
  let outer_pid = true;
  // let outer_pid = what.pid;
  let outer_paths: []path::buffer = [];
  for (let p .. what.paths)
    append(outer_paths, p)!;
  if (outer_pid)
    append(outer_paths, path::init("/proc")!)!;
  let outer_ns_resources = ns::ns_resources {
    paths = outer_paths,
    ipc = what.ipc,
    net = any_net,
    pid = outer_pid,
    try_users = what.try_users,
    uts = what.uts,
  };
  ns::namespace_restrict(&outer_ns_resources);

  match (pasta_net) {
    case void => void;
    case let subset: resources::net_subset =>
      pasta_restrict(subset);
  };

  match (dbus_proxy) {
    case void => void;
    case let details: dbus_details =>

      let st_buf = rt::st { ... };
      match (rt::stat(path::string(&details.session_path), &st_buf)) {
        case void =>
          // the user asked for fs access to the dbus bus,
          // but also asked to proxy it.
          // if we attempted to do that here, it would actually kill the outer,
          // unsandboxed dbus, so don't!
          log::println("[restrict] dbus session bus already exists in sandbox: not proxying");
        case rt::errno =>
          dbus_restrict(details.resources, details.outer_parent_fd, &details.session_path);
          // the bus at this path is now proxied, so grant access to the user.
          // safe to unwrap parent because we only allow absolute bus paths.
          // N.B.: we would ideally grant **just** the proxy's child-side socket
          // rather than the entire directory. that does work in the majority of
          // cases, however it fails in edge cases involving nested proxies:
          // 1. bunpen1 opens /run/user/colin/dbus as fd11 then restricts mounts.
          // 2. bunpen1 launches xdg-dbus-proxy1, pointed at /proc/self/fd11/bus.
          // 3. xdg-dbus-proxy1 creates a socket at /run/user/colin/dbus/bus.
          // 4. bunpen1 binds /run/user/colin/dbus/bus into the application.
          // 5. bunpen1 execs into the application (bunpen2).
          // 6. bunpen2 starts its own xdg-dbus-proxy2 in the same manner,
          //    with the proxy's upstream as /proc/self/fd12/bus.
          // 7. bunpen2 binds /run/user/colin/dbus/bus to the app, execs.
          // 8. the application messages /run/user/colin/dbus/bus.
          //    1. xdg-dbus-proxy2 receives the message, tries to open a
          //       connection to /proc/self/fd12/bus.
          //    2. that's a lookup on /proc/self/fd12, for dentry 'bus'.
          //       linux considers the liveness of the various mounts as such:
          //       - step 5: /run/user/colin/dbus is some uninteresting dir.
          //                 /run/user/colin/dbus/bus is a mountpoint, which
          //                 refers to xdg-dbus-proxy1's downstream.
          //       - step 6: xdg-dbus-proxy2 retains a ref to /proc/self/fd12.
          //                 that's just some uninteresting dir; it does not
          //                 imply a ref to xdg-dbus-proxy1's downstream.
          //       - step 7: the application execs with a ref to
          //                 /run/user/colin/dbus/bus; xdg-dbus-proxy2's
          //                 downstream.
          //       by this point, nothing has a ref to xdg-dbus-proxy1's
          //       downstream, i.e. its /run/user/colin/dbus/bus.
          //       in fact, nothing holds a ref to anything in the mount
          //       namespace to which xdg-dbus-proxy1's downstream belongs,
          //       so Linux is free to reap that mount namespace, and the bind
          //       mount which linked /run/user/colin/dbus/bus to
          //       /proc/self/fd12/bus is destroyed.
          //       so, /proc/self/fd12/bus is just a entry with nothing mounted
          //       to it. xdg-dbus-proxy2 has no way to reach xdg-dbus-proxy1.
          //
          // the solution is to make sure steps 1 and 4 match:
          // if the xdg-dbus-proxy retains a ref to its upstream
          // /run/user/colin/dbus, then we have to make sure the application's
          // /run/user/colin/dbus path represents a ref onto that
          // xdg-dbus-proxy downstream.
          append(what.paths, path::init(path::parent(&details.session_path)!)!)!;
          // append(what.paths, details.session_path)!;
      };
  };

  // sandbox the user process
  let user_ns_resources = ns::ns_resources {
    paths = what.paths,
    ipc = what.ipc,
    net = any_net,
    pid = what.pid,
    try_users = what.try_users,
    uts = what.uts,
  };
  ns::namespace_restrict(&user_ns_resources);
  if (do_set_lo_up) {
    errors::ext::swallow("[restrict] ip link set lo up", set_lo_up());
  };
  capability_restrict(what.caps);
};

type dbus_details = struct {
  outer_parent_fd: io::file,
  session_path: path::buffer,
  resources: resources::dbus_subset,
};
