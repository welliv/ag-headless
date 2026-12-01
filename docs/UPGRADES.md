# Updates — how new releases get in

The deployment sits on top of two independently versioned things: **Google's
`language_server`** (the engine) and **our proxy layer** (`agy-server` +
Caddy). They update on different clocks, and they need different commands.

---

## 1. The engine — automatic

`agy-server` has a built-in auto-updater that polls Google's official download
channel every ~24 h (the log shows `[auto-updater] Antigravity is up to date
(2.37.0)`). When a new version ships:

1. It downloads the new `language_server` from Google's official bucket.
2. It atomically replaces the binary (filesystem rename, never a partial file).
3. It restarts the engine; the proxy keeps serving.

Check the status anytime:

```bash
# what's installed vs what's out there
agy-server update -check
# force an update now (download + replace + restart)
timeout 300 agy-server update -yes
```

> If the update fails partway (network drop), `language_server` is left at the
> older version — the atomic rename is the safety guarantee. The proxy keeps
> serving until the replacement process starts.

---

## 2. The agy-server binary itself

`agy-server` is not updated by its own updater (it has no self-updater). To move
it:

```bash
# 1. download the new release tarball from GitHub
curl -fsSL -o agy-server.tar.gz \
  https://github.com/AFSlayer/antigravity-server/releases/download/v0.2.82/agy-server_linux_amd64.tar.gz
# 2. verify checksums
tar xzf agy-server.tar.gz
install -m 0755 agy-server /usr/local/bin/agy-server
# 3. restart so the running process picks up the new binary
systemctl restart antigravity-agy-server.service
```

> We had to pin the agy-server version in this repo (v0.2.82). New releases
> may change flags — check `agy-server serve --help` after upgrading.

---

## 3. Caddy

`caddy` on this host is the Debian/Ubuntu package (`/usr/bin/caddy`). Updates:

```bash
apt update && apt install --only-upgrade caddy
```

The Caddyfile block is additive (append a new hostname) or editable; after
editing, `caddy reload` picks it up. Let's Encrypt certificates renew
automatically with the systemd renewal timer.

---

## 4. The Antigravity app (GUI)

The desktop GUI is only installed as reference on this headless box. It is not
updated by any of the above — that's a desktop-oriented workflow. On a display
machine, Google's Electron auto-updater handles it.

---

## 5. What breaks

From [TROUBLESHOOTING.md](TROUBLESHOOTING.md), the usual suspects when things
update badly:

* `! patch ... did not apply` — Google changed the minified bundle; the
  `agy-server` patches no longer match. Re-run `agy-server update` or report.
* `language_server` fails to start — Google changed a flag; the proxy keeps
  serving (with a 502) until the engine recovers.
* Session/password: the `passwd` command requires **exact bytes with no
  trailing newline** (`printf 'x' \| passwd --stdin`) — the classic source of
  `Incorrect password`.
