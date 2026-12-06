import 'dart:async';

/// 跨平台 JS 引擎桥接抽象接口（由 app 层注入 flutter_js / QuickJS 具体实现）。
abstract class JsRuntimeBridge {
  /// 在当前沙盒上下文执行一段脚本代码。
  Future<void> eval(String script);

  /// 调用脚本中的全局函数并传入参数，返回序列化后的 JSON 或文本结果。
  Future<String> callFunction(String name, List<dynamic> args);

  /// 向 JS 沙盒注入异步宿主能力回调（如 httpGet / kvRead 等）。
  void registerHostHandler(
    String name,
    Future<String> Function(List<dynamic> args) handler,
  );

  /// 释放运行时与底层原生内存资源。
  Future<void> dispose();
}

/// 用于测试或无 JS 引擎环境下的空安全降级实现。
class NoopJsRuntimeBridge implements JsRuntimeBridge {
  @override
  Future<void> eval(String script) async {}

  @override
  Future<String> callFunction(String name, List<dynamic> args) async {
    throw UnsupportedError('当前运行时未启用 JavaScript 引擎，无法执行函数: $name');
  }

  @override
  void registerHostHandler(
    String name,
    Future<String> Function(List<dynamic> args) handler,
  ) {}

  @override
  Future<void> dispose() async {}
}
