import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:luyen_tranh_mobile/catalog.dart';
import 'package:luyen_tranh_mobile/practice/progress.dart';
import 'package:luyen_tranh_mobile/practice/scoring.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'account_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Đồng bộ lượt đàn tranh theo mã và phiên bản danh mục', () async {
    final previousPrefs = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previousPrefs);

    final account = await testAccount(signedIn: true);
    final catalog = await Catalog.load();
    final song = catalog.songs.singleWhere((song) => song.code == 'goi-day-ho');
    final section = song.sections.singleWhere(
      (section) => section.code == 'cau-1',
    );
    final instrument = catalog.instruments.first;
    final exercise = Exercise(song, section, instrument, 75);
    final score = Score(exercise)..advance(exercise.end + 0.01);
    final store = ProgressStore(account, 'https://api.test');
    final created = Completer<http.Request>();
    final uploaded = Completer<http.Request>();
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        created.complete(request);
        return http.Response('{"id":"practice-test"}', 201);
      }
      uploaded.complete(request);
      return http.Response('', 200);
    });

    await http.runWithClient(() async {
      final attempt = store.newAttempt(song, section, instrument, 75, exercise);
      attempt.start();

      final start = await created.future.timeout(const Duration(seconds: 3));
      expect(start.url.path, '/api/practice-sessions');
      expect(jsonDecode(start.body), {
        'songVersion': 'goi-day-ho:1',
        'instrumentConfigVersion': 'dan-tranh:1',
        'segment': 'cau-1',
        'tempoPercent': 75,
      });

      await attempt.save(score);
      final result = await uploaded.future.timeout(const Duration(seconds: 3));
      expect(result.method, 'PUT');
      expect(result.url.path, '/api/practice-sessions/practice-test/result');
      expect(jsonDecode(result.body), {'measures': score.measureScores()});
    }, () => client);
  });
}
