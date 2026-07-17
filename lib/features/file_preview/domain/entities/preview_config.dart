enum PreviewType { image, video, audio, pdf, document, text, unknown }

class PreviewConfig {
  final String fileId;
  final String fileName;
  final PreviewType type;
  final String? downloadUrl;

  const PreviewConfig({
    required this.fileId,
    required this.fileName,
    required this.type,
    this.downloadUrl,
  });

  static PreviewType fromFileName(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();

    if (['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp', 'heic', 'heif'].contains(ext)) {
      return PreviewType.image;
    }
    if (['mp4', 'avi', 'mkv', 'mov', 'wmv', 'flv', 'webm', 'm4v'].contains(ext)) {
      return PreviewType.video;
    }
    if (['mp3', 'wav', 'flac', 'aac', 'ogg', 'm4a'].contains(ext)) {
      return PreviewType.audio;
    }
    if (ext == 'pdf') {
      return PreviewType.pdf;
    }
    if (['doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx'].contains(ext)) {
      return PreviewType.document;
    }
    if (['txt', 'md', 'json', 'xml', 'html', 'css', 'js', 'dart', 'java', 'py'].contains(ext)) {
      return PreviewType.text;
    }
    return PreviewType.unknown;
  }
}
