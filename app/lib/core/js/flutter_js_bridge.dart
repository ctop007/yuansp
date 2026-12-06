import 'dart:async';
import 'dart:convert';

import 'package:quickjs_engine/quickjs_engine.dart';
import 'package:ysp_engine/ysp_engine.dart';

/// 基于 `quickjs_engine`（全平台统一 QuickJS-NG）的 [JsRuntimeBridge] 生产实现。
///
/// 采用双向纯 JSON 消息通道与微任务驱动泵，统一屏蔽 QuickJS 与 JSCore
/// 在 Promise / FFI 互操作上的平台差异，避免原生句柄泄漏。
class FlutterJsBridge implements JsRuntimeBridge {
  FlutterJsBridge({JavascriptRuntime? runtime})
      : _runtime = runtime ?? getJavascriptRuntime(xhr: false) {
    _initializeBridge();
  }

  static const String _hostInvokeChannel = '__ysp_host_invoke';
  static const String _dartResultChannel = '__ysp_dart_result';

  final JavascriptRuntime _runtime;
  final Map<String, Future<String> Function(List<dynamic> args)> _hostHandlers =
      {};
  final Map<int, Completer<String>> _pendingCalls = {};

  Timer? _pumpTimer;
  int _callSeq = 0;
  bool _disposed = false;

  void _initializeBridge() {
    _runtime.enableHandlePromises();

    // 接收来自 JS 侧异步宿主能力调用并回传 Promise 结果
    _runtime.onMessage(_hostInvokeChannel, (dynamic rawPayload) {
      if (_disposed) return 'disposed';
      final Map<String, dynamic> payload;
      if (rawPayload is Map) {
        payload = rawPayload.map((k, v) => MapEntry(k.toString(), v));
      } else {
        return 'invalid';
      }

      final callId = (payload['callId'] as num?)?.toInt() ?? -1;
      final name = payload['name']?.toString() ?? '';
      final rawArgs = payload['args'];
      final args = rawArgs is List ? rawArgs : <dynamic>[];

      final handler = _hostHandlers[name];
      if (handler == null) {
        _resolveJsHostCall(
          callId,
          ok: false,
          payload: '未注册的宿主方法: $name',
        );
        return 'ok';
      }

      unawaited(() async {
        try {
          final result = await handler(args);
          _resolveJsHostCall(callId, ok: true, payload: result);
        } on Object catch (e) {
          _resolveJsHostCall(callId, ok: false, payload: e.toString());
        }
      }());

      return 'ok';
    });

    // 接收来自 JS 侧 `callFunction` 的异步执行最终结果
    _runtime.onMessage(_dartResultChannel, (dynamic rawPayload) {
      if (_disposed) return 'disposed';
      if (rawPayload is! Map) return 'invalid';
      final reqId = (rawPayload['reqId'] as num?)?.toInt() ?? -1;
      final completer = _pendingCalls.remove(reqId);
      _stopPumpIfIdle();

      if (completer == null || completer.isCompleted) return 'ok';
      final ok = rawPayload['ok'] == true;
      final data = rawPayload['data']?.toString() ?? '';
      if (ok) {
        completer.complete(data);
      } else {
        completer.completeError(
          StateError(rawPayload['error']?.toString() ?? 'JS 函数执行失败'),
        );
      }
      return 'ok';
    });

    // 注入全局宿主桥接器与异步函数分发器
    final bootstrapRes = _runtime.evaluate('''
(function(global) {
  var __hostCallSeq = 0;
  var __hostCallMap = {};

  global.__yspHostCall = function(name, args) {
    return new Promise(function(resolve, reject) {
      var id = ++__hostCallSeq;
      __hostCallMap[id] = { resolve: resolve, reject: reject };
      sendMessage('$_hostInvokeChannel', JSON.stringify({
        callId: id,
        name: String(name || ''),
        args: Array.isArray(args) ? args : []
      }));
    });
  };

  global.__ysp_on_host_done = function(callId, ok, value) {
    var entry = __hostCallMap[callId];
    if (!entry) return;
    delete __hostCallMap[callId];
    if (ok) {
      entry.resolve(value);
    } else {
      entry.reject(new Error(String(value || '宿主调用异常')));
    }
  };

  function __resolveFn(path) {
    var parts = String(path || '').split('.');
    var owner = global;
    var fn = global;
    for (var i = 0; i < parts.length; i++) {
      if (!parts[i]) continue;
      owner = fn;
      fn = fn ? fn[parts[i]] : undefined;
    }
    return { owner: owner, fn: fn };
  }

  global.__ysp_invoke_async = function(reqId, fnName, args) {
    try {
      var target = __resolveFn(fnName);
      if (typeof target.fn !== 'function') {
        sendMessage('$_dartResultChannel', JSON.stringify({
          reqId: reqId,
          ok: false,
          error: 'JS 未定义函数: ' + fnName
        }));
        return;
      }
      var ret = target.fn.apply(target.owner, Array.isArray(args) ? args : []);
      Promise.resolve(ret).then(function(resolved) {
        var text;
        if (resolved === undefined || resolved === null) {
          text = '';
        } else if (typeof resolved === 'string') {
          text = resolved;
        } else {
          text = JSON.stringify(resolved);
        }
        sendMessage('$_dartResultChannel', JSON.stringify({
          reqId: reqId,
          ok: true,
          data: text
        }));
      }).catch(function(err) {
        sendMessage('$_dartResultChannel', JSON.stringify({
          reqId: reqId,
          ok: false,
          error: err && err.message ? err.message : String(err)
        }));
      });
    } catch (e) {
      sendMessage('$_dartResultChannel', JSON.stringify({
        reqId: reqId,
        ok: false,
        error: e && e.message ? e.message : String(e)
      }));
    }
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
''');

    if (bootstrapRes.isError) {
      throw StateError('初始化 FlutterJsBridge 失败: ${bootstrapRes.stringResult}');
    }
  }

  @override
  Future<void> eval(String script) async {
    _ensureAlive();
    final res = _runtime.evaluate(script);
    if (res.isError) {
      throw StateError('JS 脚本语法或执行错误: ${res.stringResult}');
    }
    _runtime.executePendingJob();
    if (res.isPromise || res.stringResult == '[object Promise]') {
      await _runtime.handlePromise(res);
    }
  }

  @override
  Future<String> callFunction(String name, List<dynamic> args) async {
    _ensureAlive();
    final reqId = ++_callSeq;
    final completer = Completer<String>();
    _pendingCalls[reqId] = completer;
    _ensurePumpRunning();

    final invokeScript =
        '__ysp_invoke_async($reqId, ${jsonEncode(name)}, ${jsonEncode(args)});';
    final evalRes = _runtime.evaluate(invokeScript);
    if (evalRes.isError) {
      _pendingCalls.remove(reqId);
      _stopPumpIfIdle();
      throw StateError('调用 JS 函数 $name 异常: ${evalRes.stringResult}');
    }

    _runtime.executePendingJob();
    return completer.future;
  }

  @override
  void registerHostHandler(
    String name,
    Future<String> Function(List<dynamic> args) handler,
  ) {
    _hostHandlers[name] = handler;
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _pumpTimer?.cancel();
    _pumpTimer = null;

    for (final completer in _pendingCalls.values) {
      if (!completer.isCompleted) {
        completer.completeError(StateError('JS 运行时已释放'));
      }
    }
    _pendingCalls.clear();
    _hostHandlers.clear();
    _runtime.dispose();
  }

  void _resolveJsHostCall(
    int callId, {
    required bool ok,
    required String payload,
  }) {
    if (_disposed || callId < 0) return;
    _runtime.evaluate(
      '__ysp_on_host_done($callId, ${ok ? 'true' : 'false'}, ${jsonEncode(payload)});',
    );
    _runtime.executePendingJob();
  }

  void _ensurePumpRunning() {
    if (_disposed || _pumpTimer != null) return;
    _pumpTimer = Timer.periodic(const Duration(milliseconds: 12), (_) {
      if (_disposed) {
        _pumpTimer?.cancel();
        _pumpTimer = null;
        return;
      }
      _runtime.executePendingJob();
      _stopPumpIfIdle();
    });
  }

  void _stopPumpIfIdle() {
    if (_pendingCalls.isEmpty) {
      _pumpTimer?.cancel();
      _pumpTimer = null;
    }
  }

  void _ensureAlive() {
    if (_disposed) {
      throw StateError('JS 运行时已释放，禁止继续执行');
    }
  }
}
