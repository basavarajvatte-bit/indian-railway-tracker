# Release signing

Every APK built before this was signed with a throwaway debug key that changes on
each CI run. That is why a new version could not install over the old one and had
to be uninstalled first. This document fixes that once.

## What was created

A single release keystore, generated for this project only:

| | |
|---|---|
| File | `railpath-release.p12` (PKCS12, 2.6 KB) |
| Alias | `railpath` |
| Validity | about 27 years |
| Password | sent to the owner separately, never committed |

The keystore and its password are **not** in this repository. They are repository
secrets, so a public repo stays public.

## The four secrets to add

In GitHub: **Settings → Secrets and variables → Actions → New repository secret**

| Secret name | Value |
|---|---|
| `KEYSTORE_BASE64` | the whole contents of `railpath-release.p12.b64` (one long line) |
| `KEYSTORE_PASSWORD` | the keystore password |
| `KEY_PASSWORD` | the same password (this key uses one password for both) |
| `KEY_ALIAS` | `railpath` |

## What the workflow does with them

`.github/workflows/android-release.yml` decodes `KEYSTORE_BASE64` into
`android/app/railpath-release.jks`, writes `android/key.properties`, and
`android/app/build.gradle.kts` picks up the `release` signing config. Without
those secrets the build still works, but it falls back to the debug key and warns
in the job log.

## Rules

- Never commit the keystore, the password, or `key.properties`.
- Keep a copy of the keystore and password somewhere safe. If they are lost, the
  app can no longer be updated: Android only installs an update signed with the
  same key.
- Rotating the key means every user has to uninstall first. For a personal app
  that is acceptable; for a published app it is not.
