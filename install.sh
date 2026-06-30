#!/bin/bash
# Iran Bridge VPS Setup — Installer
# Installs the bridge-setup CLI tool

set -e

BINARY="/usr/local/bin/bridge-setup"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "╔══════════════════════════════════════════════════════════╗"
echo "║         Iran Bridge VPS Setup — Installer                ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo ""

# Check root
if [ "$EUID" -ne 0 ]; then
    echo "Error: Please run as root (sudo ./install.sh)"
    exit 1
fi

# Check OS
if ! grep -qi "ubuntu\|debian" /etc/os-release 2>/dev/null; then
    echo "Warning: This tool is designed for Ubuntu/Debian. Proceed with caution."
fi

# Install dependencies
echo "Installing dependencies..."
apt-get update -qq
apt-get install -y -qq curl jq openssl netfilter-persistent 2>/dev/null || true

# Install the binary
echo "Installing bridge-setup..."
cp "$SCRIPT_DIR/bridge-setup" "$BINARY"
chmod +x "$BINARY"

echo ""
echo "✓ Installation complete!"
echo ""
echo "Usage:"
echo "  bridge-setup init          # Interactive setup wizard"
echo "  bridge-setup status        # Check all services"
echo "  bridge-setup list          # List configured proxies"
echo "  bridge-setup add-vless     # Add a new VLESS tunnel"
echo "  bridge-setup add-mtproto   # Add MTProto proxy"
echo "  bridge-setup remove        # Remove a proxy"
echo "  bridge-setup fix           # Diagnose and fix issues"
echo ""
echo "Run 'bridge-setup init' to start the setup wizard."
