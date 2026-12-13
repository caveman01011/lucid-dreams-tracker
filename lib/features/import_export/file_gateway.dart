import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../core/storage/media_paths.dart';
import 'export_service.dart';

/// The OS file dialogs and share sheet, behind an interface for tests.
abstract class FileGateway {
  /// Lets the user pick `.json` / `.zip` files; copies them into app storage
  /// and returns their paths. Empty if cancelled.
  Future<List<String>> pickImportFiles();

  /// "Save to device": the OS save dialog. False if cancelled.
  Future<bool> save(ExportFile file);

  /// "Share": the OS share sheet.
  Future<void> share(ExportFile file);
}

class PlatformFileGateway implements FileGateway {
  PlatformFileGateway(this.media);
  final MediaPaths media;

  @override
  Future<List<String>> pickImportFiles() async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Choose dreams to import',
      type: FileType.custom,
      allowedExtensions: const ['json', 'zip'],
    );
    if (picked.isEmpty) return const [];
    final dir = Directory(
      p.join(media.tmp.path, 'import-src', const Uuid().v4()),
    );
    await dir.create(recursive: true);
    return [
      for (final f in picked)
        await () async {
          final dest = p.join(dir.path, p.basename(f.name));
          await f.xFile.saveTo(dest);
          return dest;
        }(),
    ];
  }

  @override
  Future<bool> save(ExportFile file) async {
    final source = File(file.path);
    final Uri? result;
    if (FilePicker.supportsSaveFileFromStream) {
      result = await FilePicker.saveFileFromStream(
        fileName: file.fileName,
        mimeType: file.mimeType,
        data: source.openRead().map(Uint8List.fromList),
      );
    } else {
      result = await FilePicker.saveFile(
        fileName: file.fileName,
        mimeType: file.mimeType,
        bytes: await source.readAsBytes(),
      );
    }
    return result != null;
  }

  @override
  Future<void> share(ExportFile file) => SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: file.mimeType, name: file.fileName)],
      fileNameOverrides: [file.fileName],
    ),
  );
}
