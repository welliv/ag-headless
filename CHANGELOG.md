# Changelog

All notable changes to this project will be documented here.

## [Unreleased]

- Initial release.
- Documents the Antigravity (ag/agy) headless deployment:
  - Official `language_server` v2.37.0 installed from Google's bucket.
  - `agy-server` v0.2.82 headless server, password-protected, loopback-bound.
  - Caddy HTTPS front door with auto-TLS (`ag.your-domain.example`).
  - Login gate, session handling, and the exact-bytes password gotcha.
- Verification evidence captured from the live deployment.
