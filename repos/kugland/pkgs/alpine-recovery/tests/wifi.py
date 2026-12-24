import hashlib
import os
import re

from vm import VM

# mac80211_hwsim makes two radios. One is the access point, in a network
# namespace of its own, so that packets go over the air. The other is for wifi-up.
vm = VM(os.environ["IMAGE"], netdev=False)
vm.boot()

# No card at all.
status, out = vm.run_status("wifi-up")
assert status == 1 and "no working Wi-Fi card" in out, out

vm.run("modprobe mac80211_hwsim radios=2")
vm.run("unshare -n sleep 100000 >/dev/null 2>&1 & echo $! > /run/ap.pid; sleep 1")
vm.run("iw phy $(cat /sys/class/net/wlan1/phy80211/name) set netns $(cat /run/ap.pid)")
AP = "nsenter -n -t $(cat /run/ap.pid)"
vm.run(f"{AP} ip addr add 10.9.0.1/24 dev wlan1")
vm.run(
    f"{AP} dnsmasq -C /dev/null --port=0 --user=root --interface=wlan1 --bind-dynamic"
    " --dhcp-range=10.9.0.50,10.9.0.60,255.255.255.0 --dhcp-leasefile=/run/leases --pid-file=/run/dnsmasq.pid"
)


def access_point(ssid, network):
    """Start an access point, instead of the last one."""
    vm.run("[ ! -e /run/ap-wpa.pid ] || kill $(cat /run/ap-wpa.pid); sleep 1")
    lines = [f"ssid={ssid.encode().hex()}", "mode=2", "frequency=2412", *network]
    vm.run("echo 'network={' > /run/ap.conf")
    for line in lines:
        quoted = line.replace("'", "'\\''")
        vm.run(f"printf '%s\\n' '{quoted}' >> /run/ap.conf")
    vm.run("echo '}' >> /run/ap.conf")
    vm.run(f"{AP} wpa_supplicant -B -P /run/ap-wpa.pid -i wlan1 -c /run/ap.conf")
    # It scans before it starts to send.
    vm.run(f"for i in $(seq 40); do {AP} iw dev wlan1 info | grep -q 'type AP' && exit; sleep 0.5; done; exit 1")
    vm.run(f"{AP} ip addr replace 10.9.0.1/24 dev wlan1")


def answer(*lines):
    return "printf '%s\\n' " + " ".join("'" + line.replace("'", "'\\''") + "'" for line in lines)


def connected():
    assert "10.9.0." in vm.run("ip -4 addr show dev wlan0")
    vm.run("ping -c 1 -W 5 10.9.0.1")
    # The password is only in RAM, and only for root.
    assert vm.run("stat -c %a /run/wifi-up").strip() == "700"


WPA2 = ["key_mgmt=WPA-PSK", "proto=RSN", "pairwise=CCMP"]

# Characters that need care in the list, the shell and the configuration file.
ssid, password = 'Caf\u00e9a "5" \\ it\'s', 'pa"ss #1 \\n $x\''
key = hashlib.pbkdf2_hmac("sha1", password.encode(), ssid.encode(), 4096, 32).hex()
access_point(ssid, [*WPA2, f"psk={key}"])
status, out = vm.run_status(answer("1", "not the password") + " | wifi-up", 90)
assert status == 1 and "wrong password" in out, out
out = vm.run(answer("1", password) + " | wifi-up", 90)
assert re.search(r"1 +\d+% +WPA +Caf", out), out
assert password not in out
connected()
# Running it again is harmless, and a network can be named.
vm.run(answer(password) + " | wifi-up '" + ssid.replace("'", "'\\''") + "'", 90)
connected()

# net-up is for the wire, and leaves the connection alone.
status, out = vm.run_status("net-up")
assert status == 1 and "no wired connection" in out and "wifi-up" in out, out
connected()

# WPA3, where passwords may be short.
access_point("three", ["key_mgmt=SAE", "proto=RSN", "pairwise=CCMP", "ieee80211w=2", 'sae_password="short"'])
status, out = vm.run_status(answer("wrong") + " | wifi-up three", 90)
assert status == 1 and "wrong password" in out, out
vm.run(answer("short") + " | wifi-up three", 90)
connected()

access_point("open", ["key_mgmt=NONE"])
vm.run("wifi-up open </dev/null", 90)
connected()

# Hidden: not in the list, but it can be typed.
access_point("hidden", [*WPA2, 'psk="long enough"', "ignore_broadcast_ssid=1"])
vm.run(answer("hidden", "long enough") + " | wifi-up", 90)
connected()
vm.stop()
