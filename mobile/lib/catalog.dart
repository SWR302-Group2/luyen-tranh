import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'ly_cay_da.dart';

typedef _Row = Map<String, Object?>;

const _solfege = [
  'Đô',
  'Đô#',
  'Rê',
  'Rê#',
  'Mi',
  'Fa',
  'Fa#',
  'Sol',
  'Sol#',
  'La',
  'La#',
  'Si',
];
const _letters = [
  'C',
  'C#',
  'D',
  'D#',
  'E',
  'F',
  'F#',
  'G',
  'G#',
  'A',
  'A#',
  'B',
];

int _midi(double hz) => (69 + 12 * math.log(hz / 440) / math.ln2).round();

/// Số thứ tự dây, 1 là dây trầm nhất. Nốt Fa nhấn trên dây Mi trầm.
int stringNumber(Instrument instrument, double hz) {
  final strings = [
    for (final entry in instrument.pitches.entries)
      if (entry.key.$1 != 'fa') entry.value,
  ];
  return strings.where((string) => string <= hz + 0.5).length;
}

/// Tên nốt Đô Rê Mi theo cao độ thật của dây.
String solfege(double hz) => _solfege[_midi(hz) % 12];

/// Ký hiệu quốc tế kèm quãng, ví dụ G4.
String letterName(double hz) {
  final midi = _midi(hz);
  return '${_letters[midi % 12]}${midi ~/ 12 - 1}';
}

/// 17 dây Sol La Đô Rê Mi (Hò Xự Xang Xê Cống), từ Sol3 đến La6.
/// Danh mục backend còn ghi 15 dây Đô Rê Fa Sol La.
const danTranh17 = {
  ('ho', -1): 195.998,
  ('xu', -1): 220.0,
  ('xang', -1): 261.626,
  ('xe', -1): 293.665,
  ('cong', -1): 329.628,
  ('ho', 0): 391.995,
  ('xu', 0): 440.0,
  ('xang', 0): 523.251,
  ('xe', 0): 587.33,
  ('cong', 0): 659.255,
  ('ho', 1): 783.991,
  ('xu', 1): 880.0,
  ('xang', 1): 1046.502,
  ('xe', 1): 1174.659,
  ('cong', 1): 1318.51,
  ('ho', 2): 1567.982,
  ('xu', 2): 1760.0,
};

typedef Note = ({
  String id,
  int bar,
  double beat,
  double length,
  String? symbol,
  int octave,
});
typedef Section = ({String code, String name, int firstBar, int lastBar});

class Instrument {
  const Instrument(
    this.id,
    this.name,
    this.pitches,
    this.reference, {
    required this.code,
    required this.version,
  });

  final String id;
  final String code;
  final int version;
  final String name;
  final Map<(String, int), double> pitches;
  final (String symbol, int octave) reference;
}

class Song {
  const Song({
    required this.code,
    required this.title,
    required this.version,
    required this.bpm,
    required this.beatsPerBar,
    required this.bars,
    required this.sections,
    required this.notes,
    required this.gradedInstruments,
  });

  final String code;
  final String title;
  final int version;
  final int bpm;
  final int beatsPerBar;
  final int bars;
  final List<Section> sections;
  final List<Note> notes;
  final Set<String> gradedInstruments;
}

class Catalog {
  const Catalog(this.songs, this.instruments);

  final List<Song> songs;
  final List<Instrument> instruments;

  static Future<Catalog> load() async {
    final raw = await rootBundle.loadString(
      'packages/luyen_tranh_catalog/PrototypeV1.json',
    );
    final data = jsonDecode(raw) as _Row;
    List<_Row> rows(String name) => (data[name] as List).cast<_Row>();
    final notes = rows('notes');
    final sections = rows('segments');
    final pairs = rows('song_version_configs');
    final mappings = rows('string_mappings');
    final versions = rows('song_versions')
        .where((row) => row['status'] == 'published');
    final songs = <Song>[];
    for (final song in rows('songs')) {
      final published =
          versions.where((row) => row['song_id'] == song['id']).toList()..sort(
            (a, b) => (b['version'] as int).compareTo(a['version'] as int),
          );
      if (published.isEmpty) continue;
      final version = published.first;
      final id = version['id'];
      songs.add(
        Song(
          code: song['code'] as String,
          title: song['title'] as String,
          version: version['version'] as int,
          bpm: version['tempo_bpm'] as int,
          beatsPerBar: version['beats_per_bar'] as int,
          bars: version['measure_count'] as int,
          sections: sections
              .where((row) => row['song_version_id'] == id)
              .map(
                (row) => (
                  code: row['code'] as String,
                  name: row['label'] as String,
                  firstBar: row['start_measure'] as int,
                  lastBar: row['end_measure'] as int,
                ),
              )
              .toList(),
          notes:
              notes
                  .where((row) => row['song_version_id'] == id)
                  .map(
                    (row) => (
                      id: row['code'] as String,
                      bar: row['measure'] as int,
                      beat: (row['beat_start'] as num).toDouble(),
                      length: (row['duration_beats'] as num).toDouble(),
                      symbol: row['symbol'] as String?,
                      octave: row['octave'] as int? ?? 0,
                    ),
                  )
                  .toList()
                ..sort(
                  (a, b) => a.bar == b.bar
                      ? a.beat.compareTo(b.beat)
                      : a.bar.compareTo(b.bar),
                ),
          gradedInstruments: pairs
              .where(
                (row) =>
                    row['song_version_id'] == id &&
                    row['status'] == 'published',
              )
              .map((row) => row['instrument_config_id'] as String)
              .toSet(),
        ),
      );
    }

    final instrumentCodes = {
      for (final instrument in rows('instruments'))
        instrument['id']: instrument['code'] as String,
    };
    final instruments = rows('instrument_configs').map((row) {
      final id = row['id'] as String;
      final strings = mappings.where(
        (entry) => entry['instrument_config_id'] == id,
      );
      final reference = strings.singleWhere(
        (entry) => entry['is_reference'] == true,
      );
      final name = row['name'] as String;
      return Instrument(
        id,
        name,
        name == 'Đàn tranh'
            ? {...danTranh17, ('fa', -1): 349.228}
            : {
                ('fa', -1): 349.228,
                for (final entry in strings)
                  (entry['symbol'] as String, entry['octave'] as int):
                      (entry['target_hz'] as num).toDouble(),
              },
        (reference['symbol'] as String, reference['octave'] as int),
        code: instrumentCodes[row['instrument_id']]!,
        version: row['version'] as int,
      );
    }).toList();
    if (songs.isEmpty || instruments.isEmpty) {
      throw const FormatException('Danh mục bài tập trống');
    }
    final localLesson = lyCayDa(instruments.first.id);
    songs.add(localLesson);
    final available = {for (final song in songs) song.code: song};
    const snapshot = String.fromEnvironment('LUYEN_TRANH_CATALOG_JSON');
    if (snapshot.isNotEmpty) {
      for (final song in _published(snapshot, instruments.first.id)) {
        available[song.code] = song;
      }
    }
    const endpoint = String.fromEnvironment('LUYEN_TRANH_API_URL');
    if (endpoint.isNotEmpty) {
      try {
        final url = Uri.parse(
          '${endpoint.replaceFirst(RegExp(r'/+$'), '')}/api/catalog/songs',
        );
        final response = await http
            .get(url)
            .timeout(const Duration(seconds: 3));
        if (response.statusCode == 200) {
          final body = utf8.decode(response.bodyBytes);
          final published = _published(body, instruments.first.id);
          if (!published.any((song) => song.code == localLesson.code)) {
            published.add(localLesson);
          }
          return Catalog(published, instruments);
        }
      } catch (_) {
        // Mở thư viện đóng gói khi điện thoại mất kết nối tới API.
      }
    }
    return Catalog(available.values.toList(), instruments);
  }

  static List<Song> _published(String raw, String danTranh) =>
      (jsonDecode(raw) as List).cast<_Row>().map((song) {
        return Song(
          code: song['id'] as String,
          title: song['title'] as String,
          version: song['version'] as int,
          bpm: song['bpm'] as int,
          beatsPerBar: song['beatsPerBar'] as int,
          bars: song['bars'] as int,
          gradedInstruments: {if (song['graded'] == true) danTranh},
          sections: (song['sections'] as List)
              .cast<_Row>()
              .map(
                (row) => (
                  code: row['id'] as String,
                  name: row['name'] as String,
                  firstBar: row['firstBar'] as int,
                  lastBar: row['lastBar'] as int,
                ),
              )
              .toList(),
          notes: (song['notes'] as List)
              .cast<_Row>()
              .map(
                (row) => (
                  id: row['id'] as String,
                  bar: row['bar'] as int,
                  beat: (row['beat'] as num).toDouble(),
                  length: (row['length'] as num).toDouble(),
                  symbol: row['symbol'] as String?,
                  octave: row['octave'] as int? ?? 0,
                ),
              )
              .toList(),
        );
      }).toList();
}
