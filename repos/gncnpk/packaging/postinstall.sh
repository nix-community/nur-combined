#!/bin/sh
set -e
touch /var/log/iis-honeypot.log /var/log/iis-honeypot-exploits.log || true
chmod 640 /var/log/iis-honeypot.log /var/log/iis-honeypot-exploits.log || true
chmod 600 /etc/iis-honeypot.conf || true
systemctl daemon-reload || true
echo "iis-honeypot installed. Edit /etc/iis-honeypot.conf, then:"
echo "  systemctl enable --now iis-honeypot"
