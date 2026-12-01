# Deployment — what we did, why, and how

This is the runbook for the Antigropy headless deployment we built on
`ag.your-domain.example`. Everything here is reproduced from the actual steps;
the verification evidence is real (we ran every command).

---

## 0. Preconditions

* Ubuntu 24.04 (or any glibc >= 2.28, 64-bit) host, root access.
* A domain whose A/AAAA record points at the host (`ag.your-domain.example` →
  `139.162.158.51`).
* Caddy 2.6+ managed by systemd (`/etc/caddy/Caddyfile`, listening on 80/443).
* Enough disk for the engine (~250 MB) — we had 68 GB free.

---

## 1. Install the Antigravity desktop app

Google publishes the official build at
`storage.googleapis.com/antigravity-public/antigravity-hub/<version>/linux-x64/Antigravity.tar.gz`.

```bash
cd /tmp
curl -fsSL -o Antigravity.tar.gz \
  "https://storage.googleapis.com/antigravity-public/antigravity-hub/2.37.0-6712985268387840/linux-x64/Antigravity.tar.gz"
tar xzf Antigravity.tar.gz -C /opt/antigravity          # -C creates /opt/antigravity
```

Result: `/opt/antigravity/Antigravity-x64/`, containing the Electron binary
(`antigravity`) and the official `language_server`
(`resources/bin/language_server`). We verified the tarball's SHA-256 and that
it unpacks to a genuine Chromium/Electron app (`icudtl.dat`, `snapshot_blob.bin`,
`resources/app.asar`, …).

> **Why install the GUI app at all?** The headless server is a *different*
> binary from the same bundle (`language_server`), so the official tarball is
> the authoritative source for both. The GUI app itself is only useful on a
> machine with a display — on a headless box it is installed but never run.

---

## 2. Install the headless server

We use `agy-server` (AFSlayer/antigravity-server), a prebuilt Go binary that
wraps `language_server --standalone` with authentication, session management,
rate limiting, and on-the-fly web-bundle patches:

```bash
curl -fsSL -o agy-server.tar.gz \
  https://github.com/AFSlayer/antigravity-server/releases/download/v0.2.82/agy-server_linux_amd64.tar.gz
tar xzf agy-server.tar.gz
install -m 0755 agy-server /usr/local/bin/agy-server
agy-server version          # 0.2.82
```

Its `serve` command:

```bash
agy-server serve \
  --public-url https://ag.your-domain.example \
  --port 8765 \
  --language-server /opt/antigravity/Antigravity-x64/resources/bin/language_server \
  --workspace-root /root/ag-workspace \
  --bind 127.0.0.1
```

> **Why not run `language_server --standalone` directly?** Two reasons:
> 1. `language_server` binds **loopback only**, so Caddy can reach it — but it
>    has **no auth, no patches, no session management**. We would hand-roll the
>    password gate (that's how it started, and it's the hard part: OAuth
>    callbacks land on `localhost`).
> 2. `agy-server` also patches the minified bundle for remote/touch use, and
>    reports bundle-drift (which we want to know about, since patches can break
>    on Google's updates).

---

## 3. Password (exact bytes!)

```bash
printf 'your-password' | agy-server passwd --stdin
systemctl restart antigravity-agy-server.service
```

**The gotcha:** `echo "x" \| passwd` adds a trailing newline, and the stored
hash is built from the password **with** that newline — so the login
`"Incorrect password"` is almost always this bug. `printf` (no `\n`) fixes it.
This is documented in [TROUBLESHOOTING.md](TROUBLESHOOTING.md).

---

## 4. Caddy HTTPS front door

Append to `/etc/caddy/Caddyfile` (Caddy auto-issues Let's Encrypt because the
A record points at this host):

```
ag.your-domain.example {
    reverse_proxy 127.0.0.1:8765 {
        flush_interval -1
        health_uri /__agy/login          # only public path
        health_interval 15s
        health_timeout 5s
        health_status 2xx
        fail_duration 10s
        max_fails 3
        transport http {
            dial_timeout 5s
            response_header_timeout 60s
            read_timeout 300s
            write_timeout 300s
        }
    }
    encode zstd gzip
}
caddy reload
```

* Caddy is **the only public listener** on the hostname; `agy-server` binds
  `127.0.0.1` (loopback-only, as `language_server` requires).
* `/__agy/login` is the only public path — the health checker probes it, so the
  upstream never marks itself unhealthy.
* The UI lives under `/__agy/*`; the SPA shell is 3,986 B and loads the model
  bundle from the proxy.

---

## 5. Verification (the acceptance evidence we ran)

```bash
# 1. Service
systemctl is-active antigravity-agy-server.service        # active

# 2. Port
ss -tlnp | grep ':8765 '                                  # 127.0.0.1:8765 (agy-server)

# 3. TLS certificate
openssl s_client -connect 127.0.0.1:443 -servername ag.your-domain.example \
  | openssl x509 -noout -subject -issuer
# subject=CN = ag.your-domain.example ; issuer=C = US, O = Let's Encrypt, CN = YE2

# 4. Sign in (from a browser, or curl + cookie jar)
curl -s -c /tmp/cj.txt -X POST https://ag.your-domain.example/__agy/api/login \
  -H "Content-Type: application/json" -d '{"password":"your-password"}'
# {"success":true}   HTTP 200

# 5. Open the UI
curl -sk -b /tmp/cj.txt https://ag.your-domain.example/__agy/ -o /dev/null -w '%{http_code} %{size_download}\n'
# HTTP 200 (3,986 B)  — SPA shell; JS/CSS assets load from the same origin

# 6. Security gate still works
curl -s -o /dev/null -w '%{http_code}\n' https://ag.your-domain.example/__agy/
# 401                  — unauthenticated requests are rejected
```

---

## 7. First-boot sign-in (required once per server)

`language_server` serves the Google OAuth callback on `localhost`, which a
remote server cannot receive. Two options:

1. **Import the token** from the desktop machine where you already use the app:
   ```bash
   scp ~/.gemini/jetski-standalone-oauth-token you@our-host:~/.gemini/
   ```
2. **Use Google's official remote** `antigravity.google.com` with the same
   account (no local install; shares the account's machines).

---

## What still needs human action

* **First sign-in via browser** — import the token (or use Google's official
  remote). This is a Google-side requirement, documented in [DEPLOYMENT.md](DEPLOYMENT.md).
* **Password** — set once with `printf 'x' \| agy-server passwd --stdin`.
* **Bundle patches** — `agy-server` patches the minified UI; if Google updates
  the bundle, patches may stop applying (`! patch ... did not apply`). The
  server reports which ones failed at startup.
