import 'package:material_ui/material_ui.dart';

import 'account_page.dart';
import 'account_session.dart';
import 'admin_page.dart';
import 'auth_page.dart';
import 'catalog.dart';
import 'guide.dart';
import 'intro_page.dart';
import 'practice/practice_page.dart';
import 'practice/progress.dart';
import 'progress_page.dart';
import 'tuner/tuner_page.dart';
import 'widgets.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final account = AccountSession.fromEnvironment();
  await account.restore();
  runApp(LuyenTranhApp(account: account));
}

class LuyenTranhApp extends StatelessWidget {
  const LuyenTranhApp({super.key, required this.account});

  final AccountSession account;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(seedColor: const Color(0xff244d3d))
        .copyWith(
          primary: jade,
          primaryContainer: mint,
          onPrimaryContainer: jadeDeep,
          surface: surface,
          onSurface: const Color(0xff202c26),
          onSurfaceVariant: const Color(0xff535e54),
          outlineVariant: line,
        );
    final theme = ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: paper,
    );
    const display = 'Playfair Display';
    // Theme thành phần, thêm phông tiêu đề.
    final themed = appTheme(theme).copyWith(
      textTheme: theme.textTheme.copyWith(
        headlineMedium: theme.textTheme.headlineMedium!.copyWith(
          fontFamily: display,
          fontWeight: FontWeight.w600,
        ),
        headlineSmall: theme.textTheme.headlineSmall!.copyWith(
          fontFamily: display,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    return ListenableBuilder(
      listenable: account,
      builder: (context, _) {
        final signedIn = account.user != null;
        return MaterialApp(
          // Reset the navigator when the session ends so old lessons close too.
          key: ValueKey(signedIn),
          title: 'Tiếng Tranh',
          debugShowCheckedModeBanner: false,
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: themed,
          home: signedIn ? _Home(account: account) : AuthPage(account: account),
        );
      },
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({required this.account});

  final AccountSession account;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  late Future<Catalog> _catalog = Catalog.load();
  late final _store = ProgressStore(widget.account);
  final _search = TextEditingController();
  final _startGuide = GlobalKey();
  int _tab = 0;
  int _length = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        children: [
          Image.asset(
            'assets/bridges.png',
            width: 30,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              'Tiếng Tranh',
              style: serif(22),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Cài đặt tài khoản',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => AccountPage(account: widget.account),
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (index) => setState(() => _tab = index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.library_music_outlined),
          label: 'Thư viện',
        ),
        NavigationDestination(
          icon: Icon(Icons.insights_outlined),
          label: 'Tiến độ',
        ),
        NavigationDestination(icon: Icon(Icons.tune), label: 'Lên dây'),
        NavigationDestination(
          icon: Icon(Icons.auto_stories_outlined),
          label: 'Giới thiệu',
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: Center(
        child: SizedBox(
          width: 700,
          child: switch (_tab) {
            1 => ProgressPage(
              store: _store,
              onChoose: _showLibrary,
              account: widget.account,
            ),
            2 => const DetectorPage(),
            3 => IntroPage(
              onChoose: _showLibrary,
              onAdmin: () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(builder: (_) => const AdminPage()),
              ),
            ),
            _ => FutureBuilder<Catalog>(
              future: _catalog,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Chưa mở được thư viện bài tập.'),
                        TextButton(
                          onPressed: () =>
                              setState(() => _catalog = Catalog.load()),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Đang mở thư viện',
                    ),
                  );
                }
                return _library(snapshot.data!);
              },
            ),
          },
        ),
      ),
    ),
  );

  void _showLibrary() => setState(() => _tab = 0);

  void _openLesson(Catalog catalog, Song song) {
    if (!mounted || widget.account.user == null) return;
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PracticePage(
          song: song,
          instruments: catalog.instruments,
          store: _store,
        ),
      ),
    );
  }

  Widget _library(Catalog catalog) {
    if (catalog.songs.isEmpty) {
      return const Center(child: Text('Thư viện chưa có bài công khai.'));
    }
    final theme = Theme.of(context);
    final term = _searchKey(_search.text.trim());
    final songs = catalog.songs.where(
      (song) =>
          _searchKey(song.title).contains(term) &&
          (term.isNotEmpty ||
              _length == 0 ||
              (song.bars > 8) == (_length == 2)),
    );
    return ListView(
      key: const PageStorageKey('library'),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
      children: [
        Semantics(
          header: true,
          child: Text('Tự tập đàn tranh', style: serif(38)),
        ),
        const SizedBox(height: 10),
        const Text(
          'Chọn bài, nghe mẫu rồi gảy theo từng đoạn. Tập với micro để biết nốt nào cần tập lại.',
          style: TextStyle(color: muted, height: 1.5),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            FilledButton.icon(
              key: _startGuide,
              onPressed: () => _openLesson(catalog, catalog.songs.first),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Bắt đầu luyện'),
            ),
            TextButton(
              onPressed: () => setState(() => _tab = 3),
              child: const Text('Về Tiếng Tranh'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Image.asset(
          'assets/web/dien-tau-dan-tranh.webp',
          height: MediaQuery.sizeOf(context).height < 740 ? 72 : 144,
          width: double.infinity,
          fit: BoxFit.cover,
          semanticLabel: 'Nhạc công đang gảy đàn tranh',
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Bài tập gảy đơn',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
            ),
            GuideLauncher(
              name: 'library',
              finishLabel: 'Mở bài này',
              onFinish: () => _openLesson(catalog, catalog.songs.first),
              steps: [
                (
                  target: _startGuide,
                  title: 'Mở bài tập đầu tiên',
                  detail: 'Bấm Bắt đầu luyện để mở bài đầu, hoặc chọn một bài trong thư viện bên dưới.',
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Tìm bài tập',
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Xóa tìm kiếm',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_search.clear),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (term.isEmpty) ...[
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Tất cả')),
              ButtonSegment(value: 1, label: Text('Bài ngắn')),
              ButtonSegment(value: 2, label: Text('Bài dài')),
            ],
            selected: {_length},
            showSelectedIcon: false,
            onSelectionChanged: (value) =>
                setState(() => _length = value.single),
          ),
          const SizedBox(height: 12),
        ],
        if (songs.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text('Chưa tìm thấy bài tập phù hợp.'),
          ),
        for (final song in songs)
          Panel(
            padding: 0,
            child: ListTile(
              onTap: () => _openLesson(catalog, song),
              contentPadding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
              // Khung đúng tỉ lệ ảnh 480×228 để không bị cắt.
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: Image.asset(
                  _songArt.contains(song.code)
                      ? 'assets/songs/${song.code}.png'
                      : 'assets/web/lesson-rhythm.webp',
                  width: 101,
                  height: 48,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              ),
              title: Text(song.title, style: serif(17)),
              subtitle: Text(
                '${song.bpm} BPM · ${song.beatsPerBar}/4 · ${song.bars} ô',
              ),
              trailing: const Icon(Icons.chevron_right),
            ),
          ),
      ],
    );
  }
}

// Mỗi bài thử nghiệm có minh họa theo tên; bài thêm sau dùng ảnh cây đàn.
const _songArt = {
  'goi-day-ho',
  'qua-nhip-cau',
  'cau-hat-dong-que',
  'nhip-mai-cheo',
  'tieng-trong-lang',
  'som-mai-ben-song',
  'hoi-mua-gat',
  'ly-cay-da',
};

String _searchKey(String value) {
  var key = value.toLowerCase().replaceAll(RegExp('[\u0300-\u036f]'), '');
  const letters = {
    'a': 'àáảãạăằắẳẵặâầấẩẫậ',
    'e': 'èéẻẽẹêềếểễệ',
    'i': 'ìíỉĩị',
    'o': 'òóỏõọôồốổỗộơờớởỡợ',
    'u': 'ùúủũụưừứửữự',
    'y': 'ỳýỷỹỵ',
    'd': 'đ',
  };
  for (final entry in letters.entries) {
    key = key.replaceAll(RegExp('[${entry.value}]'), entry.key);
  }
  return key;
}
