// Otzaria Lite: helpers that make the app portable (run from a USB drive).
//
// - Settings, open tabs and other app data are kept in a "user_data" folder next to
//   the executable, instead of the user's profile, whenever that folder is
//   writable.
// - The library (a folder that contains an "אוצריא" folder) is found
//   automatically: next to the executable, in a parent folder, in a sibling
//   folder, and finally in the standard C:/אוצריא install location.

import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String _libraryFolderName = 'אוצריא';

String get _sep => Platform.pathSeparator;

bool get _isDesktop =>
    Platform.isWindows || Platform.isLinux || Platform.isMacOS;

Directory get exeDirectory => File(Platform.resolvedExecutable).parent;

String? _cachedDataDir;

/// The folder used for the app's own data (settings, tabs, history).
Future<String> portableDataDirectory() async {
  if (_cachedDataDir != null) return _cachedDataDir!;
  if (_isDesktop) {
    final dir = Directory('${exeDirectory.path}${_sep}user_data');
    try {
      dir.createSync(recursive: true);
      final probe = File('${dir.path}$_sep.write_test');
      probe.writeAsStringSync('ok');
      probe.deleteSync();
      return _cachedDataDir = dir.path;
    } catch (_) {
      // Read-only location: fall back to the normal per-user folder.
    }
  }
  return _cachedDataDir = (await getApplicationSupportDirectory()).path;
}

bool _isLibraryRoot(Directory dir) {
  final lib = Directory('${dir.path}$_sep$_libraryFolderName');
  try {
    return lib.existsSync() && lib.listSync().isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// Returns the folder that contains the "אוצריא" library folder, or null.
String? findPortableLibrary() {
  if (!_isDesktop) return null;

  // Walk from the executable's folder up to three levels.
  Directory? current = exeDirectory;
  for (var level = 0; level < 4 && current != null; level++) {
    if (_isLibraryRoot(current)) return current.path;
    // Siblings / children one level down (e.g. "otzaria_dicta_latest").
    try {
      for (final child in current.listSync().whereType<Directory>()) {
        if (_isLibraryRoot(child)) return child.path;
      }
    } catch (_) {}
    final parent = current.parent;
    current = parent.path == current.path ? null : parent;
  }

  if (Platform.isWindows) {
    for (final candidate in ['C:/אוצריא', 'D:/אוצריא']) {
      final dir = Directory(candidate);
      if (_isLibraryRoot(dir)) return dir.path;
    }
  }
  return null;
}
