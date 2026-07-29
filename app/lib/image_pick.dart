import 'dart:io' show Platform;
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// True on Windows/macOS/Linux, where image_picker has no plugin and we fall
/// back to a native file-open dialog via file_picker.
bool get isDesktop =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

/// Pick an image and return its file path (or null if cancelled). Uses the
/// camera/gallery on mobile; opens a file dialog on desktop. maxWidth/quality
/// only apply on mobile (the desktop dialog returns the original file).
Future<String?> pickImagePath(
    {bool camera = false, double maxWidth = 1600, int quality = 85}) async {
  if (isDesktop) {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: false,
      dialogTitle: 'Choose an image',
    );
    return res?.files.single.path;
  }
  final x = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: maxWidth,
    imageQuality: quality,
  );
  return x?.path;
}
