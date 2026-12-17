import 'package:image_picker/image_picker.dart';

import '../http/client.dart';

/// Picks a photo from the gallery and uploads it; null when cancelled.
/// Large photos are scaled down on device before upload.
Future<String?> pickAndUpload(HttpClient http, {double maxWidth = 2000}) async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: maxWidth, imageQuality: 85);
  if (f == null) return null;
  return http.upload(f.path, filename: f.name);
}
