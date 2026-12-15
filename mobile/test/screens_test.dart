import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:luyen_tranh_mobile/admin_page.dart';
import 'package:luyen_tranh_mobile/catalog.dart';
import 'package:luyen_tranh_mobile/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'account_fixture.dart';

void main() {
  testWidgets('Bốn tab mở được trên màn 320px', (tester) async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final account = await testAccount(signedIn: true);
    await tester.runAsync(() async {
      await tester.pumpWidget(LuyenTranhApp(account: account));
      await Catalog.load();
    });
    await tester.pumpAndSettle();
    if (find.text('Bỏ qua').evaluate().isNotEmpty) {
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
    }
    for (final (tab, text) in [
      ('Tiến độ', 'Chưa có lượt luyện'),
      ('Lên dây', 'Lên dây đàn'),
      ('Giới thiệu', 'Một chỗ để tự luyện đàn tranh'),
    ]) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(find.text(text, skipOffstage: false), findsOneWidget, reason: tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
    final scrollable = find.byType(Scrollable);
    for (final label in [
      'Đàn tranh trong đờn ca tài tử',
      '1906',
      'Marseille',
      '1911',
      'Sài Gòn',
      '2013',
      'HỒ SƠ UNESCO · 00733',
      'Đọc hồ sơ di sản',
    ]) {
      await tester.scrollUntilVisible(
        find.text(label).hitTestable(),
        200,
        scrollable: scrollable,
      );
      expect(find.text(label), findsOneWidget);
    }
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    String? openedSource;
    messenger.setMockMethodCallHandler(launcher, (call) async {
      if (call.method != 'launch') return false;
      openedSource = call.arguments['url'] as String;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
    await tester.tap(find.text('Đọc hồ sơ di sản'));
    await tester.pumpAndSettle();
    expect(
      openedSource,
      'https://ich.unesco.org/en/RL/art-of-don-ca-tai-tu-music-and-song-in-southern-viet-nam-00733',
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Thư viện').last);
      await tester.pump();
      await Catalog.load();
    });
    await tester.pumpAndSettle();
    final about = find.text('Về Tiếng Tranh');
    await tester.ensureVisible(about);
    await tester.tap(about);
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Chọn bài tập'));
      await tester.pump();
      await Catalog.load();
    });
    await tester.pumpAndSettle();
    expect(find.text('Bài tập gảy đơn').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Tài khoản lưu hồ sơ và kiểm tra mật khẩu hiện tại ở 320px', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'luyen-tranh.guide.library.v1': true,
    });
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final account = await testAccount(signedIn: true);
    await tester.runAsync(() async {
      await tester.pumpWidget(LuyenTranhApp(account: account));
      await Catalog.load();
    });
    await tester.pumpAndSettle();
    expect(find.text('Tiếng Tranh'), findsOneWidget);
    await tester.tap(find.byTooltip('Cài đặt tài khoản'));
    await tester.pumpAndSettle();
    expect(find.text('ban@example.com'), findsOneWidget);

    Finder field(String label) => find.widgetWithText(TextFormField, label);
    Future<void> tap(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tester.enterText(field('Tên người dùng'), 'Người tập đàn');
    await tester.enterText(field('Giới thiệu bản thân'), 'Đang tập dây Hò');
    await tap('Lưu trang cá nhân');
    expect(account.user?.userMetadata?['display_name'], 'Người tập đàn');
    expect(account.user?.userMetadata?['bio'], 'Đang tập dây Hò');
    expect(find.text('Đã lưu trang cá nhân.'), findsOneWidget);

    await tester.ensureVisible(field('Mật khẩu hiện tại'));
    await tester.enterText(field('Mật khẩu hiện tại'), 'wrong password');
    await tester.enterText(field('Mật khẩu mới'), 'LuyenTranh-test-updated');
    await tester.enterText(
      field('Nhập lại mật khẩu mới'),
      'different password',
    );
    await tap('Lưu mật khẩu');
    expect(find.text('Mật khẩu nhập lại chưa khớp.'), findsOneWidget);
    await tester.enterText(
      field('Nhập lại mật khẩu mới'),
      'LuyenTranh-test-updated',
    );
    await tap('Lưu mật khẩu');
    expect(find.text('Mật khẩu hiện tại chưa đúng.'), findsOneWidget);
    await tester.ensureVisible(field('Mật khẩu hiện tại'));
    await tester.enterText(
      field('Mật khẩu hiện tại'),
      'LuyenTranh-test-original',
    );
    await tap('Lưu mật khẩu');
    expect(find.text('Đã đổi mật khẩu.'), findsOneWidget);
    await tap('Đăng xuất');
    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Quản trị mở bằng token rồi xuất bản bài', (tester) async {
    final sent = <http.Request>[];
    final client = MockClient((request) async {
      sent.add(request);
      return http.Response('{}', 200);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: AdminPage(api: 'http://api.test/', client: client),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('token')), 'token-thu');
    await tester.tap(find.text('Mở quyền quản trị'));
    await tester.pumpAndSettle();
    for (final (name, text) in [
      ('title', 'Bài thử'),
      ('code', 'bai-thu'),
      ('source', 'Nhóm'),
      ('chart', 'Sol Đô/0.5 Mi+'),
    ]) {
      final field = find.byKey(ValueKey(name));
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
    }
    await tester.ensureVisible(find.text('Xuất bản bài tập'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xuất bản bài tập'));
    await tester.pumpAndSettle();
    expect(sent.last.url.toString(), 'http://api.test/api/catalog/songs');
    expect(sent.last.headers['Authorization'], 'Bearer token-thu');
    expect(jsonDecode(sent.last.body)['code'], 'bai-thu');
    expect(jsonDecode(sent.last.body)['chart'], 'Hò Xang/0.5 Cống+');
    expect(find.text('Đã xuất bản Bài thử.'), findsOneWidget);
  });
}
