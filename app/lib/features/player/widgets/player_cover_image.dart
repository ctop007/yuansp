import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

/// 轻量级网络图片封装组件，支持携带自定义 HTTP 请求头及加载/失败占位。
class PlayerCoverImage extends StatelessWidget {
  const PlayerCoverImage({
    super.key,
    this.resource,
    this.url,
    this.headers = const {},
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholderIcon = Icons.movie_creation_outlined,
  });

  /// 协议层媒体资源对象（优先于 url/headers）。
  final MediaResource? resource;

  /// 备用纯字符串地址。
  final String? url;

  /// 备用请求头。
  final Map<String, String> headers;

  /// 图片裁剪适配模式。
  final BoxFit fit;

  /// 可选圆角。
  final BorderRadius? borderRadius;

  /// 无图或加载失败时显示的默认图标。
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final targetUrl = (resource?.url.isNotEmpty ?? false)
        ? resource!.url
        : (url ?? '');
    final mergedHeaders = resource != null ? resource!.headers : headers;
    final theme = Theme.of(context);

    Widget content;
    if (targetUrl.isEmpty ||
        (!targetUrl.startsWith('http://') &&
            !targetUrl.startsWith('https://'))) {
      content = Container(
        color: theme.colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          placeholderIcon,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
          size: 30,
        ),
      );
    } else {
      content = CachedNetworkImage(
        imageUrl: targetUrl,
        httpHeaders: mergedHeaders.isEmpty ? null : mergedHeaders,
        fit: fit,
        placeholder: (context, _) => Container(
          color: theme.colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
            ),
          ),
        ),
        errorWidget: (context, _, _) => Container(
          color: theme.colorScheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(
            Icons.broken_image_outlined,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
            size: 28,
          ),
        ),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: content);
    }
    return content;
  }
}
