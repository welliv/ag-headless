# Troubleshooting

## `Incorrect password` on login

**Cause:** the password was stored with a trailing newline (e.g. `echo "x" \| passwd`),
and the login compares against the password **without** that newline.

**Fix:** set the password with exact bytes and no trailing newline:

```bash
printf 'your-password' | agy-server passwd --stdin
systemctl restart antigravity-agy-server.service
```

Verify with `agy-server update -check` after restart: the stored hash should
change timestamp; then `POST /__agy/api/login` with `password=value` returns
`{"success":true}`.

---

## `address already in use` on port 8765

```bash
ss -tlnp | grep ':8765 '
```

Common culprits:
* A leftover `language_server --standalone -http_server_port=8765` from the
  old "run the raw binary directly" deployment. Kill it, then re-run
  `agy-server serve`.
* Another tool (a previous agy-server instance, a container).

---

## `bind: address already in use` during `agy-server serve`

Same as above, but if you want to pick a different port:
`agy-server serve --port 8765 --bind 127.0.0.1` (the `-port` flag and the
`AGY_PORT` env both work; the systemd unit pins 8765).

---

## TLS: no certificate for my domain

* The A/AAAA record must resolve to the host's public IP.
* Caddy's auto-TLS fails if port 80/443 is blocked. Check with
  `openssl s_client -connect 127.0.0.1:443`.
* Caddy auto-retries; if it stays broken, `caddy reload` or restart the service.

---

## Patch warnings at startup

```
! patch mobile-back-clears-section did not apply (main.js)
! Antigravity probably changed its bundle
```

`agy-server` rewrites the minified UI bundle in flight. When Google ships a
new build, anchors break. Look in the log for which patch failed. Remedies:

1. `agy-server update` (check for a new language_server).
2. Report upstream if the patch set is stale (GitHub issue, referencing the
   failing patch name).
3. Serve the UI unmodified: restart `agy-server` with `--no-mobile-patches`.

---

## `502/503` from Caddy

* The upstream is down or unhealthy → Caddy retries for
  `lb_try_duration` (10 s) and only then returns 502/503.
* Check the upstream directly:
  ```bash
  curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8765/__agy/
  ```
* Check `systemctl status antigravity-agy-server.service` and the log
  (`/var/log/ag-headless.log`) for `language_server` crashes.

---

## The session cookie is required for anything under `/__agy/`

Unauthenticated requests get `401` (JSON `{"error":"unauthorized"}`) or a
redirect to the login page. Session cookies are `HttpOnly`, `Secure` (over
HTTPS) and `SameSite=Lax`; the UI stores and sends them.

---

## Regression: "Incorrect password" after a restart

The passwd hash is written **on the exact bytes you pass**. If you set it via
`echo "x" \| passwd` (or `echo` in a script), the stored hash includes a
trailing newline and the login fails. Use `printf`:

```bash
printf 'your-password' | agy-server passwd --stdin
```

---

## Bundle drift (patches not applying)

From the server log:
```
! patch X did not apply (main.js)
```
Meaning Google changed the UI bundle. If the UI still works, ignore. If a
patch you need broke, report upstream with the patch name, or serve the UI
unpatched with `--no-mobile-patches`.

---

## Where things live (quick map)

| What | Location |
|---|---|
| Service | `/etc/systemd/system/antigravity-agy-server.service` |
| Engine install | `/opt/antigravity/Antigravity-x64` |
| Proxy binary | `/usr/local/bin/agy-server` |
| Credentials (hash) | `/root/.agi-remote/credentials.json` |
| Log | `/var/log/ag-headless.log` |
| Workspace | `/root/ag-workspace` |
