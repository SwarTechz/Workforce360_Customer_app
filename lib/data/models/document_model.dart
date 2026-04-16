class DocumentModel {
  final String documentType;
  final String? filePath;
  final String? fileName;
  final DateTime uploadedAt;
  final bool isImage;
  final String? fileUrl; // URL after Firebase upload

  DocumentModel({
    required this.documentType,
    this.filePath,
    this.fileName,
    required this.uploadedAt,
    required this.isImage,
    this.fileUrl,
  });

  Map<String, dynamic> toJson() => {
    'documentType': documentType,
    'filePath': filePath,
    'fileName': fileName,
    'uploadedAt': uploadedAt.toIso8601String(),
    'isImage': isImage,
    'fileUrl': fileUrl,
  };

  factory DocumentModel.fromJson(Map<String, dynamic> json) => DocumentModel(
    documentType: json['documentType'] as String,
    filePath: json['filePath'] as String?,
    fileName: json['fileName'] as String?,
    uploadedAt: DateTime.parse(json['uploadedAt'] as String),
    isImage: json['isImage'] as bool,
    fileUrl: json['fileUrl'] as String?,
  );
}

