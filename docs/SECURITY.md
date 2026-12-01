# Security posture

> Anything that can reach the UI can read files and run commands on this host.
> This service is distributed trust, not a public service.

---

## What is exposed

* `https://ag.your-domain.example/__agy/*` — the Antigravity web UI, behind a
  password gate (cookie sessions, PBKDF2-SHA256 password, rate-limited login,
  lockout after 5 failed logins/IP).
* The UI itself contains a **file browser, shell execution and agent tools**
  — this is the full Antigravity agent, not a read-only dashboard.

## What is NOT exposed

* Nothing is served on any public port except `ag.your-domain.example`.
* `language_server` binds `127.0.0.1` only.
* `agy-server` binds `127.0.0.1` (we set `--bind 127.0.0.1`).
* No SSH, no admin API, no sidecar endpoints, no raw gRPC on the public
  interface.

## Mitigations applied

| Control | Detail |
|---|---|
| Password | PBKDF2-SHA256 (200k iterations), stored hashed (0600). Stored in `/root/.agi-remote/credentials.json`. |
| Session | Random 256-bit token, only the SHA-256 hash on disk. |
| Login | 5 attempts/5 min → exponential lockout up to 30 min (per IP). |
| TLS | Let's Encrypt (Caddy); `Secure` cookies only. |
| Events | Loopback-only engine/proxy; Caddy is the single public surface. |
| Upstream signing | Token must be imported from a machine already signed into the desktop app (Google OAuth callback can't leave the host). |

## Residual risk (be honest about it)

* **Agent access = shell access.** The UI can run commands and read files on
  the host. Treat it like SSH: prefer Tailscale/private network, or never use
  your own password on a shared VPS.
* **The bundle is patched in flight** (touch UX, upload chunking, cache
  busting). A Google update can break the patches (`! patch ... did not apply`)
  — the server reports which ones failed; the UI keeps working, just without
  the patches.
* **Open redirects / cookie security** rely on `Secure` + `HttpOnly` + `SameSite=Lax`
  and the Caddy proxy. Trust proxies are off by default; forwarding headers
  are ignored unless explicitly configured.
* **No rate-limit on the engine itself** — the proxy rate-limits *login*
  attempts; the engine has no per-user quota here.

## Incident response

* **Forget password**: `agy-server passwd` (exact bytes, no newline), restart
  service.
* **Compromised session**: `agy-server sessions revoke` (revokes all devices).
* **Suspicious login attempts**: the log prints `Too many attempts` + `Retry-After`.

---

## What we did NOT secure (by design)

* No 2FA/MFA (Google OAuth covers the identity layer; the proxy is a simple
  password gate).
* No client certificates (the password gate is the boundary).
* No request signing on the engine gRPC — the engine's own security model is
  Google's; we only gate the web surface.
