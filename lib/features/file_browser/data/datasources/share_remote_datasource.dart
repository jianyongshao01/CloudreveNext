import 'package:dio/dio.dart';
import '../../domain/entities/share_link.dart';

class ShareRemoteDatasource {
  final Dio dio;

  ShareRemoteDatasource({required this.dio});

  /// Create a share link.
  /// PUT /api/v4/share with {"uri": "cloudreve://...", "permissions": {...}}
  Future<ShareLink> createShare({
    required String uri,
    Map<String, String>? permissions,
    bool isPrivate = false,
    String? password,
    int? expire,
    int? price,
  }) async {
    final data = <String, dynamic>{
      'uri': uri,
      'permissions': permissions ?? {
        'anonymous': 'read',
        'everyone': 'read',
        'same_group': 'read',
        'other': 'read',
      },
      if (isPrivate) 'is_private': true,
      if (password != null) 'password': password,
      if (expire != null) 'expire': expire,
      if (price != null) 'price': price,
    };

    print('[SHARE] createShare request: $data');
    final response = await dio.put('api/v4/share', data: data);
    final respData = response.data;
    print('[SHARE] createShare response type: ${respData.runtimeType}');
    print('[SHARE] createShare response: $respData');
    if (respData is Map<String, dynamic> && respData['code'] == 0) {
      final shareUrl = respData['data']?.toString() ?? '';
      // Extract share ID from URL if possible
      String shareId = '';
      if (shareUrl.contains('/s/')) {
        shareId = shareUrl.split('/s/').last;
      }
      print('[SHARE] Created share: id=$shareId, url=$shareUrl');
      return ShareLink(
        id: shareId,
        url: shareUrl,
        sourceUri: uri,
        createdAt: DateTime.now().toIso8601String(),
      );
    }
    throw Exception(respData is Map ? (respData['msg'] ?? '创建分享失败') : '创建分享失败');
  }

  /// Edit a share link.
  /// POST /api/v4/share/{id}
  Future<void> editShare(
    String shareId, {
    required String uri,
    Map<String, String>? permissions,
    bool? isPrivate,
    String? password,
    int? expire,
    int? price,
  }) async {
    final data = <String, dynamic>{
      'uri': uri,
      'permissions': permissions ?? {
        'anonymous': 'read',
        'everyone': 'read',
        'same_group': 'read',
        'other': 'read',
      },
      if (isPrivate != null) 'is_private': isPrivate,
      if (password != null) 'password': password,
      if (expire != null) 'expire': expire,
      if (price != null) 'price': price,
    };

    final response = await dio.post('api/v4/share/$shareId', data: data);
    final respData = response.data;
    if (respData is Map<String, dynamic> && respData['code'] != 0) {
      throw Exception(respData['msg'] ?? '编辑分享失败');
    }
  }

  /// Get share link info.
  /// GET /api/v4/share/info/{id}
  Future<ShareLink> getShareInfo(String shareId, {String? password}) async {
    final queryParams = <String, dynamic>{};
    if (password != null) queryParams['password'] = password;

    final response = await dio.get(
      'api/v4/share/info/$shareId',
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );
    final respData = response.data;
    if (respData is Map<String, dynamic> && respData['code'] == 0) {
      final shareData = respData['data'] as Map<String, dynamic>? ?? {};
      return ShareLink.fromJson(shareData);
    }
    throw Exception(respData is Map ? (respData['msg'] ?? '获取分享信息失败') : '获取分享信息失败');
  }

  /// List my share links.
  /// GET /api/v4/share
  Future<List<ShareLink>> listMyShares({
    int pageSize = 20,
    String? orderBy,
    String? orderDirection,
    String? nextPageToken,
  }) async {
    final queryParams = <String, dynamic>{
      'page_size': pageSize,
    };
    if (orderBy != null) queryParams['order_by'] = orderBy;
    if (orderDirection != null) queryParams['order_direction'] = orderDirection;
    if (nextPageToken != null) queryParams['next_page_token'] = nextPageToken;

    final response = await dio.get(
      'api/v4/share',
      queryParameters: queryParams,
    );
    final respData = response.data;
    print('[SHARE] listMyShares response type: ${respData.runtimeType}');
    print('[SHARE] listMyShares response: $respData');
    if (respData is Map<String, dynamic> && respData['code'] == 0) {
      final data = respData['data'];
      print('[SHARE] data type: ${data.runtimeType}, data: $data');
      
      // Handle different response formats
      List<dynamic> sharesList = [];
      if (data is Map<String, dynamic>) {
        sharesList = data['shares'] as List<dynamic>? ?? [];
      } else if (data is List) {
        sharesList = data;
      }
      
      print('[SHARE] Found ${sharesList.length} shares');
      return sharesList
          .map((s) => ShareLink.fromJson(s as Map<String, dynamic>))
          .toList();
    }
    throw Exception(respData is Map ? (respData['msg'] ?? '获取分享列表失败') : '获取分享列表失败');
  }

  /// Delete a share link.
  /// DELETE /api/v4/share/{id}
  Future<void> deleteShare(String shareId) async {
    final response = await dio.delete('api/v4/share/$shareId');
    final respData = response.data;
    if (respData is Map<String, dynamic> && respData['code'] != 0) {
      throw Exception(respData['msg'] ?? '删除分享失败');
    }
  }
}
