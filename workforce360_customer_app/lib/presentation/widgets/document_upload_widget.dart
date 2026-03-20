import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

class DocumentUploadWidget extends StatefulWidget {
  final String documentType;
  final Function(File) onFileSelected;
  final Function() onFileRemoved;
  final File? currentFile;
  final bool allowMultiple;
  final bool imagesOnly;

  const DocumentUploadWidget({
    super.key,
    required this.documentType,
    required this.onFileSelected,
    required this.onFileRemoved,
    this.currentFile,
    this.allowMultiple = false,
    this.imagesOnly = false,
  });

  @override
  State<DocumentUploadWidget> createState() => _DocumentUploadWidgetState();
}

class _DocumentUploadWidgetState extends State<DocumentUploadWidget> {
  final ImagePicker _imagePicker = ImagePicker();

  Future<void> _pickImage() async {
    try {
      if (widget.imagesOnly) {
        // For images only, use ImagePicker which restricts to images
        final XFile? image = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 80,
        );

        if (image != null) {
          final file = File(image.path);
          if (_isImageFile(file.path)) {
            widget.onFileSelected(file);
          } else {
            _showError('Please select a valid image file');
          }
        }
      } else {
        // For general documents, allow all file types via FilePicker
        final FilePickerResult? result = await FilePicker.platform.pickFiles(
          allowMultiple: false,
        );

        if (result != null && result.files.isNotEmpty) {
          final file = result.files.first;
          if (file.path != null) {
            widget.onFileSelected(File(file.path!));
          }
        }
      }
    } catch (e) {
      _showError('Failed to pick file: $e');
    }
  }

  Future<void> _pickDocument() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
        allowMultiple: false,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        if (file.path != null) {
          widget.onFileSelected(File(file.path!));
        }
      }
    } catch (e) {
      _showError('Failed to pick file: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  String _getFileExtension(String path) {
    return path.split('.').last.toLowerCase();
  }

  bool _isImageFile(String path) {
    final ext = _getFileExtension(path);
    return ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext);
  }

  Widget _buildFilePreview(File file) {
    final ext = _getFileExtension(file.path);
    final isImage = _isImageFile(file.path);

    if (isImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.file(
          file,
          height: 150,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      );
    } else if (ext == 'pdf') {
      return Container(
        height: 150,
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.picture_as_pdf, size: 60, color: Colors.red.shade700),
            const SizedBox(height: 8),
            const Text('PDF Document', style: TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
      );
    } else if (['doc', 'docx'].contains(ext)) {
      return Container(
        height: 150,
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.shade200),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.description, size: 60, color: Colors.blue.shade700),
            const SizedBox(height: 8),
            const Text('Word Document', style: TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
      );
    } else {
      return Container(
        height: 150,
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.insert_drive_file, size: 60, color: Colors.grey.shade600),
            const SizedBox(height: 8),
            Text('${ext.toUpperCase()} File', style: const TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasFile = widget.currentFile != null;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.documentType,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            if (hasFile) ...[
              _buildFilePreview(widget.currentFile!),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.currentFile!.path.split('/').last,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () {
                      widget.onFileRemoved();
                      setState(() {});
                    },
                    tooltip: 'Remove file',
                  ),
                ],
              ),
            ] else ...[
              if (widget.imagesOnly)
                OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.image),
                  label: const Text('Select Image'),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.image),
                        label: const Text('Image'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDocument,
                        icon: const Icon(Icons.attach_file),
                        label: const Text('File'),
                      ),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}

