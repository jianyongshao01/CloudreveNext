import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_provider.dart';
import '../../data/datasources/share_remote_datasource.dart';
import '../../domain/entities/share_link.dart';

final shareRemoteDatasourceProvider = Provider<ShareRemoteDatasource>((ref) {
  final dio = ref.watch(dioProvider);
  return ShareRemoteDatasource(dio: dio);
});

final mySharesProvider = FutureProvider<List<ShareLink>>((ref) async {
  final datasource = ref.watch(shareRemoteDatasourceProvider);
  return datasource.listMyShares();
});
