import 'package:flutter/material.dart';
import 'document_viewer.dart';

class DocumentPreviewCard extends StatelessWidget {
  final String documentUrl;
  final String documentName;
  final int index;
  final VoidCallback? onRemove;

  const DocumentPreviewCard({
    super.key,
    required this.documentUrl,
    required this.documentName,
    required this.index,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final isImage = DocumentViewer.isImageFile(documentUrl);
    final extension = DocumentViewer.getFileExtension(documentUrl);
    final fileIcon = DocumentViewer.getFileIcon(documentUrl);
    final fileColor = DocumentViewer.getFileColor(documentUrl);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          children: [
            // File icon/thumbnail
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: fileColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: fileColor.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: isImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        documentUrl,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                value: progress.expectedTotalBytes != null
                                    ? progress.cumulativeBytesLoaded /
                                        progress.expectedTotalBytes!
                                    : null,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return Icon(
                            Icons.broken_image,
                            size: 30,
                            color: Colors.grey,
                          );
                        },
                      ),
                    )
                  : Icon(
                      fileIcon,
                      size: 32,
                      color: fileColor,
                    ),
            ),
            SizedBox(width: 12),
            // File info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$documentName ${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding:
                            EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: fileColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          extension.toUpperCase().replaceAll('.', ''),
                          style: TextStyle(
                            color: fileColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Icon(
                        isImage ? Icons.image : Icons.description,
                        size: 14,
                        color: Colors.grey,
                      ),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          isImage ? 'Image' : 'Document',
                          style: TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // View button
            ElevatedButton.icon(
              onPressed: () {
                DocumentViewer.openDocument(
                  context,
                  documentUrl,
                  '$documentName ${index + 1}$extension',
                );
              },
              icon: Icon(Icons.visibility, size: 18),
              label: Text('View'),
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            // Remove button (if provided)
            if (onRemove != null) ...[
              SizedBox(width: 8),
              IconButton(
                icon: Icon(Icons.close, color: Colors.red, size: 20),
                onPressed: onRemove,
                tooltip: 'Remove',
                style: IconButton.styleFrom(
                  padding: EdgeInsets.all(8),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
