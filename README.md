# 🇮🇷 Iran Bridge VPS Setup

Automated CLI tool for setting up an internet bypass relay for Iran.

## Architecture

```
[Iranian Phone]
      │
      ▼  (connects to unblocked Iranian IP)
[Bridge VPS — inside Iran, unblocked IP]
      │  (forwards traffic via iptables DNAT)
      ▼
[Relay Server — outside Iran, blocked/targeted IP]
      │  (tunnels traffic via encrypted KCP)
      ▼
[Exit Server — clean IP]
      │
      ▼
[Internet — uncensored]
```

### What each server does

| Server | Location | Role |
|--------|----------|------|
| **Bridge VPS** | Inside Iran (Arvan Cloud) | Unblocked IP. Iranian phones connect here. Runs Caddy (TLS) + xray (VLESS). Blind-forwards other ports to Relay Server. |
| **Relay Server** | Outside Iran (OVH, Hetzner, etc.) | Blocked/targeted IP — cannot be reached directly from Iran. Runs the actual proxy software (MTProto, haproxy, paqet). Tunnels traffic out via KCP. |
| **Exit Server** | Anywhere (London, Canada, etc.) | Clean IP. Receives KCP tunnel from Relay Server and forwards to the internet. |

### Why this works

- Iranian ISPs block direct connections to foreign VPS IPs (like the Relay Server)
- The Bridge VPS has an Iranian IP (Arvan Cloud) that is NOT blocked
- Phones connect to the Bridge VPS, which relays to the Relay Server
- The Relay Server tunnels traffic through encrypted KCP to a clean Exit Server
- To ISPs, it looks like normal traffic between two Iranian servers

---

## Prerequisites

### 1. Relay Server (outside Iran)

You need a VPS outside Iran (e.g., OVH, Hetzner, DigitalOcean) with:
- Ubuntu 22/24
- paqet KCP tunnels configured and running
- haproxy on port 1111 (SOCKS5 load balancer)
- MTProto proxy on port 18888 (optional, for Telegram)
- Ports 1111, 3333, 18888+ accessible from the Bridge VPS

### 2. Bridge VPS (inside Iran)

You need a VPS inside Iran (e.g., Arvan Cloud) with:
- Ubuntu 22/24
- Fresh install (this tool configures everything)
- Ports 80, 443, and any proxy ports accessible

### 3. Domain

- Any domain managed through Cloudflare (free plan works)
- You'll create a subdomain (e.g., `vpn.example.com`) for the VLESS proxy

---

## Setup — Two Parts

This setup has TWO parts because you're configuring TWO different servers.

### Part 1: Relay Server Setup (manual)

The Relay Server needs to be set up manually BEFORE running this tool. This tool only configures the Bridge VPS.

On your Relay Server, you need:

```bash
# 1. Install paqet (KCP tunnel client)
mkdir -p /root/paqet
cd /root/paqet
wget https://github.com/paqet/paqet/releases/latest/download/paqet_linux_amd64
chmod +x paqet_linux_amd64

# 2. Configure paqet tunnels
# London tunnel config at /opt/paqctl/config-london.yaml
# Canada tunnel config at /opt/paqctl/config.yaml
# (See full guide for config format)

# 3. Start paqet tunnels
screen -dmS paqet-london ./paqet_linux_amd64 run -c /opt/paqctl/config-london.yaml
screen -dmS paqet-canada ./paqet_linux_amd64 run -c /opt/paqctl/config.yaml

# 4. Install and configure haproxy
apt install -y haproxy
# Configure haproxy to load-balance SOCKS5 on port 1111
# across paqet backends (ports 41230, 41231, 41232)

# 5. Install MTProto proxy (optional, for Telegram)
# See full guide for proxychains + mtprotoproxy setup

# 6. Verify everything works
curl -x socks5h://127.0.0.1:1111 -s https://ifconfig.me
# Should return your Exit Server IP
```

**Full Relay Server guide:** See [docs/relay-server-setup.md](docs/relay-server-setup.md) (coming soon)

### Part 2: Bridge VPS Setup (automated)

This tool automates the Bridge VPS configuration.

```bash
# SSH to your Bridge VPS (inside Iran)
ssh root@YOUR_BRIDGE_VPS_IP

# Clone this repo
git clone https://github.com/alghanab/iran-bridge-setup.git
cd iran-bridge-setup

# Install the tool
sudo ./install.sh

# Run the interactive wizard
sudo bridge-setup init
```

The wizard will ask you for:
1. **Relay Server IP** — the blocked/targeted VPS outside Iran
2. **Ports to forward** — which ports on the Relay Server need to be reachable
3. **Domain** — your subdomain for the VLESS proxy (e.g., `vpn.example.com`)
4. **Cloudflare DNS** — guided setup for DNS records

Then it automatically:
- Enables IP forwarding
- Installs xray and Caddy
- Configures iptables DNAT rules (Bridge → Relay Server)
- Sets up VLESS+WebSocket proxy
- Obtains Let's Encrypt TLS certificate
- Prints all client configs and Telegram links

---

## After Setup

### Management Commands

```bash
bridge-setup show          # Full panel: all tunnels, links, configs
bridge-setup status        # Health check all services
bridge-setup list          # List configured proxies
bridge-setup add-vless     # Add another VLESS tunnel (e.g., Canada)
bridge-setup add-mtproto   # Add MTProto proxy (prints Relay Server commands)
bridge-setup remove        # Remove a proxy
bridge-setup fix           # Auto-diagnose and repair issues
```

### The `show` command displays:

- All VLESS proxy configs with ready-to-use v2rayNG links
- All MTProto proxy links (Classic + TLS) for Telegram
- Service status, port forwarding, DNS settings
- Management commands reference

---

## Cloudflare DNS Setup

**This is critical — get this wrong and nothing works from Iran.**

| Record | Type | Content | Proxy |
|--------|------|---------|-------|
| `vpn` | A | Bridge VPS IP | ⚪ **Grey cloud (DNS only)** |
| `@` | A | Relay Server IP | 🟠 Orange cloud (proxied) |

### Why grey cloud for vpn subdomain?

Cloudflare IP ranges are **blocked from Iran**. If the vpn subdomain is orange cloud, Iranian clients resolve to Cloudflare IPs and can't connect.

With grey cloud, `vpn.yourdomain.com` resolves directly to your Bridge VPS IP (Arvan Cloud, unblocked).

### SSL/TLS Mode

Set to **Flexible** in Cloudflare → SSL/TLS → Overview.

- **Flexible** = Cloudflare handles TLS with browser, sends HTTP to Bridge:80 ✅
- **Full** = Cloudflare sends HTTPS to Bridge, but Bridge doesn't have TLS on port 80 ❌

---

## Client Configuration

### VLESS (v2rayNG / Nekobox / Hiddify)

| Field | Value |
|-------|-------|
| Address | **Bridge VPS IP** (NOT the domain!) |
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

Run `bridge-setup show` to see ready-to-use Telegram links, or get them from the Relay Server:

```bash
ssh root@YOUR_RELAY_SERVER 'journalctl -u mtproto-proxy --no-pager | grep "tg://proxy"'
```

Replace the exit IP in the link with your Bridge VPS IP.

---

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

Wrong secret format. Get the correct link from `bridge-setup show` or from Relay Server logs.

### Port forwarding not working

```bash
bridge-setup fix      # Re-adds missing DNAT rules
```

---

## File Locations

| File | Purpose |
|------|---------|
| `/etc/bridge-setup/config.json` | Tool configuration |
| `/usr/local/etc/xray/config.json` | xray configuration |
| `/etc/caddy/Caddyfile` | Caddy configuration |

---

## Security Notes

- The Bridge VPS is a relay — it doesn't store user data
- TLS is terminated on the Bridge (real Let's Encrypt cert)
- KCP tunnels are encrypted end-to-end
- iptables rules are stateless forwarding (no logging)
- No passwords, IPs, or secrets are stored in this repository

---

## License

MIT License — see [LICENSE](LICENSE) file.

## Contributing

Pull requests welcome! Please test on a real Bridge VPS before submitting.

## Acknowledgments

- [xray](https://github.com/XTLS/Xray-core) — VLESS proxy
- [Caddy](https://caddyserver.com/) — automatic HTTPS
- [paqet](https://github.com/paqet/paqet) — KCP tunnel
- [mtprotoproxy](https://github.com/alexbers/mtprotoproxy) — MTProto proxy
