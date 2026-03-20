import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class FileUploadSection extends StatefulWidget {
  final String title;
  final String buttonText;
  final IconData buttonIcon;
  final List<File> files;
  final Function(List<File>) onFilesAdded;
  final Function(int) onFileRemoved;
  final bool allowMultiple;
  final String? errorText;
  final bool hasError;
  final bool allowImages;
  final bool allowFiles;

  const FileUploadSection({
    super.key,
    required this.title,
    required this.buttonText,
    required this.buttonIcon,
    required this.files,
    required this.onFilesAdded,
    required this.onFileRemoved,
    this.allowMultiple = true,
    this.errorText,
    this.hasError = false,
    this.allowImages = true,
    this.allowFiles = true,
  });

  @override
  State<FileUploadSection> createState() => _FileUploadSectionState();
}

class _FileUploadSectionState extends State<FileUploadSection> {
  ButtonStyle _uploadButtonStyle(BuildContext context) {
    if (widget.hasError) {
      return ElevatedButton.styleFrom(
        backgroundColor:
            Theme.of(context).colorScheme.error.withOpacity(0.1),
        foregroundColor: Theme.of(context).colorScheme.error,
        side: BorderSide(
          color: Theme.of(context).colorScheme.error,
          width: 1.0,
        ),
        elevation: 0,
      );
    }

    return ElevatedButton.styleFrom(
      backgroundColor: Theme.of(context).colorScheme.primary,
      foregroundColor: Theme.of(context).colorScheme.onPrimary,
      elevation: 2,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(widget.title),
            if (widget.hasError) ...[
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
          decoration: widget.hasError
              ? BoxDecoration(
            border: Border.all(
              color: Theme.of(context).colorScheme.error,
              width: 2.0,
            ),
            borderRadius: BorderRadius.circular(8),
          )
              : null,
          child: widget.allowImages && !widget.allowFiles
              ? ElevatedButton.icon(
                  onPressed: _pickImages,
                  icon: Icon(widget.buttonIcon),
                  label: Text(widget.buttonText),
                  style: _uploadButtonStyle(context),
                )
              : ElevatedButton.icon(
                  onPressed: () {
                    showModalBottomSheet(
                      context: context,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(20),
                        ),
                      ),
                      builder: (BuildContext context) {
                        return SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 40,
                                  height: 4,
                                  margin: const EdgeInsets.only(bottom: 20),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[300],
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                if (widget.allowImages)
                                  ListTile(
                                    leading: Icon(
                                      Icons.image,
                                      color: Theme.of(context).colorScheme.primary,
                                      size: 28,
                                    ),
                                    title: const Text(
                                      'Upload Image',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'Select from gallery',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    onTap: () {
                                      Navigator.pop(context);
                                      _pickImages();
                                    },
                                  ),
                                if (widget.allowFiles)
                                  ListTile(
                                    leading: Icon(
                                      Icons.attach_file,
                                      color: Theme.of(context).colorScheme.secondary,
                                      size: 28,
                                    ),
                                    title: const Text(
                                      'Upload File',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    subtitle: const Text(
                                      'PDF, DOC, DOCX',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    onTap: () {
                                      Navigator.pop(context);
                                      _pickDocuments();
                                    },
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                  icon: Icon(widget.buttonIcon),
                  label: Text(widget.buttonText),
                  style: _uploadButtonStyle(context),
                ),
        ),
        if (widget.hasError && widget.errorText != null) ...[
          const SizedBox(height: 4),
          Text(
            widget.errorText!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
        ],
        if (widget.files.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 140,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: widget.files.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, idx) => _buildFilePreview(context, idx),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilePreview(BuildContext context, int index) {
    final file = widget.files[index];
    final ext = file.path.split('.').last.toLowerCase();
    final fileName = file.path.split('/').last;

    if (["jpg", "jpeg", "png"].contains(ext)) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(file, height: 130, width: 140, fit: BoxFit.cover),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => widget.onFileRemoved(index),
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.8),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.delete,
                  color: Theme.of(context).colorScheme.onError,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      // For PDF and other files: show filename and delete button only
      return Container(
        width: 140,
        height: 40,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => widget.onFileRemoved(index),
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.error.withOpacity(0.8),
                  shape: BoxShape.circle,
                ),
                padding: const EdgeInsets.all(2),
                child: Icon(
                  Icons.delete,
                  color: Theme.of(context).colorScheme.onError,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _pickImages() async {
    final ImagePicker picker = ImagePicker();

    if (widget.allowMultiple) {
      final List<XFile>? pickedImages = await picker.pickMultiImage();
      if (pickedImages != null && pickedImages.isNotEmpty) {
        final newFiles = pickedImages.map((xfile) => File(xfile.path)).toList();

        // Validate image formats
        final validFiles = newFiles.where((file) {
          final ext = file.path.split('.').last.toLowerCase();
          return ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext);
        }).toList();

        if (validFiles.isNotEmpty) {
          widget.onFilesAdded(validFiles);
        }
      }
    } else {
      final XFile? photo = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (photo != null) {
        final file = File(photo.path);
        final ext = file.path.split('.').last.toLowerCase();

        // Validate image format
        if (['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext)) {
          widget.onFilesAdded([file]);
        }
      }
    }
  }

  Future<void> _pickDocuments() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
        allowMultiple: widget.allowMultiple,
      );

      if (result != null && result.files.isNotEmpty) {
        final newFiles = result.files
            .where((file) => file.path != null)
            .map((file) => File(file.path!))
            .toList();
        if (newFiles.isNotEmpty) {
          widget.onFilesAdded(newFiles);
        }
      }
    } catch (e) {
      debugPrint('Error picking documents: $e');
    }
  }
}
