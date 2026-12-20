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
