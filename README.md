# 🇮🇷 Iran Bridge VPS Setup

Automated CLI tool for setting up a **Bridge VPS** that relays internet traffic from Iran through a **Main VPS** to a clean exit server.

## Why?

Iranian ISPs block direct connections to most foreign VPS IPs. This tool sets up a relay:

```
[Iranian Phone] → [Bridge VPS, Iran] → [Main VPS, Europe] → [Exit Server] → Internet
                     (unblocked IP)       (blocked IP)         (clean IP)
```

The Bridge VPS is on **Arvan Cloud** (Iranian provider, unblocked IP). It forwards traffic via iptables DNAT to the Main VPS, which tunnels it out via KCP to a clean exit server.

## What It Sets Up

| Component | Where | Purpose |
|-----------|-------|---------|
| **VLESS + WebSocket** | Bridge VPS | Proxy protocol with TLS (looks like normal HTTPS) |
| **Caddy** | Bridge VPS | Auto-HTTPS with Let's Encrypt + WebSocket reverse proxy |
| **xray** | Bridge VPS | VLESS proxy server |
| **iptables DNAT** | Bridge VPS | Blind port forwarding to Main VPS |
| **MTProto** | Main VPS (your side) | Telegram-specific proxy |

## Quick Start

### Prerequisites

- **Main VPS** (OVH/Hetzner in Europe) with:
  - paqet KCP tunnels running
  - haproxy on port 1111 (SOCKS5 load balancer)
  - MTProto proxy on port 18888 (optional)
- **Bridge VPS** (Arvan Cloud in Iran) — fresh Ubuntu 22/24
- **Domain** managed through Cloudflare (free plan works)

### Install

```bash
# On the Bridge VPS:
git clone https://github.com/YOUR_USERNAME/iran-bridge-setup.git
cd iran-bridge-setup
sudo ./install.sh
```

### Setup

```bash
# Run the interactive wizard:
sudo bridge-setup init
```

The wizard will:
1. Ask for your Main VPS IP
2. Ask which ports to forward
3. Ask for your domain
4. Guide you through Cloudflare DNS setup
5. Install xray, Caddy, and dependencies
6. Configure iptables DNAT rules
7. Set up VLESS+WebSocket proxy
8. Auto-obtain Let's Encrypt TLS certificate
9. Print all client configs and links

### Other Commands
```bash
bridge-setup show          # Full management view with all links and configs
bridge-setup init          # Interactive setup wizard
bridge-setup status        # Check all services
bridge-setup list          # List configured proxies with links
bridge-setup add-vless     # Add another VLESS tunnel (e.g., Canada)
bridge-setup add-mtproto   # Add another MTProto proxy
bridge-setup remove        # Remove a proxy
bridge-setup fix           # Diagnose and fix common issues
```

## Cloudflare DNS Setup

**This is critical — get this wrong and nothing works from Iran.**

| Record | Type | Content | Proxy |
|--------|------|---------|-------|
| `@` | A | Your Main VPS IP | 🟠 Orange (proxied) |
| `vpn` | A | Your Bridge VPS IP | ⚪ Grey (DNS only) |

### Why grey cloud for vpn subdomain?

Cloudflare's IP ranges are **blocked from Iran**. If the vpn subdomain is orange cloud, Iranian clients resolve to Cloudflare IPs and can't connect.

With grey cloud, `vpn.yourdomain.com` resolves directly to your Bridge VPS IP (Arvan Cloud, unblocked).

### SSL/TLS Mode

Set to **Flexible** in Cloudflare → SSL/TLS → Overview.

- **Flexible** = Cloudflare handles TLS with browser, sends HTTP to Bridge:80 ✅
- **Full** = Cloudflare sends HTTPS to Bridge, but Bridge doesn't have TLS on port 80 ❌

## Client Configuration

### VLESS (v2rayNG / Nekobox / Hiddify)

| Field | Value |
|-------|-------|
| Address | **Your Bridge VPS IP** (NOT the domain!) |
| Port | 443 |
| Protocol | VLESS |
| UUID | (from setup) |
| Network | ws |
| WS Path | (from setup) |
| Security | tls |
| SNI | vpn.yourdomain.com |
| Fingerprint | chrome |

**Important:** Use the Bridge VPS IP as the address, NOT the domain name. The domain resolves to blocked Cloudflare IPs.

### MTProto (Telegram)

Get links from the Main VPS:
```bash
ssh root@YOUR_MAIN_VPS 'journalctl -u mtproto-proxy --no-pager | grep "tg://proxy"'
```

Replace the exit IP in the link with your Bridge VPS IP.

## Architecture Deep Dive

### Traffic Flow

```
Phone (Iran)
  │
  ▼ TLS + WebSocket
Bridge VPS (Arvan Cloud, Iran)
  │ Caddy terminates TLS
  │ xray handles VLESS
  │
  ▼ SOCKS5 over TCP
Main VPS (OVH, Europe)
  │ haproxy load-balances
  │ paqet creates KCP tunnel
  │
  ▼ KCP (UDP, encrypted)
Exit Server (London/Canada)
  │
  ▼
Internet
```

### Why Two VPSes?

- Main VPS IP is blocked by Iranian ISPs
- Bridge VPS (Arvan Cloud) has an unblocked Iranian IP
- Bridge acts as a blind relay — it doesn't know what traffic it's forwarding
- Main VPS runs the actual proxy software

### Why Caddy Instead of Nginx?

Nginx **cannot properly proxy WebSocket connections** for VLESS. It returns 404 or 400 errors. Caddy handles WebSocket reverse proxying correctly out of the box.

Additionally, Caddy auto-provisions real Let's Encrypt TLS certificates. No self-signed certs, no `allowInsecure`, no `pinnedPeerCertSha256` needed.

### Why Not Reality?

xray 26.3.27 has issues with the Reality protocol. The handshake fails consistently. VLESS+WebSocket+TLS via Caddy is more reliable and uses a real certificate.

### Why Not Cloudflare CDN?

Cloudflare IPs are blocked from Iran. Direct connection to the Bridge VPS IP is required.

## Troubleshooting

### "No internet" from VLESS

```bash
bridge-setup status   # Check all services
bridge-setup fix      # Auto-fix common issues
```

Common causes:
1. Client using domain instead of IP (Cloudflare blocked)
2. Cloudflare SSL mode set to Full instead of Flexible
3. Caddy not running or cert failed
4. xray not running

### "Telegram doesn't support this proxy"

Wrong secret format. Get the correct link from Main VPS logs:
```bash
ssh root@MAIN_VPS 'journalctl -u mtproto-proxy --no-pager | grep "tg://proxy"'
```

### Port forwarding not working

```bash
bridge-setup fix      # Re-adds missing DNAT rules
```

## File Locations

| File | Purpose |
|------|---------|
| `/etc/bridge-setup/config.json` | Tool configuration |
| `/usr/local/etc/xray/config.json` | xray configuration |
| `/etc/caddy/Caddyfile` | Caddy configuration |
| `/etc/systemd/system/caddy.service` | Caddy systemd service |
| `/etc/systemd/system/xray.service` | xray systemd service |

## Security Notes

- The Bridge VPS is a relay — it doesn't store user data
- TLS is terminated on the Bridge (real Let's Encrypt cert)
- KCP tunnels are encrypted end-to-end
- iptables rules are stateless forwarding (no logging)
- The tool saves config in `/etc/bridge-setup/` — secure this directory

## License

MIT License — see [LICENSE](LICENSE) file.

## Contributing

Pull requests welcome! Please test on a real Bridge VPS before submitting.

## Acknowledgments

- [xray](https://github.com/XTLS/Xray-core) — VLESS proxy
- [Caddy](https://caddyserver.com/) — automatic HTTPS
- [paqet](https://github.com/paqet/paqet) — KCP tunnel
- [mtprotoproxy](https://github.com/alexbers/mtprotoproxy) — MTProto proxy
