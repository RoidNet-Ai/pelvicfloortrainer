/// Wraps a value in Unicode isolates so a run in the other direction keeps its
/// own order inside a sentence of the opposite direction. Without this an
/// English answer inside an Arabic row is reordered and its punctuation jumps
/// to the wrong end.
String bidiIsolated(String text) {
  if (text.isEmpty) return text;
  return '\u2068$text\u2069';
}

/// A run of numbers joined by a separator: `4-8`, `5-4-3-2-1`, `12-14`.
final RegExp _numberRun = RegExp(r'\d+(?:\s*[-\u2013\u2014/]\s*\d+)+');

/// Keeps a number run in the order it was written when it sits inside Arabic
/// text. After an Arabic word the digits take the Arabic-number direction, so
/// the whole run is laid out right to left and `4-8` is drawn as `8-4`. A
/// left-to-right isolate holds the run together in its written order, and is
/// invisible to the reader.
String bidiNumbers(String text) {
  if (text.isEmpty) return text;
  return text.replaceAllMapped(_numberRun, (m) => '\u2066${m[0]}\u2069');
}
