import 'dart:convert';

import '../state/app_state.dart';

/// The backup file: everything this app knows about a person, in one document.
///
/// There is no account and no server, so this file is the only way the
/// twelve-week record survives a lost phone. It carries a schema number, and
/// that number is the version gate: a file written by a newer version of the
/// app is refused with a sentence a person can act on, rather than half-read
/// into a diary that is quietly wrong. A file from an older version is
/// migrated forward here.
const int backupSchemaVersion = 1;
const String backupFormatId = 'pelvicfloortrainer.backup';

/// Two megabytes is far more than twelve weeks of sessions and logs, and it
/// keeps a stray paste from becoming a hang.
const int backupMaxBytes = 2 * 1024 * 1024;

/// Why a file was refused. The screen turns each of these into one sentence.
enum BackupProblem {
  /// Not this app's backup, or not a document at all.
  notBackup,

  /// Written by a newer version of the app than this one understands.
  newerVersion,

  /// Too large to be a real backup.
  tooLarge,
}

class BackupRead {
  const BackupRead.restored(AppState this.state)
      : problem = null,
        newerVersion = null;

  const BackupRead.refused(this.problem, {this.newerVersion}) : state = null;

  final AppState? state;
  final BackupProblem? problem;

  /// The schema in the file, when it was refused for being newer.
  final int? newerVersion;

  bool get ok => state != null;
}

/// The document to write out. Indented on purpose: a person may open it.
String writeBackup(AppState state, {DateTime? now}) =>
    const JsonEncoder.withIndent(' ').convert({
      'format': backupFormatId,
      'schema': backupSchemaVersion,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'state': state.toJson(),
    });

/// Read a backup back. Never throws: every failure is a refusal with a reason.
BackupRead readBackup(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const BackupRead.refused(BackupProblem.notBackup);
  if (trimmed.length > backupMaxBytes) {
    return const BackupRead.refused(BackupProblem.tooLarge);
  }

  Object? decoded;
  try {
    decoded = jsonDecode(trimmed);
  } catch (_) {
    return const BackupRead.refused(BackupProblem.notBackup);
  }
  if (decoded is! Map<String, dynamic>) {
    return const BackupRead.refused(BackupProblem.notBackup);
  }
  if (decoded['format'] != backupFormatId) {
    return const BackupRead.refused(BackupProblem.notBackup);
  }
  final schema = decoded['schema'];
  if (schema is! int || schema < 1) {
    return const BackupRead.refused(BackupProblem.notBackup);
  }

  // The gate itself: a newer file is refused, never half-read.
  if (schema > backupSchemaVersion) {
    return BackupRead.refused(BackupProblem.newerVersion, newerVersion: schema);
  }

  final raw = decoded['state'];
  if (raw is! Map<String, dynamic>) {
    return const BackupRead.refused(BackupProblem.notBackup);
  }
  try {
    // Schema 1 is the current shape. When a schema 2 exists, its migration
    // goes here, before the state is read, so an old file keeps working.
    final state = AppState.fromJson(_migrate(raw, schema));
    return BackupRead.restored(state);
  } catch (_) {
    return const BackupRead.refused(BackupProblem.notBackup);
  }
}

/// Bring an older document forward to the current shape.
Map<String, dynamic> _migrate(Map<String, dynamic> state, int schema) {
  final out = Map<String, dynamic>.from(state);
  // Nothing to do for schema 1: it is the current shape. The switch stays so
  // the next version has one obvious place to add its step.
  switch (schema) {
    case 1:
      break;
  }
  return out;
}
