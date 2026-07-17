enum FileFilterType {
  all,
  document,
  image,
  video,
  audio;

  String get label {
    switch (this) {
      case FileFilterType.all:
        return '全部';
      case FileFilterType.document:
        return '文档';
      case FileFilterType.image:
        return '图片';
      case FileFilterType.video:
        return '视频';
      case FileFilterType.audio:
        return '音频';
    }
  }

  String get apiType {
    switch (this) {
      case FileFilterType.all:
        return 'all';
      case FileFilterType.document:
        return 'doc';
      case FileFilterType.image:
        return 'image';
      case FileFilterType.video:
        return 'video';
      case FileFilterType.audio:
        return 'audio';
    }
  }
}
