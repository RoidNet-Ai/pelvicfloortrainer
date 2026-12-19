# Pelvic Floor Trainer: Kegel

Guided pelvic floor training for adults: a 12-week programme, three
sessions a day, four paths (men, women, prenatal, postpartum),
reminders, a symptom log and a 12-week report. English, Arabic and
Turkish. The dose and its source (NICE NG123) are stated in the app.

This app is general wellness exercise software. It is not a medical
device and does not diagnose, treat, cure or prevent any condition.

- Package/bundle: `com.roidnet.pelvicfloortrainer`
- Version: `1.1.0+2`
- Free forever: weeks 1-2, a daily beginner session, reminders, the
  symptom log and basic progress.
- Pro: weeks 3-12, the report, no ads. See
  `docs/market-study-2026-12-19.md` and `docs/build-values.md`.
- Store answers and review notes: `docs/store/`.
- QA/emulator/Telegram route: `tools/qa/README.md` and
  `tools/qa/TELEGRAM.md`.

Builds run on GitHub Actions only (API/CI). iOS signing is manual and
pinned to the existing distribution certificate; CI never creates or
revokes certificates.
