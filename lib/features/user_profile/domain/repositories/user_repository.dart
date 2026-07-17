import '../entities/storage_quota.dart';
import '../entities/user_info.dart';

abstract class UserRepository {
  Future<StorageQuota> getStorageQuota();
  Future<UserInfo> getUserInfo(String userId);
}
