import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

/// Uygulamanın yerel çalışma alanı.
/// iOS'ta "Dosyalar" uygulamasında "CodeDog" olarak görünür (Info.plist ayarı ile).
class Workspace {
  static late Directory root;
  static late Directory temp;

  static Future<void> init() async {
    final docs = await getApplicationDocumentsDirectory();
    root = Directory(Platform.isIOS ? docs.path : p.join(docs.path, 'CodeDog'));
    await root.create(recursive: true);
    temp = Directory(p.join((await getTemporaryDirectory()).path, 'codedog'));
    await temp.create(recursive: true);
  }

  static Directory downloadsFor(String profileName) {
    final safe = profileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    return Directory(p.join(root.path, 'Downloads', safe));
  }

  /// Android'de telefonun genel klasörlerine erişim için izin ister.
  static Future<bool> ensureStoragePermission() async {
    if (!Platform.isAndroid) return true;
    if (await Permission.manageExternalStorage.isGranted) return true;
    if (await Permission.storage.isGranted) return true;
    final r1 = await Permission.manageExternalStorage.request();
    if (r1.isGranted) return true;
    final r2 = await Permission.storage.request();
    return r2.isGranted;
  }

  static const _textExt = {
    'php', 'phtml', 'html', 'htm', 'css', 'js', 'mjs', 'ts', 'json', 'xml', 'txt', 'md', 'ini',
    'env', 'htaccess', 'yml', 'yaml', 'sql', 'csv', 'log', 'twig', 'tpl', 'blade', 'sh', 'conf', 'svg',
    'vue', 'jsx', 'tsx', 'scss', 'less', 'lock', 'gitignore', 'py', 'rb', 'java', 'kt', 'dart', 'c', 'h',
  };

  static bool isTextFile(String name) {
    final lower = name.toLowerCase();
    if (lower.startsWith('.') && !lower.substring(1).contains('.')) return true; // .htaccess, .env
    final ext = p.extension(lower).replaceFirst('.', '');
    return ext.isEmpty || _textExt.contains(ext);
  }
}
