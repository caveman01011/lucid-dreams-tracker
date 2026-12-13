import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Resolves media paths. The database only ever stores paths relative to the
/// media root (`recordings/2026/12/<uuid>.m4a`), because the iOS container path
/// changes between installs and updates (blueprint §2, §4).
///
/// Everything lives in app-private local storage. Nothing is uploaded.
class MediaPaths {
  MediaPaths(this.root);

  /// `<ApplicationSupportDirectory>/media`
  final Directory root;

  static Future<MediaPaths> onDevice() async {
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(support.path, 'media'));
    await root.create(recursive: true);
    return MediaPaths(root);
  }

  Directory get tmp => Directory(p.join(root.path, 'tmp'));

  String resolve(String relativePath) =>
      p.join(root.path, p.joinAll(p.posix.split(relativePath)));

  String relativize(String absolutePath) =>
      p.posix.joinAll(p.split(p.relative(absolutePath, from: root.path)));

  /// `recordings/YYYY/MM/<uuid>.m4a` for a recording made at [at].
  static String newRecordingPath(DateTime at, {String? id}) {
    final mm = at.month.toString().padLeft(2, '0');
    return 'recordings/${at.year}/$mm/${id ?? const Uuid().v4()}.m4a';
  }
}
