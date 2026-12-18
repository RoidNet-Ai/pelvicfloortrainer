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

// ---------------------------------------------------------------------------
// Country by country. The app follows the country the user is in, shows that
// country's authority first, and says which source the dose came from. Where a
// country states no dose, the screen says so instead of borrowing a claim.
// Read on 2026-12-18 from the publisher's own pages; see docs/country-sources.md.
// ---------------------------------------------------------------------------

const String mhraUrl =
    'https://www.gov.uk/government/publications/medical-devices-software-applications-apps';
const String niddkUrl =
    'https://www.niddk.nih.gov/health-information/urologic-diseases/kegel-exercises';
const String fdaUrl =
    'https://www.fda.gov/medical-devices/digital-health-center-excellence/device-software-functions-including-mobile-medical-applications';
const String auaUrl =
    'https://www.auanet.org/guidelines-and-quality/guidelines/stress-urinary-incontinence-(sui)-guideline';
const String mohWomenUrl =
    'https://www.moh.gov.sa/en/healthawareness/educationalcontent/wh/pages/0021.aspx';
const String mohPostUrl =
    'https://www.moh.gov.sa/healthawareness/educationalcontent/wh/pages/postpartum-exercises.aspx';
const String turkeyUrl =
    'https://ezheah.saglik.gov.tr/TR-556612/kadinlarda-idrar-kacirmanin-nedenleri-ve-tedavi-yontemleri.html';

/// One document cited for one country. Either it points at a verbatim entry in
/// [sources], or it carries the app's own summary of a page whose licence does
/// not allow quotation, or that states nothing to quote.
class CountryDoc {
  const CountryDoc.quoted({
    required this.sourceId,
    required this.date,
    this.published = false,
  })  : labelKey = '',
        quote = '',
        summaryKey = '',
        url = '';

  const CountryDoc.summary({
    required this.labelKey,
    this.summaryKey = '',
    this.quote = '',
    required this.date,
    required this.url,
    this.published = false,
  }) : sourceId = '';

  final String sourceId;
  final String labelKey;
  final String quote;
  final String summaryKey;
  final String date;
  final bool published;
  final String url;

  bool get isQuoted => sourceId.isNotEmpty;
}

class CountryProfile {
  const CountryProfile({
    required this.code,
    required this.nameKey,
    required this.doseKey,
    required this.docs,
  });

  /// ISO 3166 alpha-2, or XX for "a country with no page read yet".
  final String code;
  final String nameKey;

  /// 'countryDoseOwn' when this country's authority states the dose,
  /// 'countryDoseBorrowed' when it does not and the app says whose it is.
  final String doseKey;
  final List<CountryDoc> docs;
}

const List<CountryProfile> countryProfiles = [
  CountryProfile(
    code: 'GB',
    nameKey: 'countryGB',
    doseKey: 'countryDoseOwn',
    docs: [
      CountryDoc.quoted(sourceId: 'nice-1-4-5', date: '2026-12-18'),
      CountryDoc.quoted(sourceId: 'nice-1-4-4', date: '2026-12-18'),
      CountryDoc.quoted(sourceId: 'nhs-10-ways', date: '2026-12-18'),
      CountryDoc.summary(
        labelKey: 'docMhraLabel',
        summaryKey: 'docMhra',
        date: '2023-07-01',
        published: true,
        url: mhraUrl,
      ),
    ],
  ),
  CountryProfile(
    code: 'US',
    nameKey: 'countryUS',
    doseKey: 'countryDoseOwn',
    docs: [
      CountryDoc.summary(
        labelKey: 'docNiddkLabel',
        summaryKey: '',
        quote:
            'Do your pelvic exercises at least three times a day ... in three positions: lying down, sitting, and standing ... Keep a daily journal or exercise log.',
        date: '2026-12-18',
        url: niddkUrl,
      ),
      CountryDoc.summary(
        labelKey: 'docFdaLabel',
        summaryKey: 'docFda',
        date: '2026-12-18',
        url: fdaUrl,
      ),
      CountryDoc.summary(
        labelKey: 'docAuaLabel',
        summaryKey: 'docAua',
        date: '2026-12-18',
        url: auaUrl,
      ),
    ],
  ),
  CountryProfile(
    code: 'SA',
    nameKey: 'countrySA',
    doseKey: 'countryDoseBorrowed',
    docs: [
      CountryDoc.summary(
        labelKey: 'docMohWomenLabel',
        summaryKey: 'docMohWomen',
        date: '2026-12-18',
        url: mohWomenUrl,
      ),
      CountryDoc.summary(
        labelKey: 'docMohPostLabel',
        summaryKey: 'docMohPost',
        date: '2026-12-18',
        url: mohPostUrl,
      ),
    ],
  ),
  CountryProfile(
    code: 'TR',
    nameKey: 'countryTR',
    doseKey: 'countryDoseBorrowed',
    docs: [
      CountryDoc.summary(
        labelKey: 'docTrLabel',
        summaryKey: 'docTr',
        date: '2021-10-06',
        published: true,
        url: turkeyUrl,
      ),
    ],
  ),
  CountryProfile(
    code: 'XX',
    nameKey: 'countryOther',
    doseKey: 'countryDoseBorrowed',
    docs: [],
  ),
];

CountryProfile countryProfileFor(String code) {
  for (final profile in countryProfiles) {
    if (profile.code == code) return profile;
  }
  return countryProfiles.last;
}

/// The verbatim entry a quoted document points at.
SourceItem sourceFor(String id) => sources.firstWhere((s) => s.id == id);
