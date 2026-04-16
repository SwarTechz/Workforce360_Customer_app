import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

class FirebaseStorageService {
  static Future<String?> uploadFile({
    required File file,
    required String userId,
    required String storagePath,
  }) async {
    try {
      final ref = FirebaseStorage.instance.ref().child(
        'users/$userId/$storagePath/${DateTime.now().millisecondsSinceEpoch}_${file.path.split('/').last}',
      );
      final fileBytes = await file.readAsBytes();
      await ref.putData(fileBytes);
      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint("File upload failed: $e");
      return null;
    }
  }
}
