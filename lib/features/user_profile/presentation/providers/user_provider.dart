import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/storage_quota.dart';
import '../../domain/entities/user_info.dart';
import '../../domain/repositories/user_repository.dart';
import '../../data/datasources/user_remote_datasource.dart';
import '../../data/repositories/user_repository_impl.dart';

final userRepositoryProvider = Provider<UserRepository>((ref) {
  final dataSource = ref.watch(userRemoteDataSourceProvider);
  return UserRepositoryImpl(dataSource);
});

final storageQuotaProvider = FutureProvider<StorageQuota>((ref) async {
  final repository = ref.watch(userRepositoryProvider);
  return repository.getStorageQuota();
});

/// Fetches detailed user info from GET /api/v4/user/info/{userId}.
/// Watches [currentUserProvider] to obtain the authenticated user's ID.
final userInfoProvider = FutureProvider<UserInfo>((ref) async {
  final authState = ref.watch(currentUserProvider);
  final user = authState.user;
  if (user == null || user.id.isEmpty) {
    throw Exception('用户未登录');
  }
  final repository = ref.watch(userRepositoryProvider);
  return repository.getUserInfo(user.id);
});
