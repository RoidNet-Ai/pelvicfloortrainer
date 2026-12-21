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

## Second read, 21 December 2026 (every pair, both languages)

The first section records a pass that extracted 0 pairs - the whole app was
unread. This pass read all 279 pairs: the entire string table, the source
labels, the limits and the paywall.

Strings changed: 2, both Arabic.

- `dose44` quotes NICE NG123 1.4.4 and had dropped "pelvic floor muscle" from
  "supervised pelvic floor muscle training". The quoted line now names the
  muscle; a quoted guideline is not ours to shorten.
- `restDaySub` said «تمرّن إن كنت مرتاحًا» for "train anyway if you feel well".
  مرتاح is comfortable, not well. Now «إن كنت بخير».

Read and found correct, so recorded here rather than changed: the dose (8
contractions, three times a day, twelve weeks), the two free weeks and the ten
that follow, holds from 3 to 10 seconds, the recovery day every seventh day,
the 7-day trial wording, the auto-renew sentence, and every country block that
says which health authority states the dose and which does not.

## Settled the same day

- The launcher name is «تمارين قاع الحوض», aligned with "Pelvic Floor Trainer".
  It had been «تمارين كيجل: قاع الحوض», and Kegel appears nowhere inside the
  app, so a reader tapping a Kegel icon landed in an app that never says the
  word. If Kegel is worth having for search it belongs in the store title, not
  on the icon.
- `resetConfirm` said "There is no account and no backup" while the app ships a
  backup feature. That was an English defect and the Arabic mirrored it
  faithfully. Both now say there is no account and no copy on a server, and
  that a backup file the reader saved is the only other copy.
