# Arabic notes - Pelvic Floor Trainer

Read this before adding or changing an Arabic string in this app.

## What an audit found (19-20 December 2026)

Strings changed: 4 - 3 wrong word, 1 wrong name, 0 polish. A wrong word says something the English
does not. A wrong name is the same thing under two different words in one app.
Polish is grammar, agreement or case; it is not a defect and is counted apart.

## The words this app turns on

Use these, and only these, for the thing named. A second name for the same
thing teaches the reader the app does not know what it is talking about.

- log = السجل
- entry = مدخل (an entry in the log)
- session = الجلسة
- contraction = الانقباضة
- hold = القبضة
- subscription = الاشتراك, never Pro
- health authority = الجهة الصحية, never سلطة الصحة

## How the audit was done, and what it did not do

Every UI string, screen title, button, label and short body was read against
its English source. For long body text the pass was structural - numbers
present in the English and missing in the Arabic, sentence counts differing by
two or more, English negation with no Arabic negation - which catches dropped
content and inverted negatives but CANNOT catch a wrong word inside an
otherwise well-formed sentence. Do not read that pass as "the bodies were
read".

## Open items

None. The programmeSub contradiction is settled: the code makes every seventh
day a recovery day (isRestDay: days % 7 == 6), there is no seven-week block, so
the English was corrected to "Every seventh day is a recovery day" and the
Arabic was already right.

## How much was looked at

0 pairs were extracted and compared against their English, out of
279 Arabic strings in this repo - about 0%. Everything outside the
pair set was not read at all. Inside it, the strings in the sections above are
the ones that failed a check; the rest passed a comparison against their
English, which is not the same as a full review by a reader.

## Second pass, 24 Dec: the string table, read whole

lib/core/l10n/strings.dart: 275 English keys, all 275 read against their Arabic,
key by key, in order. Two Arabic-only keys exist (countryDoseBorrowed,
docMohPost) and both were read too.

### Fixed

- `sourcesDisclaimer` dropped "or prevent": the English says the app does not
  diagnose, treat, cure or prevent any condition; the Arabic said three of the
  four. Now «ولا يشخّص ولا يعالج ولا يشفي ولا يقي أي حالة». The other disclaimer
  (`disclaimerBody`) matches its own English and was left alone.

### Checked and correct, worth knowing

- `beginnerSessionNote` says الاشتراك where the English says "Pro". The Arabic
  is right and the English is the one off the word list (subscription =
  الاشتراك, never Pro). Not changed here; it is an English fix.
- `resetConfirm` says "There is no account and no backup" in both languages,
  but the app has a backup feature in Settings. Same stale claim in both, so
  it is not an Arabic defect - but it is wrong in both.
- Every number in the table matches: 8 contractions, three sessions, 12 weeks,
  two free weeks, holds 3 to 10 seconds, the 7-day trial, the 1.4.4 to 1.4.7
  recommendation range, 10 seconds of hold in the NHS line.

### Not yet read

The inline Arabic in the five feature files - programme_page, log_page,
report_page, onboarding_page, paywall_page - plus app_config and the settings
section. That is the remaining work in this app; the string table is done.

## Correction to "Not yet read", same day

The five feature pages carry no inline Arabic prose. What the earlier grep
counted in programme_page, log_page, report_page, onboarding_page, paywall_page
and settings_page was punctuation and the language names العربية / Türkçe, not
sentences. So the string table was the whole of this app's Arabic apart from
two strings, both now fixed:

- `resetConfirm` told the user "There is no account and no backup" in both
  languages, while Settings ships a backup and restore. That is the dialog a
  person reads right before erasing their data, so it was the one screen most
  likely to cost someone their record. Now: no account and no cloud copy, and
  export a backup first if you want to keep it. Both languages changed.
- The WhatsApp support message in lib/core/config/app_config.dart said
  «أنا قادم من تطبيق ... وأرغب في الاستفسار عن خدمات تطوير التطبيقات مخصصة»
  against an English that only says "I need help with the app". The Arabic was
  a word-for-word calque and ungrammatical at the end (مخصصة has nothing to
  agree with). Now «مرحبًا، أحتاج مساعدة في تطبيق ...», which is what the
  English says. This template is shared across the RoidNet apps and should be
  fixed in the template, not app by app.
- English fixed too: `beginnerSessionNote` said "part of Pro" where the app has
  no Pro, only a subscription; the Arabic already said الاشتراك. The Turkish
  line still says Pro and was left for a Turkish pass.

## Correction, same day: the support message is not the English message

The note above says the Arabic WhatsApp message contradicted its English and
was replaced with an app-support line. That was wrong, and it is corrected
here so nobody repeats it.

The difference is deliberate. skills/flutter/reference/roidnet-standards.md and
the app's own test/owner_rules_guard_test.dart both say: Arabic UI gets one
WhatsApp button carrying the app-development message; English/US UI gets the
support email first and never a message selling development services
(2026-12-18). The English "I need help with the app" is the US rule, not the
translation of the Arabic. Replacing the Arabic with the English meaning would
have broken the app's owner-rules guard.

What was actually wrong was the grammar at the end of the message: «خدمات تطوير
التطبيقات مخصصة» left مخصصة with nothing to agree with. The message is restored
in full and now reads «وأرغب في الاستفسار عن خدمات تطوير التطبيقات المخصصة.»
The guard test's substring still matches.
