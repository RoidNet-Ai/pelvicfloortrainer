import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/programme.dart';

final prefsProvider = Provider<SharedPreferences>(
    (_) => throw UnimplementedError('override in main()'));

const String _storeKey = 'pft_state_v1';

/// One finished session: which day, which of the three, and what was held.
class SessionRecord {
  const SessionRecord({
    required this.day,
    required this.slot,
    required this.holdSeconds,
    required this.contractions,
  });

  final String day;
  final int slot;
  final int holdSeconds;
  final int contractions;

  Map<String, dynamic> toJson() => {
        'day': day,
        'slot': slot,
        'hold': holdSeconds,
        'contractions': contractions,
      };

  static SessionRecord fromJson(Map<String, dynamic> j) => SessionRecord(
        day: j['day'] as String? ?? '',
        slot: (j['slot'] as num?)?.toInt() ?? 0,
        holdSeconds: (j['hold'] as num?)?.toInt() ?? 0,
        contractions: (j['contractions'] as num?)?.toInt() ?? 0,
      );
}

/// One day of symptoms, beside the reps. This is the half of progress a rep
/// counter cannot show.
class LogEntry {
  const LogEntry({
    required this.day,
    required this.leaks,
    required this.pads,
    required this.urgency,
    required this.pain,
    required this.note,
  });

  final String day;
  final int leaks;
  final int pads;
  final int urgency;
  final int pain;
  final String note;

  Map<String, dynamic> toJson() => {
        'day': day,
        'leaks': leaks,
        'pads': pads,
        'urgency': urgency,
        'pain': pain,
        'note': note,
      };

  static LogEntry fromJson(Map<String, dynamic> j) => LogEntry(
        day: j['day'] as String? ?? '',
        leaks: (j['leaks'] as num?)?.toInt() ?? 0,
        pads: (j['pads'] as num?)?.toInt() ?? 0,
        urgency: (j['urgency'] as num?)?.toInt() ?? 0,
        pain: (j['pain'] as num?)?.toInt() ?? 0,
        note: j['note'] as String? ?? '',
      );
}

class AppState {
  const AppState({
    this.themeCode = 'system',
    this.localeCode = 'system',
    this.onboarded = false,
    this.disclaimerAccepted = false,
    this.path = TrainingPath.women,
    this.start,
    this.sessionTimes = const ['08:00', '13:00', '19:00'],
    this.remindersOn = true,
    this.audioCues = true,
    this.vibrationCues = true,
    this.sessions = const <SessionRecord>[],
    this.logs = const <LogEntry>[],
  });

  final String themeCode;
  final String localeCode;
  final bool onboarded;
  final bool disclaimerAccepted;
  final TrainingPath path;
  final DateTime? start;
  final List<String> sessionTimes;
  final bool remindersOn;
  final bool audioCues;
  final bool vibrationCues;
  final List<SessionRecord> sessions;
  final List<LogEntry> logs;

  DateTime get startDate => start ?? DateTime.now();

  int weekOn(DateTime now) => weekFor(startDate, now);

  WeekPlan planOn(DateTime now) => planFor(path, weekOn(now));

  bool restToday(DateTime now) => isRestDay(startDate, now);

  List<SessionRecord> sessionsOn(DateTime now) {
    final key = dayKey(now);
    return sessions.where((s) => s.day == key).toList();
  }

  bool doneSlot(DateTime now, int slot) =>
      sessions.any((s) => s.day == dayKey(now) && s.slot == slot);

  int get bestHold =>
      sessions.isEmpty ? 0 : sessions.map((s) => s.holdSeconds).reduce((a, b) => a > b ? a : b);

  int plannedOn(DateTime now) => plannedSessions(startDate, now);

  double adherenceOn(DateTime now) {
    final planned = plannedOn(now);
    if (planned == 0) return 0;
    return (sessions.length / planned).clamp(0, 1).toDouble();
  }

  int get weeksDone {
    final last = sessions.isEmpty ? null : parseDay(sessions.last.day);
    if (last == null) return 0;
    return weekFor(startDate, last);
  }

  LogEntry? logFor(String day) {
    for (final l in logs) {
      if (l.day == day) return l;
    }
    return null;
  }

  List<LogEntry> get logsNewestFirst =>
      [...logs]..sort((a, b) => b.day.compareTo(a.day));

  AppState copyWith({
    String? themeCode,
    String? localeCode,
    bool? onboarded,
    bool? disclaimerAccepted,
    TrainingPath? path,
    DateTime? start,
    List<String>? sessionTimes,
    bool? remindersOn,
    bool? audioCues,
    bool? vibrationCues,
    List<SessionRecord>? sessions,
    List<LogEntry>? logs,
  }) =>
      AppState(
        themeCode: themeCode ?? this.themeCode,
        localeCode: localeCode ?? this.localeCode,
        onboarded: onboarded ?? this.onboarded,
        disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
        path: path ?? this.path,
        start: start ?? this.start,
        sessionTimes: sessionTimes ?? this.sessionTimes,
        remindersOn: remindersOn ?? this.remindersOn,
        audioCues: audioCues ?? this.audioCues,
        vibrationCues: vibrationCues ?? this.vibrationCues,
        sessions: sessions ?? this.sessions,
        logs: logs ?? this.logs,
      );

  Map<String, dynamic> toJson() => {
        'themeCode': themeCode,
        'localeCode': localeCode,
        'onboarded': onboarded,
        'disclaimerAccepted': disclaimerAccepted,
        'path': path.name,
        'start': start?.toIso8601String(),
        'times': sessionTimes,
        'remindersOn': remindersOn,
        'audioCues': audioCues,
        'vibrationCues': vibrationCues,
        'sessions': sessions.map((s) => s.toJson()).toList(),
        'logs': logs.map((l) => l.toJson()).toList(),
      };

  static AppState fromJson(Map<String, dynamic> j) => AppState(
        themeCode: j['themeCode'] as String? ?? 'system',
        localeCode: j['localeCode'] as String? ?? 'system',
        onboarded: j['onboarded'] as bool? ?? false,
        disclaimerAccepted: j['disclaimerAccepted'] as bool? ?? false,
        path: TrainingPathX.fromId(j['path'] as String?),
        start: DateTime.tryParse(j['start'] as String? ?? ''),
        sessionTimes: ((j['times'] as List?) ?? const ['08:00', '13:00', '19:00'])
            .map((e) => '$e')
            .toList(),
        remindersOn: j['remindersOn'] as bool? ?? true,
        audioCues: j['audioCues'] as bool? ?? true,
        vibrationCues: j['vibrationCues'] as bool? ?? true,
        sessions: ((j['sessions'] as List?) ?? const [])
            .map((e) => SessionRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
        logs: ((j['logs'] as List?) ?? const [])
            .map((e) => LogEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class AppNotifier extends Notifier<AppState> {
  @override
  AppState build() {
    final raw = ref.read(prefsProvider).getString(_storeKey);
    if (raw == null || raw.isEmpty) return const AppState();
    try {
      return AppState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppState();
    }
  }

  Future<void> _save() async {
    await ref.read(prefsProvider).setString(_storeKey, jsonEncode(state.toJson()));
  }

  /// Replace everything with a restored backup. The caller reschedules the
  /// reminders, because only the screen has the words for them.
  Future<void> restoreFrom(AppState restored) async {
    state = restored;
    await _save();
  }

  Future<void> finishOnboarding({
    required TrainingPath path,
    required List<String> times,
  }) async {
    state = state.copyWith(
      onboarded: true,
      path: path,
      sessionTimes: times,
      start: state.start ?? DateTime.now(),
    );
    await _save();
  }

  Future<void> acceptDisclaimer() async {
    state = state.copyWith(disclaimerAccepted: true);
    await _save();
  }

  Future<void> setLocale(String code) async {
    state = state.copyWith(localeCode: code);
    await _save();
  }

  Future<void> setTheme(String code) async {
    state = state.copyWith(themeCode: code);
    await _save();
  }

  Future<void> setPath(TrainingPath path) async {
    state = state.copyWith(path: path);
    await _save();
  }

  Future<void> setTimes(List<String> times) async {
    state = state.copyWith(sessionTimes: times);
    await _save();
  }

  Future<void> setReminders(bool on) async {
    state = state.copyWith(remindersOn: on);
    await _save();
  }

  Future<void> setAudio(bool on) async {
    state = state.copyWith(audioCues: on);
    await _save();
  }

  Future<void> setVibration(bool on) async {
    state = state.copyWith(vibrationCues: on);
    await _save();
  }

  Future<void> restartProgramme() async {
    state = state.copyWith(start: DateTime.now());
    await _save();
  }

  /// A finished session is recorded once per slot per day: a repeated session
  /// never inflates adherence.
  Future<void> completeSession({
    required int slot,
    required int holdSeconds,
    required int contractions,
  }) async {
    final now = DateTime.now();
    final key = dayKey(now);
    if (state.sessions.any((s) => s.day == key && s.slot == slot)) return;
    state = state.copyWith(sessions: [
      ...state.sessions,
      SessionRecord(
        day: key,
        slot: slot,
        holdSeconds: holdSeconds,
        contractions: contractions,
      ),
    ]);
    await _save();
  }

  Future<void> saveLog({
    required int leaks,
    required int pads,
    required int urgency,
    required int pain,
    required String note,
  }) async {
    final key = dayKey(DateTime.now());
    final entry = LogEntry(
      day: key,
      leaks: leaks,
      pads: pads,
      urgency: urgency,
      pain: pain,
      note: note,
    );
    final rest = state.logs.where((l) => l.day != key).toList();
    state = state.copyWith(logs: [...rest, entry]);
    await _save();
  }

  Future<void> resetAll() async {
    state = const AppState(themeCode: 'system', localeCode: 'system');
    await _save();
  }
}

final appProvider = NotifierProvider<AppNotifier, AppState>(AppNotifier.new);
