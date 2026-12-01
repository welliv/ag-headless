# Table of contents

| # | Document | Purpose |
|---|---|---|
| 1 | [README.md](../README.md) | What we did, why, and how — the front door |
| 2 | [ARCHITECTURE.md](ARCHITECTURE.md) | Components, data flow, failure modes |
| 3 | [DEPLOYMENT.md](DEPLOYMENT.md) | Step-by-step install + Caddy + HTTPS (the "what/why/how" record) |
| 4 | [UPGRADES.md](UPGRADES.md) | Update strategy and commands |
| 5 | [SECURITY.md](SECURITY.md) | Threat model and mitigations |
| 6 | [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Pitfalls + exact fixes |

## Quick map

```
docs/
├── ARCHITECTURE.md   # components, data flow, failure modes
├── DEPLOYMENT.md     # step-by-step install + Caddy + HTTPS
├── UPGRADES.md       # update strategy
├── SECURITY.md       # threat model
└── TROUBLESHOOTING.md# pitfalls + exact fixes
examples/
├── caddy/            # Caddy site blocks
└── systemd/          # systemd unit templates
scripts/
└── verify.sh         # re-runnable acceptance checks
```

---

## Scope

This repo documents the **Antigravity (ag/agy) headless deployment** we built:
official `language_server` + `agy-server` behind a Caddy HTTPS front door on a
headless Ubuntu host.

If you instead meant the **vaultclaims / Cashu Bond MaaS** project (our
zero-dependency Python reference impl), tell me and I'll regenerate this
repository's blueprint for it — the two are unrelated.
