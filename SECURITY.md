# Security Policy

## Reporting a vulnerability

Email the maintainer rather than opening a public issue. Include the affected version, steps to reproduce and the impact. Expect an acknowledgement within a week.

## Design rules

- **No third-party credentials on the device.** Provider keys exist only as Cloudflare Worker secrets. A decompiled APK must reveal nothing.
- **PNR is personal data.** It is sent in a request body, never a URL, never logged, never cached, never written to disk. Tests assert this.
- **No accounts, no analytics SDK, no personal data collection** in v1. Favourites and recent searches stay on the device.
- **Secrets in CI** come from repository secrets only. Workflows never echo them. Release signing is optional; without it the build produces an unsigned APK and says so.

## If a secret is committed

1. Revoke and rotate it at the provider immediately — do not rely on history rewriting.
2. Remove it from the working tree and add the file to `.gitignore`.
3. Note the rotation in the development log. History rewriting is not a substitute for rotation.

## Supported versions

Pre-release only at present. Security fixes land on `main`.
