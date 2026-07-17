/// Generic API response wrapper matching Cloudreve's response format:
/// `{ "code": 0, "data": ..., "msg": "..." }`
class ApiResponse<T> {
  final int code;
  final T? data;
  final String msg;

  const ApiResponse({
    required this.code,
    this.data,
    this.msg = '',
  });

  /// Whether the request was successful (code == 0).
  bool get isSuccess => code == 0;

  /// Factory constructor to create an [ApiResponse] from a JSON map.
  /// [fromJson] is a function that converts the raw data field into type [T].
  factory ApiResponse.fromJson(
    Map<String, dynamic> json,
    T Function(dynamic)? fromJson,
  ) {
    return ApiResponse<T>(
      code: json['code'] as int? ?? -1,
      data: json['data'] != null && fromJson != null
          ? fromJson(json['data'])
          : json['data'] as T?,
      msg: json['msg'] as String? ?? '',
    );
  }

  @override
  String toString() => 'ApiResponse(code: $code, msg: $msg, data: $data)';
}
