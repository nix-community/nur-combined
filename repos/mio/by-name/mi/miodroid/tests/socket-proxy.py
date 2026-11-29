"""Exercise the real socket transport: SCM_RIGHTS, half-close EOF, transient upstream errors, and Venus proxy."""
import array
import importlib.util
import os
import socket
import sys
import tempfile
import types

spec = importlib.util.spec_from_file_location("socket_proxy", sys.argv[1])
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def receive_fds(connection, expected, expected_count, expected_device):
    data, ancillary, flags, _ = connection.recvmsg(1024, socket.CMSG_SPACE(expected_count * 4))
    assert data == expected and not (flags & socket.MSG_CTRUNC)
    descriptors = array.array("i")
    for level, kind, value in ancillary:
        if level == socket.SOL_SOCKET and kind == socket.SCM_RIGHTS:
            descriptors.frombytes(value)
    try:
        assert len(descriptors) == expected_count
        for d in descriptors:
            assert os.fstat(d).st_rdev == expected_device
    finally:
        for descriptor in descriptors:
            os.close(descriptor)


with tempfile.TemporaryDirectory() as directory:
    # 1. Bidirectional data + multi-FD SCM_RIGHTS + half-close reply preservation (M2)
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.settimeout(5)
    server.bind(directory + "/original")
    os.chmod(directory + "/original", 0o600)
    server.listen()
    proxy = module.Proxy(directory + "/original", directory + "/proxy")
    client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    client.settimeout(5)
    client.connect(directory + "/proxy")
    upstream, _ = server.accept()
    upstream.settimeout(5)
    fd1 = os.open("/dev/null", os.O_RDONLY)
    fd2 = os.open("/dev/null", os.O_RDONLY)
    try:
        ancillary = [(socket.SOL_SOCKET, socket.SCM_RIGHTS, array.array("i", [fd1, fd2]))]
        client.sendmsg([b"Wayland+Venus fds"], ancillary)
        receive_fds(upstream, b"Wayland+Venus fds", 2, os.fstat(fd1).st_rdev)
        upstream.sendmsg([b"PulseAudio+sync_file"], ancillary)
        receive_fds(client, b"PulseAudio+sync_file", 2, os.fstat(fd1).st_rdev)
        assert os.stat(directory + "/original").st_mode & 0o777 == 0o600

        # Half-close: client shuts down write side; upstream sees EOF and STILL sends a final reply!
        client.shutdown(socket.SHUT_WR)
        assert upstream.recv(1) == b""
        upstream.sendall(b"final-half-close-reply")
        assert client.recv(64) == b"final-half-close-reply"
        upstream.shutdown(socket.SHUT_WR)
        assert client.recv(1) == b""
    finally:
        os.close(fd1)
        os.close(fd2)
        client.close()
        upstream.close()

    # 2. Transient upstream failure must NOT kill accept loop or close live connections (M2)
    live_client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    live_client.settimeout(5)
    live_client.connect(directory + "/proxy")
    live_upstream, _ = server.accept()
    live_upstream.settimeout(5)
    try:
        # Remove upstream socket temporarily so the next connect() fails inside Proxy.accept()
        server.close()
        os.unlink(directory + "/original")

        failed_client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        failed_client.settimeout(5)
        failed_client.connect(directory + "/proxy")
        assert failed_client.recv(1) == b""
        failed_client.close()

        # Existing live connection MUST still carry traffic!
        live_client.sendall(b"still-alive")
        assert live_upstream.recv(64) == b"still-alive"

        # Bring upstream server back at the same path: Proxy.accept() must still be alive!
        server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        server.settimeout(5)
        server.bind(directory + "/original")
        os.chmod(directory + "/original", 0o600)
        server.listen()

        recovered_client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        recovered_client.settimeout(5)
        recovered_client.connect(directory + "/proxy")
        recovered_upstream, _ = server.accept()
        recovered_upstream.settimeout(5)
        recovered_client.sendall(b"recovered")
        assert recovered_upstream.recv(64) == b"recovered"
        recovered_client.close()
        recovered_upstream.close()
    finally:
        live_client.close()
        live_upstream.close()
        proxy.close()
        server.close()

    # 3. Rootless Venus socket proxy setup via socket_proxy.start() (N8)
    wayland_srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    wayland_srv.bind(directory + "/wayland-0")
    wayland_srv.listen()
    venus_srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    venus_srv.bind(directory + "/host-venus.sock")
    os.chmod(directory + "/host-venus.sock", 0o600)
    venus_srv.listen()
    args = types.SimpleNamespace()
    session = {
        "xdg_runtime_dir": directory,
        "wayland_display": "wayland-0",
        "pulse_runtime_path": directory + "/no-pulse",
        "venus_host_socket": directory + "/host-venus.sock",
    }
    module.start(args, session)
    try:
        assert "venus_runtime_dir" in session
        proxied_venus = os.path.join(session["venus_runtime_dir"], "host-venus.sock")
        assert os.stat(proxied_venus).st_mode & 0o777 == 0o666
        vc = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        vc.settimeout(5)
        vc.connect(proxied_venus)
        vu, _ = venus_srv.accept()
        vu.settimeout(5)
        vc.sendall(b"venus-wire")
        assert vu.recv(32) == b"venus-wire"
        vc.close()
        vu.close()
    finally:
        module.stop(args)
        wayland_srv.close()
        venus_srv.close()

print("Desktop & Venus socket data, multi-FD SCM_RIGHTS, half-close, and error recovery passed")
