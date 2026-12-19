# Capture notes

Two things this repo learned the hard way, both about tests rather than about the app.

## Capture output must not be tracked

A capture test's job is to produce images; its side effects belong outside the commit. This
repo's suite rewrites `fastlane/screenshots/*/raw/*.png` on every run, and one of those runs
walked nine changed PNGs into a commit that was about a delegate list. If a suite writes
into a tracked directory, that directory belongs in `.gitignore` or the test should write to
a temp path - not to a path a reviewer will see as part of a fix.

## The two localization families

On the package template (`material_ui`), use material_ui's own plural
`GlobalMaterialLocalizations.delegates`; on the SDK template (`flutter/material.dart`), use
flutter_localizations' plural. Never mix the two families in one delegate list: a
`MaterialApp` asserts against its own package family's classes, so a cupertino delegate from
flutter_localizations does not satisfy a material_ui app, and the assertion fires even though
`isSupported(ar)` returns true for every delegate in the list. That distinction cost three
edits and an hour; it is one sentence here.
