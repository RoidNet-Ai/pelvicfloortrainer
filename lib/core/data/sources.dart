/// Every factual claim in the app points at one of these. The quotations are
/// verbatim, in the language the source was published in, so a reader can
/// check them without trusting a translation.
class SourceItem {
  const SourceItem({
    required this.id,
    required this.labelKey,
    required this.quote,
    required this.url,
  });

  final String id;
  final String labelKey;
  final String quote;
  final String url;
}

const String niceUrl =
    'https://www.nice.org.uk/guidance/ng123/chapter/Recommendations';
const String nhsUrl =
    'https://www.nhs.uk/conditions/urinary-incontinence/10-ways-to-stop-leaks/';

const List<SourceItem> sources = [
  SourceItem(
    id: 'nice-1-4-5',
    labelKey: 'sourceNice145',
    quote:
        '1.4.5 Pelvic floor muscle training programmes should comprise at least 8 contractions performed 3 times per day. [2006]',
    url: niceUrl,
  ),
  SourceItem(
    id: 'nice-1-4-4',
    labelKey: 'sourceNice144',
    quote:
        "1.4.4 Offer a trial of supervised pelvic floor muscle training of at least 3 months' duration as first-line treatment to women with stress or mixed urinary incontinence. [2019]",
    url: niceUrl,
  ),
  SourceItem(
    id: 'nice-1-4-7',
    labelKey: 'sourceNice147',
    quote:
        '1.4.7 Continue an exercise programme if pelvic floor muscle training is beneficial. [2006]',
    url: niceUrl,
  ),
  SourceItem(
    id: 'nhs-10-ways',
    labelKey: 'sourceNhs10',
    quote:
        'Squeeze your pelvic floor muscles quickly - try not to pull your tummy in. Hold the squeeze for 2 seconds. Relax the muscles. Repeat 10 times. Breathe normally and relax while you are doing pelvic floor exercises. Aim to gradually increase the hold to 10 seconds with each squeeze. You may have to do pelvic floor exercises for a few months before you see any benefits.',
    url: nhsUrl,
  ),
];
