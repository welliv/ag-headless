# Contributing

This repository is a deploy runbook + architecture record. It is intentionally
small and opinionated: if it doesn't document a real, runnable step, it goes in
`docs/TROUBLESHOOTING.md` first.

## What you can help with

- **Docs**: fix stale commands, add a new platform, clarify a section.
- **Scripts**: improve `scripts/verify.sh` (e.g., support a non-default password
  or host).
- **Security**: report a vulnerability privately (see below) — do **not** open a
  public issue first.

## Local verification

```bash
bash -n scripts/verify.sh
shellcheck scripts/verify.sh   # if shellcheck is installed
bash scripts/verify.sh --dry-run
```

## Security

Found a vulnerability? Please email a description to the maintainer **without
publicly disclosing it** — do not open a GitHub issue first. Include:
reproduction steps, impact, and the exact artifact paths involved.

## License

Apache-2.0. See [LICENSE](LICENSE).
