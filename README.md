# ag-headless

Publish a headless **Antigravity** server on your own box and reach it from any
browser over **HTTPS** — no display, no GUI, no Google relay.

This repository is the deploy guide, architecture record, and verification
handbook for the Antigravity implementation we built on
`ag.your-domain.example`:

* **Antigravity desktop app** (v2.37.0) installed from Google's official bucket
  → `/opt/antigravity/Antigravity-x64`
* **Headless engine** → `language_server --standalone` (official binary, from
  the same bundle), serving the full Antigravity UI web app on `127.0.0.1:8765`
* **Auth + patches + front door** → `agy-server` (v0.2.82) on `127.0.0.1:8765`,
  password-protected, with on-the-fly web-bundle patches for touch/remote use
* **HTTPS + TLS** → Caddy auto-TLS (`ag.your-domain.example` → `:8765`)

The result: a single-page agent UI at `https://ag.your-domain.example/__agy/`,
reachable from any device, behind a password, with no display and no GUI.

---

## What this repo is

This is a **runbook + architecture record**, not a library. It records:

* **What we did** — the exact steps, file paths, ports and bytes of the deploy.
* **Why** — the constraints we discovered (no display on a headless box,
  Google OAuth callbacks land on `localhost`, `language_server` binds loopback,
  etc.) and the rule we chose for each.
* **How it works** — the components, the data flow, and the failure modes.
* **How to verify** — the real commands + real output we used as acceptance
  evidence.
* **How to keep it healthy** — upgrade path, security posture, and the
  documented pitfalls that are easy to hit (including the password-bytes gotcha).

If you want to run the same thing on your own domain, read
[DEPLOYMENT.md](docs/DEPLOYMENT.md) and copy the pieces.

---

## Quick start (what the deploy looks like, 5 steps)

```bash
# 1. Antigravity engine (from Google's official bucket)
curl -fsSL -o Antigravity.tar.gz \
  "https://storage.googleapis.com/antigravity-public/antigravity-hub/2.37.0-6712985268387840/linux-x64/Antigravity.tar.gz"
tar xzf Antigravity.tar.gz -C /opt/antigravity   # create /opt/antigravity/Antigravity-x64

# 2. Headless server + auth/proxy (prebuilt, no Go toolchain needed)
install -m 0755 agy-server_v0.2.82_linux_amd64/agy-server /usr/local/bin/agy-server
systemctl enable --now antigravity-agy-server.service

# 3. Password (exact bytes, no trailing newline — see TROUBLESHOOTING.md)
printf 'your-password' | agy-server passwd --stdin
systemctl restart antigravity-agy-server.service

# 4. HTTPS front door (Caddy auto-TLS; your domain must be an A record for the host)
cat >> /etc/caddy/Caddyfile <<'EOF'
ag.your-domain.example {
    reverse_proxy 127.0.0.1:8765 { flush_interval -1; transport http { dial_timeout 5s; response_header_timeout 60s; read_timeout 300s; write_timeout 300s } }
    encode zstd gzip
}
EOF
caddy reload

# 5. Sign in once, through the browser
#    POST https://ag.your-domain.example/__agy/api/login  {"password":"your-password"}
#    Then open https://ag.your-domain.example/__agy/ with the session cookie.
```

---

## Verified state of this deployment (Dec 1, 2026)

| Check | Command | Result |
|---|---|---|
| Service | `systemctl is-active antigravity-agy-server.service` | `active` (enabled) |
| Engine port | `ss -tlnp \| grep ':8765'` | `127.0.0.1:8765` held by `agy-server` |
| TLS | `openssl s_client` | `CN = ag.your-domain.example`, issuer `YE2` (Let's Encrypt) |
| Login | `POST /__agy/api/login` + session cookie | `HTTP 200` |
| UI | `GET /__agy/` with session cookie | `HTTP 200` (3,986 B SPA shell) |
| No-auth gate | `GET /__agy/` without cookie | `HTTP 401` (as designed) |

> Note: the original `ag.your-domain.example` cert was issued **because the A
> record for that domain already pointed at this host's public IP**
> (139.162.158.51). Caddy renews automatically.

---

## How the pieces fit

```
browser ──HTTPS──▶ ag.your-domain.example (Caddy) ──▶ 127.0.0.1:8765 (agy-server)
                                                          │
                                                          ▼
                                            language_server --standalone
                                            (official, closed source)
                                          └──▶ Google CloudCode API
```

* The browser never talks to Google directly — the UI bundle is served by
  `language_server` through our own `agy-server`, which also patches it for
  touch/remote use.
* The engine binds **loopback-only**; Caddy is the only public listener on the
  hostname.
* Sign-in is Google OAuth; the callback lands on `localhost`, so the token has
  to be imported once (`~/.gemini/jetski-standalone-oauth-token`) — a known
  first-boot step, documented in [DEPLOYMENT.md](docs/DEPLOYMENT.md).

---

## Docs

| File | What it covers |
|---|---|
| [docs/INDEX.md](docs/INDEX.md) | Table of contents |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Components, data flow, failure modes |
| [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) | Step-by-step install + Caddy + HTTPS |
| [docs/UPGRADES.md](docs/UPGRADES.md) | Update strategy + commands |
| [docs/SECURITY.md](docs/SECURITY.md) | Threat model, mitigations |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Gotchas + exact fixes |

## License & attribution

Apache-2.0. **This work is not affiliated with, endorsed by, or officially
connected to Google. `language_server` and `Antigravity` are Google products;
we only redistribute the official `language_server` binary from Google's own
bucket and build a proxy in front of it.**

- `language_server` source/notes: https://antigravity.google/
- The wrapping server is based on
  [AFSlayer/antigravity-server](https://github.com/AFSlayer/antigravity-server)
  (Apache-2.0) and [RazrMD/antigravity-remote](https://github.com/RazrMD/antigravity-remote)
  (Apache-2.0).
