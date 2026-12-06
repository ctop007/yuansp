import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:xml/xml.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../contracts/dlna_cast_service.dart';

/// 纯 Dart 开源 DLNA / UPnP 投屏控制实现。
///
/// 通过 UDP 多播 `239.255.255.250:1900` 发送 SSDP `M-SEARCH` 报文发现局域网渲染设备，
/// 解析设备 XML 描述并提取 `AVTransport` 控制点，使用规范 SOAP XML 完成投屏与播控。
class DlnaCastServiceImpl implements DlnaCastService {
  DlnaCastServiceImpl({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 8),
              ),
            ),
        _ownsDio = dio == null;

  static const String ssdpMulticastIp = '239.255.255.250';
  static const int ssdpPort = 1900;
  static const String avTransportServiceType =
      'urn:schemas-upnp-org:service:AVTransport:1';

  final Dio _dio;
  final bool _ownsDio;

  /// 构造标准 SSDP `M-SEARCH` 广播报文。
  static String buildSsdpSearchPacket({
    String searchTarget = avTransportServiceType,
    int mx = 2,
  }) {
    return 'M-SEARCH * HTTP/1.1\r\n'
        'HOST: $ssdpMulticastIp:$ssdpPort\r\n'
        'MAN: "ssdp:discover"\r\n'
        'MX: $mx\r\n'
        'ST: $searchTarget\r\n'
        '\r\n';
  }

  /// 解析 SSDP 响应报文的键值对（键统一转为大写）。
  static Map<String, String> parseSsdpResponse(String rawResponse) {
    final result = <String, String>{};
    final lines = const LineSplitter().convert(rawResponse);
    for (final line in lines) {
      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final key = line.substring(0, colonIdx).trim().toUpperCase();
      final val = line.substring(colonIdx + 1).trim();
      if (key.isNotEmpty) {
        result[key] = val;
      }
    }
    return result;
  }

  /// 解析设备描述 XML，提取友好名称、制造商与 AVTransport 控制地址。
  static DlnaDevice? parseDeviceDescriptionXml(
    String xmlText, {
    required String locationUrl,
    required String usn,
  }) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(xmlText);
    } on XmlException {
      return null;
    }

    String textOf(String tagName) =>
        doc.findAllElements(tagName).firstOrNull?.innerText.trim() ?? '';

    final friendlyName = textOf('friendlyName');
    final manufacturer = textOf('manufacturer');
    final urlBaseText = textOf('URLBase');
    final baseUri = Uri.tryParse(
      urlBaseText.isNotEmpty ? urlBaseText : locationUrl,
    );

    String? controlUrl;
    String matchedServiceType = avTransportServiceType;

    for (final serviceEl in doc.findAllElements('service')) {
      final sType =
          serviceEl.findElements('serviceType').firstOrNull?.innerText.trim() ??
          '';
      if (sType.contains('AVTransport')) {
        final rawCtrl =
            serviceEl
                .findElements('controlURL')
                .firstOrNull
                ?.innerText
                .trim() ??
            '';
        if (rawCtrl.isNotEmpty) {
          matchedServiceType = sType;
          controlUrl = baseUri != null
              ? baseUri.resolve(rawCtrl).toString()
              : rawCtrl;
          break;
        }
      }
    }

    if (controlUrl == null || controlUrl.isEmpty) {
      return null;
    }

    return DlnaDevice(
      usn: usn.isNotEmpty ? usn : locationUrl,
      friendlyName: friendlyName.isNotEmpty ? friendlyName : 'DLNA 投屏设备',
      locationUrl: locationUrl,
      controlUrl: controlUrl,
      serviceType: matchedServiceType,
      manufacturer: manufacturer,
    );
  }

  /// 构造规范 UPnP AVTransport SOAP XML 请求信封。
  static String buildSoapEnvelope({
    required String serviceType,
    required String action,
    Map<String, String> params = const {},
  }) {
    final paramBuffer = StringBuffer();
    params.forEach((key, value) {
      paramBuffer.write('<$key>${_escapeXml(value)}</$key>');
    });

    return '<?xml version="1.0" encoding="utf-8"?>'
        '<s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" '
        's:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">'
        '<s:Body>'
        '<u:$action xmlns:u="${_escapeXml(serviceType)}">'
        '$paramBuffer'
        '</u:$action>'
        '</s:Body>'
        '</s:Envelope>';
  }

  /// 构造标准的 DIDL-Lite 元数据 XML（用于 `SetAVTransportURI` 的 `CurrentURIMetaData`）。
  static String buildDidlMetadata({
    required String title,
    required String uri,
  }) {
    final safeTitle = _escapeXml(title);
    final safeUri = _escapeXml(uri);
    return '<DIDL-Lite xmlns="urn:schemas-upnp-org:metadata-1-0/DIDL-Lite/" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/" '
        'xmlns:upnp="urn:schemas-upnp-org:metadata-1-0/upnp/">'
        '<item id="0" parentID="-1" restricted="1">'
        '<dc:title>$safeTitle</dc:title>'
        '<upnp:class>object.item.videoItem</upnp:class>'
        '<res protocolInfo="http-get:*:video/*:*">$safeUri</res>'
        '</item>'
        '</DIDL-Lite>';
  }

  /// 将时长格式化为 DLNA `Seek` 所需的 `HH:MM:SS` 格式。
  static String formatDlnaDuration(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final hours = safe.inHours.toString().padLeft(2, '0');
    final minutes = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  @override
  Future<List<DlnaDevice>> discoverDevices({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final discovered = <String, _SsdpDiscoveryHit>{};
    RawDatagramSocket? socket;
    StreamSubscription<RawSocketEvent>? sub;

    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      socket.multicastHops = 4;

      final payload = utf8.encode(buildSsdpSearchPacket());
      final multicastAddr = InternetAddress(ssdpMulticastIp);

      sub = socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = socket?.receive();
        if (dg == null) return;
        final text = utf8.decode(dg.data, allowMalformed: true);
        final headers = parseSsdpResponse(text);
        final location = headers['LOCATION'] ?? '';
        if (location.isEmpty) return;
        final usn = headers['USN'] ?? location;
        discovered.putIfAbsent(
          location,
          () => _SsdpDiscoveryHit(location: location, usn: usn),
        );
      });

      // 发送两次 SSDP 探测包以提高无线局域网下的 UDP 到达率
      socket.send(payload, multicastAddr, ssdpPort);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      socket.send(payload, multicastAddr, ssdpPort);

      final remaining = timeout - const Duration(milliseconds: 250);
      if (remaining > Duration.zero) {
        await Future<void>.delayed(remaining);
      }
    } on SocketException {
      // 无网络权限或处于隔离环境时安全返回空列表
      return const [];
    } finally {
      await sub?.cancel();
      socket?.close();
    }

    if (discovered.isEmpty) return const [];

    final devices = <DlnaDevice>[];
    final seenUsn = <String>{};

    await Future.wait(
      discovered.values.map((hit) async {
        try {
          final resp = await _dio.get<String>(
            hit.location,
            options: Options(responseType: ResponseType.plain),
          );
          final xmlText = resp.data ?? '';
          if (xmlText.trim().isEmpty) return;
          final device = parseDeviceDescriptionXml(
            xmlText,
            locationUrl: hit.location,
            usn: hit.usn,
          );
          if (device != null && seenUsn.add(device.usn)) {
            devices.add(device);
          }
        } on Object {
          // 跳过描述文件不可达的单个设备
        }
      }),
    );

    return devices;
  }

  @override
  Future<void> castMedia(
    DlnaDevice device,
    PlayableStream stream, {
    required String title,
  }) async {
    if (stream.url.trim().isEmpty) {
      throw const YspException(
        YspErrorCode.notFound,
        '播放地址为空，无法推送到 DLNA 设备',
      );
    }

    await _sendSoapAction(
      device,
      action: 'SetAVTransportURI',
      params: {
        'InstanceID': '0',
        'CurrentURI': stream.url,
        'CurrentURIMetaData': buildDidlMetadata(
          title: title,
          uri: stream.url,
        ),
      },
    );
    await play(device);
  }

  @override
  Future<void> play(DlnaDevice device) {
    return _sendSoapAction(
      device,
      action: 'Play',
      params: const {'InstanceID': '0', 'Speed': '1'},
    );
  }

  @override
  Future<void> pause(DlnaDevice device) {
    return _sendSoapAction(
      device,
      action: 'Pause',
      params: const {'InstanceID': '0'},
    );
  }

  @override
  Future<void> seek(DlnaDevice device, Duration position) {
    return _sendSoapAction(
      device,
      action: 'Seek',
      params: {
        'InstanceID': '0',
        'Unit': 'REL_TIME',
        'Target': formatDlnaDuration(position),
      },
    );
  }

  @override
  Future<void> stop(DlnaDevice device) {
    return _sendSoapAction(
      device,
      action: 'Stop',
      params: const {'InstanceID': '0'},
    );
  }

  /// 释放内部持有的 HTTP 客户端。
  void dispose() {
    if (_ownsDio) {
      _dio.close(force: true);
    }
  }

  Future<void> _sendSoapAction(
    DlnaDevice device, {
    required String action,
    required Map<String, String> params,
  }) async {
    final envelope = buildSoapEnvelope(
      serviceType: device.serviceType,
      action: action,
      params: params,
    );

    try {
      final resp = await _dio.post<String>(
        device.controlUrl,
        data: envelope,
        options: Options(
          headers: {
            'Content-Type': 'text/xml; charset="utf-8"',
            'SOAPAction': '"${device.serviceType}#$action"',
          },
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
        ),
      );
      final status = resp.statusCode ?? 0;
      if (status < 200 || status >= 300) {
        final detail = _extractSoapFaultMessage(resp.data ?? '');
        throw YspException(
          YspErrorCode.networkUnreachable,
          'DLNA 指令 $action 执行失败 (HTTP $status)${detail.isNotEmpty ? ': $detail' : ''}',
        );
      }
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        throw YspException(
          YspErrorCode.networkTimeout,
          'DLNA 控制请求超时',
          cause: e,
        );
      }
      throw YspException(
        YspErrorCode.networkUnreachable,
        '无法连接到投屏设备: ${e.message ?? e.type.name}',
        cause: e,
      );
    }
  }

  static String _extractSoapFaultMessage(String xmlText) {
    if (xmlText.trim().isEmpty) return '';
    try {
      final doc = XmlDocument.parse(xmlText);
      final desc =
          doc.findAllElements('errorDescription').firstOrNull?.innerText.trim();
      if (desc != null && desc.isNotEmpty) return desc;
      final fault =
          doc.findAllElements('faultstring').firstOrNull?.innerText.trim();
      return fault ?? '';
    } on XmlException {
      return '';
    }
  }

  static String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}

class _SsdpDiscoveryHit {
  const _SsdpDiscoveryHit({required this.location, required this.usn});
  final String location;
  final String usn;
}
