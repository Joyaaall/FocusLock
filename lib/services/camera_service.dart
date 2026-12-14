import 'dart:io';

import 'package:image_picker/image_picker.dart';

/// Captures temporary camera files. PhotoStore handles persistent copies.
class CameraService {
  final _picker = ImagePicker();

  Future<File?> takePhoto() async {
    final image = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
      maxWidth: 2048,
      maxHeight: 2048,
    );
    return image == null ? null : File(image.path);
  }
}
