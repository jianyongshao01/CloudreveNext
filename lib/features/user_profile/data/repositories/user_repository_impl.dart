import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/storage_quota.dart';
import '../../domain/entities/user_info.dart';
import '../../domain/repositories/user_repository.dart';
import '../datasources/user_remote_datasource.dart';

final userRepositoryProvider = Provider<UserRepository>((ref) {
  final dataSource = ref.watch(userRemoteDataSourceProvider);
  return UserRepositoryImpl(dataSource);
});

class UserRepositoryImpl implements UserRepository {
  final UserRemoteDataSource dataSource;

  UserRepositoryImpl(this.dataSource);

  @override
  Future<StorageQuota> getStorageQuota() async {
    return dataSource.getStorageQuota();
  }

  @override
  Future<UserInfo> getUserInfo(String userId) async {
    return dataSource.getUserInfo(userId);
  }
}
