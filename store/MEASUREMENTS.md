# Store art measurements and traps

Solved on branch store-art/pelvic-frame02, from the delivered set head 2bbe407 (pubspec 1.1.1+3).

## Frame 02 is the session in progress

The capture used to shoot the finished session, because the in-progress screen carried the note
"Eyes-free: ..." and the owner's rule forbids the word free in a store image. The note reads
"No need to look: ..." in all three locales now, so the capture pumps six seconds into the first
hold and shoots the running screen: counter, progress dots, ring, the note, Pause and Stop if it
hurts. A finished session is a nearly blank screen, and a store frame has to show filled data.

## Any counter or ratio in an Arabic screen is a bidi suspect

The session counter read "12 / 1" in Arabic: two isolated numbers with a neutral slash between
them are ordered by the paragraph, so the first contraction looked like the twelfth. The fix is a
word between them, the 'of' string already in the table (en "of", ar "من", tr "/"), copied from
commit ad84e42 on arabic-bidi-numbers rather than invented here. The PDF's "weeks completed" line
has the same shape and the same fix on that branch. The composed frame is where you find out,
because it is the first place the string is read the way a buyer reads it.
