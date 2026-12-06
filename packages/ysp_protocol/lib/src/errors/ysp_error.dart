/// YSP-v2 统一结构化错误码，便于 UI 给出精准的中文诊断提示与重试建议。
enum YspErrorCode {
  /// 网络请求超时。
  networkTimeout,

  /// 网络不可达或 DNS/证书异常。
  networkUnreachable,

  /// 清单或数据体不符合协议规范。
  schemaInvalid,

  /// SHA-256 完整性校验失败（文件可能被篡改或镜像未同步）。
  checksumMismatch,

  /// JS 脚本执行异常。
  scriptError,

  /// JS 脚本执行超时或死循环被强行熔断。
  scriptTimeout,

  /// HTML / JSONPath / 正则规则提取失败。
  parseError,

  /// 客户端暂不支持该引擎类型。
  unsupportedEngine,

  /// 目标视频、剧集或源不存在。
  notFound,

  /// 请求被主动取消。
  cancelled,
}

/// 猿视频协议与执行引擎标准异常类。
class YspException implements Exception {
  const YspException(
    this.code,
    this.message, {
    this.sourceId,
    this.cause,
  });

  /// 结构化错误码。
  final YspErrorCode code;

  /// 面向调试与用户的可读中文描述。
  final String message;

  /// 触发异常的源 ID（可选）。
  final String? sourceId;

  /// 原始底层异常对象。
  final Object? cause;

  /// 返回适合直接向终端用户展示的友好提示。
  String get userMessage {
    return switch (code) {
      YspErrorCode.networkTimeout => '网络请求超时，请检查网络连接或切换 GitHub 镜像加速',
      YspErrorCode.networkUnreachable => '目标站点暂时无法访问，请检查网络设置',
      YspErrorCode.schemaInvalid => '源配置格式不合法：$message',
      YspErrorCode.checksumMismatch => '源签名哈希校验失败，已阻止加载以保障安全',
      YspErrorCode.scriptError => '脚本源运行出错：$message',
      YspErrorCode.scriptTimeout => '脚本执行超时已自动中止，请检查源脚本是否存在死循环',
      YspErrorCode.parseError => '页面规则解析失败：$message',
      YspErrorCode.unsupportedEngine => '当前环境暂不支持该执行引擎：$message',
      YspErrorCode.notFound => '未找到目标内容：$message',
      YspErrorCode.cancelled => '操作已取消',
    };
  }

  @override
  String toString() {
    final prefix = sourceId != null ? '[$sourceId] ' : '';
    return 'YspException(${code.name}): $prefix$message';
  }
}
