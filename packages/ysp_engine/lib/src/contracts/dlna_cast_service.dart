import 'package:ysp_protocol/ysp_protocol.dart';

/// 局域网内发现的 DLNA / UPnP 渲染设备模型。
class DlnaDevice {
  const DlnaDevice({
    required this.usn,
    required this.friendlyName,
    required this.locationUrl,
    required this.controlUrl,
    this.serviceType = 'urn:schemas-upnp-org:service:AVTransport:1',
    this.manufacturer = '',
  });

  /// 设备唯一标识 USN。
  final String usn;

  /// 设备友好名称（如 客厅小米电视）。
  final String friendlyName;

  /// 设备描述 XML 地址。
  final String locationUrl;

  /// AVTransport SOAP 控制地址。
  final String controlUrl;

  /// 服务类型 URN。
  final String serviceType;

  /// 制造商名称。
  final String manufacturer;
}

/// 纯 Dart 开源 DLNA 投屏控制服务契约（完全替代闭源商业乐播 SDK）。
abstract class DlnaCastService {
  /// 通过 SSDP 多播搜索局域网内支持 AVTransport 的大屏设备。
  Future<List<DlnaDevice>> discoverDevices({
    Duration timeout = const Duration(seconds: 4),
  });

  /// 将指定媒体流推送到大屏播放。
  Future<void> castMedia(
    DlnaDevice device,
    PlayableStream stream, {
    required String title,
  });

  /// 控制大屏继续播放。
  Future<void> play(DlnaDevice device);

  /// 控制大屏暂停。
  Future<void> pause(DlnaDevice device);

  /// 控制大屏跳转到指定时间位置。
  Future<void> seek(DlnaDevice device, Duration position);

  /// 停止并退出大屏投屏。
  Future<void> stop(DlnaDevice device);
}
