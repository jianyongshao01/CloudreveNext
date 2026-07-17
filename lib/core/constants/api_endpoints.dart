/// Cloudreve API v4 endpoint constants.
class ApiEndpoints {
  ApiEndpoints._();

  // Auth
  static const String siteConfig = '/api/v4/site/config';
  static const String captcha = '/api/v4/site/captcha';
  static const String login = '/api/v4/session/token';
  static const String prepareLogin = '/api/v4/session/prepare';
  static const String refreshToken = '/api/v4/session/token/refresh';
  static const String logout = '/api/v4/session/token';
  static const String register = '/api/v4/user';
  static const String resetPassword = '/api/v4/user/reset';

  // User
  static const String userCapacity = '/api/v4/user/capacity';
  static const String userSetting = '/api/v4/user/setting';
  static const String userInfo = '/api/v4/user/info';
  static String userInfoById(String userId) => '/api/v4/user/info/$userId';
  static String userAvatar(String userId) => '/api/v4/user/avatar/$userId';

  // File operations
  static const String fileList = '/api/v4/file';
  static const String fileCreate = '/api/v4/file/create';
  static const String fileRename = '/api/v4/file/rename';
  static const String fileMove = '/api/v4/file/move';
  static const String fileCopy = '/api/v4/file/copy';
  static const String fileDelete = '/api/v4/file';
  static const String fileDownload = '/api/v4/file/url';
  static const String fileInfo = '/api/v4/file/info';
  static const String fileThumb = '/api/v4/file/thumb';

  // Share
  static const String fileShare = '/api/v4/share';

  // Upload
  static const String fileUpload = '/api/v4/file/upload';

  // Search (uses file list with query params)
  static const String fileSearch = '/api/v4/file';

  // Admin / System
  static const String sitePing = '/api/v4/site/ping';
}
