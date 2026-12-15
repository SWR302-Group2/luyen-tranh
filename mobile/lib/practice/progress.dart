import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../account_session.dart';
import '../catalog.dart';
import 'scoring.dart';

typedef Attempt = ({
  String title,
  String section,
  String instrument,
  int tempo,
  DateTime at,
  int rhythm,
  int pitch,
  Map<String, int>? coaching,
});

class ProgressStore {
  ProgressStore([
    this.account,
    this._api = const String.fromEnvironment('LUYEN_TRANH_API_URL'),
  ]);

  final AccountSession? account;
  final String _api;
  late final _prefs = SharedPreferencesAsync();
  static const _attempt = 'luyen-tranh.attempt.v1.';
  static const _calibration = 'luyen-tranh.calibration.v1.';
  static const _audioInput = 'luyen-tranh.audio-input.v1';

  Future<String> audioInput() async =>
      await _prefs.getString(_audioInput) ?? '';

  Future<void> saveAudioInput(String input) =>
      _prefs.setString(_audioInput, input);

  Future<int?> offsetFor(String input) async {
    final value = await _prefs.getInt('$_calibration$input');
    return value != null && value.abs() <= 250 ? value : null;
  }

  Future<void> saveOffset(String input, int offset) =>
      _prefs.setInt('$_calibration$input', offset);

  ({
    Exercise exercise,
    void Function() start,
    Future<void> Function(Score) save,
  })
  newAttempt(
    Song song,
    Section section,
    Instrument instrument,
    int tempo,
    Exercise exercise,
  ) {
    final at = DateTime.now();
    final id =
        '${at.microsecondsSinceEpoch}.${Random.secure().nextInt(0x7fffffff)}';
    final key = '$_attempt$id';
    final owner = account?.user?.id;
    Future<String?>? registration;
    return (
      exercise: exercise,
      start: () {
        if (owner != null &&
            instrument.code == 'dan-tranh' &&
            (tempo == 75 || tempo == 100)) {
          registration = _register(owner, song, section, instrument, tempo);
        }
      },
      save: (score) async {
        final summary = score.summarize();
        final row = <String, Object?>{
          'title': song.title,
          'version': '${song.code}:${song.version}',
          'owner': owner,
          'section': section.name,
          'instrument': instrument.name,
          'tempo': tempo,
          'at': at.toUtc().toIso8601String(),
          'rhythm': percent(summary.rhythmCorrect, summary.total),
          'pitch': percent(summary.pitchCorrect, summary.total),
          'coaching': {
            'total': summary.total,
            'rhythmCorrect': summary.rhythmCorrect,
            'pitchCorrect': summary.pitchCorrect,
            'missed': summary.missed,
            'extras': summary.extras,
          },
        };
        await _prefs.setString(key, jsonEncode(row));
        final pending = registration;
        if (owner != null && pending != null) {
          unawaited(
            _finishRegistration(
              key,
              row,
              owner,
              pending,
              score.measureScores(),
            ),
          );
        }
      },
    );
  }

  Uri _uri([String path = '/api/practice-sessions']) =>
      Uri.parse('${_api.replaceFirst(RegExp(r'/+$'), '')}$path');

  Map<String, String>? _headers(String owner) {
    final token = account?.accessToken;
    if (_api.isEmpty || token == null || account?.user?.id != owner) {
      return null;
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<String?> _register(
    String owner,
    Song song,
    Section section,
    Instrument instrument,
    int tempo,
  ) async {
    final headers = _headers(owner);
    if (headers == null) return null;
    try {
      final response = await http
          .post(
            _uri(),
            headers: headers,
            body: jsonEncode({
              'songVersion': '${song.code}:${song.version}',
              'instrumentConfigVersion':
                  '${instrument.code}:${instrument.version}',
              'segment': section.code,
              'tempoPercent': tempo,
            }),
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 201
          ? (jsonDecode(response.body) as Map)['id'] as String
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> _finishRegistration(
    String key,
    Map<String, Object?> row,
    String owner,
    Future<String?> pending,
    List<Map<String, int>> measures,
  ) async {
    try {
      final id = await pending;
      if (id == null) return;
      row['remoteId'] = id;
      row['measures'] = measures;
      await _prefs.setString(key, jsonEncode(row));
      await _sync(key, row, owner);
    } catch (_) {
      // Local history already contains the completed attempt.
    }
  }

  Future<void> _sync(String key, Map row, String owner) async {
    final headers = _headers(owner);
    if (headers == null ||
        row['remoteId'] is! String ||
        row['measures'] is! List) {
      return;
    }
    try {
      final id = Uri.encodeComponent(row['remoteId'] as String);
      final response = await http
          .put(
            _uri('/api/practice-sessions/$id/result'),
            headers: headers,
            body: jsonEncode({'measures': row['measures']}),
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        row.remove('measures');
        await _prefs.setString(key, jsonEncode(row));
      }
    } catch (_) {
      // Retry with the same server-issued ID on the next progress view.
    }
  }

  Future<List<Attempt>> history() async {
    final rows = await _prefs.getAll();
    final results = <Attempt>[];
    final owner = account?.user?.id;
    final synced = <String>{};
    final pending = <Future<void>>[];
    for (final entry in rows.entries) {
      final raw = entry.value;
      if (!entry.key.startsWith(_attempt) || raw is! String) continue;
      try {
        final row = jsonDecode(raw);
        if (row case {
          'title': String title,
          'section': String section,
          'instrument': String instrument,
          'tempo': int tempo,
          'at': String timestamp,
          'rhythm': int rhythm,
          'pitch': int pitch,
        }) {
          if (row['owner'] != null && row['owner'] != owner) continue;
          final at = DateTime.tryParse(timestamp)?.toLocal();
          if (at == null ||
              tempo < minTempo ||
              tempo > maxTempo ||
              rhythm < 0 ||
              rhythm > 100 ||
              pitch < 0 ||
              pitch > 100) {
            continue;
          }
          results.add((
            title: title,
            section: section,
            instrument: instrument,
            tempo: tempo,
            at: at,
            rhythm: rhythm,
            pitch: pitch,
            coaching: switch (row['coaching']) {
              {
                'total': int total,
                'rhythmCorrect': int rhythmCorrect,
                'pitchCorrect': int pitchCorrect,
                'missed': int missed,
                'extras': int extras,
              } =>
                {
                  'total': total,
                  'rhythmCorrect': rhythmCorrect,
                  'pitchCorrect': pitchCorrect,
                  'missed': missed,
                  'extras': extras,
                },
              _ => null,
            },
          ));
          if (row['remoteId'] case String id) {
            synced.add(id);
            if (owner != null && row['measures'] != null) {
              pending.add(_sync(entry.key, row, owner));
            }
          }
        }
      } on FormatException {
        continue;
      }
    }
    final headers = owner == null ? null : _headers(owner);
    if (headers != null) {
      await Future.wait(pending);
      try {
        final response = await http
            .get(_uri('/api/practice-sessions?limit=100'), headers: headers)
            .timeout(const Duration(seconds: 4));
        if (response.statusCode == 200 && account?.user?.id == owner) {
          final remote = (jsonDecode(utf8.decode(response.bodyBytes)) as List)
              .cast<Map>()
              .where((row) => !synced.contains(row['id']))
              .toList();
          if (remote.isNotEmpty) {
            final catalog = await Catalog.load();
            for (final row in remote) {
              final code = (row['songVersion'] as String).split(':').first;
              final song = catalog.songs
                  .where((item) => item.code == code)
                  .firstOrNull;
              final section = song?.sections
                  .where((item) => item.code == row['segment'])
                  .firstOrNull;
              final total = row['targetNoteCount'] as int;
              final rhythm = row['onTimeNoteCount'] as int;
              final pitch = row['inPitchNoteCount'] as int;
              results.add((
                title: song?.title ?? code,
                section: section?.name ?? row['segment'] as String,
                instrument: 'Đàn tranh',
                tempo: row['tempoPercent'] as int,
                at: DateTime.parse(row['startedAt'] as String).toLocal(),
                rhythm: percent(rhythm, total),
                pitch: percent(pitch, total),
                coaching: {
                  'total': total,
                  'rhythmCorrect': rhythm,
                  'pitchCorrect': pitch,
                  'missed': row['missedNoteCount'] as int,
                  'extras': row['extraNoteCount'] as int,
                },
              ));
            }
          }
        }
      } catch (_) {
        // Keep local attempts visible when the server is unavailable.
      }
    }
    return results..sort((a, b) => b.at.compareTo(a.at));
  }
}
