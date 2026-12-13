// Renders Otzaria Lite's main screens to PNG files for visual review.
// Run: flutter test test/lite --update-goldens  (images land in test/lite/goldens)

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_settings_screens/flutter_settings_screens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otzaria/library/models/library.dart';
import 'package:otzaria/library/view/library_browser.dart';
import 'package:otzaria/lite/lite_theme.dart';
import 'package:otzaria/models/books.dart';

class _MemoryCache extends CacheProvider {
  final Map<String, dynamic> _m = {};
  @override
  Future<void> init() async {}
  @override
  bool? getBool(String key, {bool? defaultValue}) => _m[key] ?? defaultValue;
  @override
  double? getDouble(String key, {double? defaultValue}) =>
      _m[key] ?? defaultValue;
  @override
  int? getInt(String key, {int? defaultValue}) => _m[key] ?? defaultValue;
  @override
  String? getString(String key, {String? defaultValue}) =>
      _m[key] ?? defaultValue;
  @override
  Future<void> setBool(String key, bool? value) async => _m[key] = value;
  @override
  Future<void> setDouble(String key, double? value) async => _m[key] = value;
  @override
  Future<void> setInt(String key, int? value) async => _m[key] = value;
  @override
  Future<void> setString(String key, String? value) async => _m[key] = value;
  @override
  Future<void> setObject<T>(String key, T? value) async => _m[key] = value;
  @override
  bool containsKey(String key) => _m.containsKey(key);
  @override
  Set getKeys() => _m.keys.toSet();
  @override
  Future<void> remove(String key) async => _m.remove(key);
  @override
  Future<void> removeAll() async => _m.clear();
  @override
  T? getValue<T>(String key, {T? defaultValue}) =>
      (_m[key] as T?) ?? defaultValue;
}

Future<void> _loadFont(String family, String path) async {
  final bytes = await File(path).readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Category _cat(String title, Category parent,
    {List<Book> books = const [], int order = 999}) {
  final c = Category(
      title: title,
      description: '',
      shortDescription: '',
      order: order,
      subCategories: [],
      books: [],
      parent: parent);
  for (final b in books) {
    c.books.add(b);
  }
  parent.subCategories.add(c);
  return c;
}

TextBook _book(String t, {String? author}) =>
    TextBook(title: t, author: author ?? '');

late Library library;
late Category tanakh;

void _buildLibrary() {
  library = Library(categories: []);
  tanakh = _cat('תנך', library, order: 1);
  _cat('תורה', tanakh, order: 1, books: [
    _book('בראשית'),
    _book('שמות'),
    _book('ויקרא'),
    _book('במדבר'),
    _book('דברים'),
  ]);
  _cat('נביאים', tanakh, order: 2,
      books: [_book('יהושע'), _book('שופטים'), _book('שמואל א')]);
  final mefarshim = _cat('מפרשים', tanakh, order: 9);
  _cat('רש״י', mefarshim, books: [_book('רש״י על בראשית')]);
  _cat('משנה', library, order: 2);
  _cat('תלמוד בבלי', library, order: 3);
  final halacha = _cat('הלכה', library, order: 4);
  _cat('שולחן ערוך', halacha,
      books: [_book('שולחן ערוך, אורח חיים', author: 'ר׳ יוסף קארו')]);
  _cat('קבלה', library, order: 7);
  _cat('ספרי מוסר', library, order: 8);
  _cat('שות', library, order: 5);
  _cat('חסידות', library, order: 6);
}

Widget _app(Widget body, {required Brightness brightness}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: const Locale('he', 'IL'),
    supportedLocales: const [Locale('he', 'IL')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    theme: buildLiteTheme(brightness, Colors.brown),
    home: body,
  );
}

Widget _libraryPage(Category current) => Scaffold(
      appBar: AppBar(
        leading: isLibraryRoot(current)
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: 'חזרה לתיקייה הקודמת',
                onPressed: () {}),
        titleSpacing: isLibraryRoot(current) ? 16 : 0,
        title: LibraryBreadcrumb(category: current, onOpenCategory: (_) {}),
      ),
      body: LibraryFolderView(
          category: current, onOpenCategory: (_) {}, onOpenBook: (_) {}),
    );

Future<void> _shot(WidgetTester tester, String name, Widget page,
    {Size size = const Size(1280, 800),
    Brightness brightness = Brightness.light,
    double textScale = 1.0}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MediaQuery(
    data: MediaQueryData(size: size, textScaler: TextScaler.linear(textScale)),
    child: _app(page, brightness: brightness),
  ));
  await tester.pumpAndSettle();
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(() async {
    await Settings.init(cacheProvider: _MemoryCache());
    await Settings.setValue<String>(
        'key-library-path', Directory.systemTemp.createTempSync('lib').path);
    final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
    await _loadFont('Rubik', 'fonts/Rubik-VariableFont_wght.ttf');
    await _loadFont('MaterialIcons',
        '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    _buildLibrary();
  });

  testWidgets('library root, desktop', (t) async {
    await _shot(t, 'library_root_desktop', _libraryPage(library));
  });
  testWidgets('library folder, desktop', (t) async {
    await _shot(t, 'library_tanakh_desktop', _libraryPage(tanakh));
  });
  testWidgets('library folder, phone, dark', (t) async {
    await _shot(t, 'library_tanakh_phone_dark', _libraryPage(tanakh),
        size: const Size(390, 844), brightness: Brightness.dark);
  });
  testWidgets('library folder, phone, large text', (t) async {
    await _shot(t, 'library_tanakh_phone_large_text',
        _libraryPage(tanakh.subCategories.first),
        size: const Size(390, 844), textScale: 1.6);
  });
  testWidgets('error state', (t) async {
    await _shot(
        t,
        'library_error',
        Scaffold(
            body: LibraryMessage(
                icon: Icons.error_outline_rounded,
                title: 'לא הצלחנו לטעון את הספרייה',
                body: 'הנתיב C:\\אוצריא לא נמצא',
                actionLabel: 'נסה שוב',
                onAction: () {})),
        size: const Size(390, 844));
  });
}
