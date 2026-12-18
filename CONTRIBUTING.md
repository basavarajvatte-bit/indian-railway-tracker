# Contributing

## Non-negotiable rules

1. **Never scrape NTES, IRCTC or any site whose terms forbid it.** Not for a prototype, not behind a flag, not "just for testing". The NTES terms prohibit systematic downloading and redistribution, and reverse-engineered endpoints are a hard block in review.
2. **Never invent railway data.** No interpolated positions, no "probably on time", no placeholder timings that look real. If a source is unavailable, the UI says so.
3. **No secrets in the repository.** No API keys, tokens, keystores or passwords — not in code, not in tests, not in fixtures, not in a commit you intend to delete later.
4. **No fabricated sources.** A comment citing a document must cite one that exists.
5. **Every displayed railway value carries `DataMeta`.** Source, timestamp and kind. There is no opt-out.
6. **Do not break the build to get a feature in.** CI must be green.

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
