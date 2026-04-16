import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ProfilePictureUpload extends StatelessWidget {
  final File? profilePicFile;
  final Function(File?) onImageSelected;
  final String title;
  final String buttonText;
  final String? errorText;
  final bool hasError;

  const ProfilePictureUpload({
    super.key,
    required this.profilePicFile,
    required this.onImageSelected,
    this.title = "Profile Picture",
    this.buttonText = "Take Selfie",
    this.errorText,
    this.hasError = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(title),
            if (hasError) ...[
              const SizedBox(width: 8),
              Text(
                "*",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Container(
          decoration: hasError
              ? BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.error,
              width: 2.0,
            ),
            borderRadius: BorderRadius.circular(8),
          )
              : null,
          child: ElevatedButton.icon(
            onPressed: _takePicture,
            icon: const Icon(Icons.camera_alt),
            label: Text(buttonText),
            style: hasError
                ? ElevatedButton.styleFrom(
              side: BorderSide(
                color: Theme.of(context).colorScheme.error,
                width: 1.0,
              ),
            )
                : null,
          ),
        ),
        if (hasError && errorText != null) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
        if (profilePicFile != null) ...[
          const SizedBox(height: 10),
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(
                  profilePicFile!,
                  height: 130,
                  width: 100,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: GestureDetector(
                  onTap: () => onImageSelected(null),
                  child: Container(
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    padding: const EdgeInsets.all(2),
                    child: const Icon(
                      Icons.delete,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _takePicture() async {
    final ImagePicker picker = ImagePicker();
    final XFile? photo = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      maxWidth: 600,
      maxHeight: 600,
      imageQuality: 80,
    );

    if (photo != null) {
      onImageSelected(File(photo.path));
    }
  }
}
