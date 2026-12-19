#!/bin/sh
set -e
systemctl disable --now iis-honeypot || true
