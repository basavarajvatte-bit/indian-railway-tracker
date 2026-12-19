# Contributing

## Non-negotiable rules

1. **Never scrape NTES, IRCTC or any site whose terms forbid it.** Not for a prototype, not behind a flag, not "just for testing". The NTES terms prohibit systematic downloading and redistribution, and reverse-engineered endpoints are a hard block in review.
2. **Never invent railway data.** No interpolated positions, no "probably on time", no placeholder timings that look real. If a source is unavailable, the UI says so.
3. **No secrets in the repository.** No API keys, tokens, keystores or passwords — not in code, not in tests, not in fixtures, not in a commit you intend to delete later.
4. **No fabricated sources.** A comment citing a document must cite one that exists.
5. **Every displayed railway value carries `DataMeta`.** Source, timestamp and kind. There is no opt-out.
6. **Do not break the build to get a feature in.** CI must be green.

## Narrow exception: vacant berths from the IRCTC chart (owner decision, 19 Dec 2026)

The owner relaxed the no-scraping rule for **one** feature, the Vacant Berths
module, with these hard limits. They are enforced in code, not by habit:
`lib/features/vacant_berths/irctc_allowlist.dart` refuses anything outside them,
and `rate_limiter.dart` holds the rate limits.

- **Read-only.** Only the IRCTC online-charts paths: `trainComposition`,
  `coachComposition`, `vacantBerth`, and the train schedule needed to map stops.
- **User-initiated only.** One tap is one lookup. No background polling, no
  scheduled scraping, no retries beyond one.
- **On the phone only.** The request leaves from the user's own device and IP.
  It never goes through our Cloudflare Worker or any server we control.
- **Booking, payment, login, captcha and OTP paths are refused in code**, and a
  test fails if that ever stops being true.
- **No captcha solving, no bot-check bypass, no rate-limit evasion, and no IRCTC
  credentials** are handled or stored. If IRCTC shows a captcha or blocks the
  request, the app stops and says so.
- **Rate limit:** at most 30 requests a minute, a minimum gap between calls, one
  retry, and a 10-minute cache for the same train and date.

### What the debug report may contain (value allowlist)

The report carries field **names**, status codes and array counts. Values are
read only for these non-personal fields, as a distinct set with counts, at most
20 per field:

berth number, berth type, berth status, occupied/vacant flag, boarding station,
destination station, class, quota.

Every other field is names-only. A personal field (name, age, gender, PNR,
mobile, email, address, passenger, DOB, Aadhaar) is never read, never stored and
never printed, and the allowlist check refuses it even if a key contains one of
those words. This is enforced in `capture_script.dart` and covered by tests.

Everything else in this project still forbids scraping NTES and IRCTC.

## Workflow

1. Pick or open an issue. Every task has an issue with acceptance criteria.
2. Branch from `develop`: `feat/<short-name>`, `fix/<short-name>`, `docs/<short-name>`.
3. Write the code and the tests together.
4. Run `dart format .`, `flutter analyze`, `flutter test` locally if you have Flutter; otherwise push and let CI check.
5. Open a pull request into `develop`, filling the template, and link the issue.
6. Merge only when CI is green and the acceptance criteria are demonstrably met.

`main` holds released states. `develop` holds the next one. Releases are tagged from `main`.

## Code style

- `dart format` with default settings; `flutter_lints` is enforced.
- Prefer small, testable widgets; keep business logic out of `build`.
- Errors are typed (`AppFailure` subclasses), not strings.
- No `print` in committed code — use the project logger, and never log a PNR, a token or a passenger detail.

## Adding a data provider

Implement `RailDataProvider` in `lib/services/`, declare its capability flags honestly, add recorded-response fixtures, and write tests for the unavailable path as well as the happy path. A provider that claims a capability it cannot deliver will be rejected.

## Adding a language

Add an `AppStrings` map in `lib/localization/app_strings.dart`, then add the locale to `lib/localization/locale_registry.dart`. A test asserts every key exists in every language, so a partial translation fails CI.

## Commits

`type(scope): summary` in the imperative mood — `feat(search): add partial train-number query`. One meaningful change per commit.
