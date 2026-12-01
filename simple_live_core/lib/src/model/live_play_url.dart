import 'dart:convert';

class LivePlayUrl {
  /// 播放地址
  final List<String> urls;

  /// 请求头
  final Map<String, String>? headers;

  /// 服务端实际下发的清晰度标识。
  /// 部分平台（如哔哩哔哩）在未登录或登录过期时会把请求的清晰度降级，
  /// 这里返回实际使用的清晰度，无法获取时为 null。
  final dynamic actualQuality;

  LivePlayUrl({
    required this.urls,
    this.headers,
    this.actualQuality,
  });

  @override
  String toString() {
    return json.encode({
      "urls": urls,
      "headers": headers.toString(),
      "actualQuality": actualQuality,
    });
  }
}
