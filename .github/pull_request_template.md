## What this changes

<!-- One or two sentences. Link the issue. -->

Closes #

## Why

<!-- The problem, not the patch. -->

## Data honesty check

- [ ] No fabricated, interpolated or placeholder railway value is introduced
- [ ] Every new railway value carries `DataMeta` (source, timestamp, kind)
- [ ] Unavailable capabilities render the honest empty state, not a guess
- [ ] No NTES / IRCTC scraping or reverse-engineered endpoint is involved

## Quality check

- [ ] `dart format` applied
- [ ] `flutter analyze` clean
- [ ] `flutter test` passes
- [ ] Docs updated if behaviour or data sources changed
- [ ] No secret, key or keystore added

## Screenshots

<!-- Required for any UI change, in light and dark, and in Hindi if the text changed. -->

## Notes for the reviewer

<!-- Anything you are unsure about. Say it here rather than hoping nobody notices. -->
