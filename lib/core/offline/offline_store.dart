import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../api/api_exception.dart';

/// The last `/me` and agenda on this device, so the app opens without
/// internet. A copy to read, never a queue of things to send.
///
/// One JSON file per copy in the cache folder of the app: iOS and Android keep
/// that out of backups and may empty it when the device is full. Anything
/// wrong with a file (damaged, from another app version) means: no copy.
///
/// Synchronous on purpose: the files are small, and this way a copy can never
/// be written after [clear].
class OfflineStore {
  OfflineStore(this._dir);

  /// `null` = keep nothing (tests, or no cache folder).
  final Directory? _dir;

  static const int _version = 1;

  int _session = 0;

  /// Take this before a request and give it to [save]: an answer that comes in
  /// after logging out or switching accounts is then not kept.
  int get session => _session;

  File? _file(String name) {
    final dir = _dir;
    return dir == null ? null : File('${dir.path}/$name.json');
  }

  /// [at] is when the server sent it.
  void save(
    String name,
    Map<String, dynamic> body, {
    required int session,
    required DateTime at,
  }) {
    final file = _file(name);
    if (file == null || session != _session) return;
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        jsonEncode({
          'v': _version,
          'at': at.toUtc().toIso8601String(),
          'body': body,
        }),
      );
    } on Object {
      // Disk full: then there is no copy.
    }
  }

  /// The copy, or `null` when there is none that can be read.
  ({T value, DateTime at})? read<T>(
    String name,
    T Function(Map<String, dynamic> body) parse,
  ) {
    final file = _file(name);
    if (file == null) return null;
    try {
      if (!file.existsSync()) return null;
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      if (json['v'] != _version) return null;
      return (
        value: parse(json['body'] as Map<String, dynamic>),
        at: DateTime.parse(json['at'] as String).toLocal(),
      );
    } on Object {
      return null;
    }
  }

  /// Removes every copy that is not in [names].
  void keepOnly(Set<String> names) {
    final dir = _dir;
    if (dir == null) return;
    try {
      if (!dir.existsSync()) return;
      final keep = {for (final name in names) '$name.json'};
      for (final file in dir.listSync()) {
        if (!keep.contains(file.uri.pathSegments.last)) file.deleteSync();
      }
    } on Object {
      // Tried again at the next `/me`.
    }
  }

  /// Someone logs out or in: nothing of the previous account stays behind.
  void clear() {
    _session++;
    keepOnly(const {});
  }
}

/// `main` puts the real folder in; without it nothing is kept.
final offlineStoreProvider = Provider<OfflineStore>(
  (ref) => OfflineStore(null),
);

/// The store of the real app.
Future<OfflineStore> openOfflineStore() async {
  try {
    final cache = await getApplicationCacheDirectory();
    return OfflineStore(Directory('${cache.path}/offline'));
  } on Object {
    return OfflineStore(null);
  }
}

/// How long to wait for the server before showing the copy.
@visibleForTesting
const Duration offlinePatience = Duration(seconds: 3);

/// The answer to [fetch], or [copy] when there is no connection or a very slow
/// one. An answer that still comes in later goes to [onLate].
Future<({T value, DateTime? at})> freshOrCopy<T>(
  Future<T> fetch, {
  required ({T value, DateTime at})? copy,
  required void Function(T fresh) onLate,
}) async {
  if (copy == null) return (value: await fetch, at: null);
  try {
    return (value: await fetch.timeout(offlinePatience), at: null);
  } on NetworkException {
    return (value: copy.value, at: copy.at);
  } on TimeoutException {
    unawaited(
      // A turn later, so the copy is on screen before it is replaced.
      fetch.then((fresh) => Future(() => onLate(fresh))).catchError((_) {}),
    );
    return (value: copy.value, at: copy.at);
  }
}
