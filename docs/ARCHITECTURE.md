# Architecture

One sentence: **the Antigravity UI is a web app served by Google's own
`language_server` binary; we put a password-protected reverse proxy in front of
it and let Caddy own TLS.**

---

## Components

```
browser ──HTTPS──▶ ag.your-domain.example (Caddy) ──▶ 127.0.0.1:8765 (agy-server)
                                                          │
                                                          ▼
                                            language_server --standalone
                                            (official, closed source)
                                          └──▶ Google CloudCode API
```

| Component | What it is | Why we use it |
|---|---|---|
| `Antigravity-x64/antigravity` | Electron GUI app (from Google's official bucket) | Reference install; **needs a display** — not used on headless boxes |
| `Antigravity-x64/resources/bin/language_server` | Official, closed-source headless engine | Serves the **same UI the desktop shows** with `--standalone`; binds `127.0.0.1` only |
| `agy-server` (AFSlayer/antigravity-server) | Auth + patches + proxy | Password gate, session cookies, JS/CSS patches for touch/remote, chunked uploads; also our "server" so we don't hand-roll auth |
| `caddy` (systemd) | TLS + reverse proxy | Let's Encrypt auto-TLS; only public listener on the hostname |
| `ag.*.your-domain.example` | Our custom hostname | The single public surface for the UI |

---

## Data flow

1. **TLS termination.** Caddy terminates HTTPS and speaks plain HTTP to the
   upstream. It is the *only* public listener on `ag.your-domain.example`.
2. **Auth.** `agy-server` protects everything under `/__agy/` with a password.
   Unauthenticated requests get a login page or `401`.
3. **Web bundle.** The browser fetches the SPA shell, model config and JS/CSS
   from the proxy. `agy-server` rewrites the minified bundle in flight so it
   works from a phone/tablet (touch-UI patches, ETag caches, chunked uploads).
4. **Agent work.** The UI talks to `language_server` over gRPC/webSocket;
   `language_server` talks to Google's CloudCode API. **All prompts and code
   stay on the host** — the proxy and engine run locally.
5. **Sign-in.** The OAuth callback is served on `localhost` by
   `language_server`, so the token must be imported once from a machine that
   already uses the desktop app:
   ```bash
   scp ~/.gemini/jetski-standalone-oauth-token you@our-host:~/.gemini/
   ```
   (or use Google's official remote `antigravity.google.com` with the same
   account — no local install needed.)

---

## Failure modes and what we did about them

| Failure | Symptom | Fix |
|---|---|---|
| DNS/A | Caddy can't get Let's Encrypt | A record must point at the host's public IP; Caddy retries |
| Port conflict | `bind: address already in use` | `ss -tlnp \| grep 8765`; the old `language_server --standalone` was the culprit |
| Password bytes | login `"Incorrect password"` | passwd must not include a trailing newline (`printf 'x' \| passwd --stdin`) — see [TROUBLESHOOTING.md](TROUBLESHOOTING.md) |
| Bundle drift | `! patch ... did not apply` | `agy-server update`; report upstream |
| Upstream down | `502/503` from Caddy | `lb_try_duration` + health checks retry briefly; the upstream health path is `/__agy/login` (the only public path) |

---

## Data and state

| What | Where |
|---|---|
| Shell/agent tokens | `~/.gemini/jetski-standalone-oauth-token` (copied from the signed-in desktop) |
| agy-server credentials (PBKDF2 hash) | `/root/.agi-remote/credentials.json` (mode 0600) |
| agy-server sessions | `/root/.agi-remote/sessions.json` (hashes only) |
| Workspace | `/root/ag-workspace` |
| agy-server log | `/var/log/ag-headless.log` (the `language_server` logs go to the same file via the service) |
| Antigravity app install | `/opt/antigravity/Antigravity-x64` |

> Note: `language_server` also writes to `~/.gemini` (its own daemon, sessions
> and crash reports) — that's Google's own state directory for the headless
> engine, not ours.

---

## Why this shape?

1. **We don't run a display.** The only servable surface is the headless
   `language_server --standalone` web UI. The GUI app is installed as
   reference but is not networked.
2. **We don't relay through Google.** The official remote
   (`antigravity.google.com`) proxies the UI through Google's servers and is a
   great shortcut; we wanted a direct, self-governed front door.
3. **Loopback-only upstream.** `language_server` binds `127.0.0.1` by design;
   Caddy is the *only* public listener on the hostname. Nothing else expects to
   serve this UI, so a proper auth gate is required up front.
4. **Any browser, any device.** The patched web bundle is the same one the
   desktop shows — terminal, file tree, browser agent, model picker — with no
   custom UI built here.
