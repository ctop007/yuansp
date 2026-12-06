import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/providers/app_providers.dart';
import '../widgets/download_source_scanner_sheet.dart';

/// 解析源管理中心：参考旧版 HomeFragment 极简理念，仅通过“扫描下载目录”或“本地挑选文件”导入扩展解析源。
class SourcesHubPage extends ConsumerWidget {
  const SourcesHubPage({super.key});

  Future<void> _openDownloadScanner(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const DownloadSourceScannerSheet(),
    );
  }

  Future<void> _pickLocalSourceFile(BuildContext context, WidgetRef ref) async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: '选择本地解析源（.ysp.json / .json / .js）',
        type: FileType.custom,
        allowedExtensions: const ['json', 'js'],
      );
      if (files.isEmpty) return;
      final path = files.first.path;
      if (path == null || path.isEmpty) return;

      final parsed = await ref
          .read(deviceStorageServiceProvider)
          .parseLocalSourceFile(path);
      if (!context.mounted) return;
      context.push(
        AppRoutePaths.sourcePreview,
        extra: SourceImportPreviewArgs(
          manifest: parsed.manifest,
          rawContent: parsed.rawContent,
          filePath: path,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('解析源文件失败：$e')),
      );
    }
  }

  Future<void> _showSourceActions(
    BuildContext context,
    WidgetRef ref,
    InstalledSourceEntry entry,
  ) async {
    final db = ref.read(appDatabaseProvider);
    final isHidden = entry.record.isHidden;
    final theme = Theme.of(context);
    final colors = context.appColors;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.cardBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                entry.manifest.name,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (entry.manifest.description.trim().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  entry.manifest.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.subtleText,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.code_rounded),
                title: const Text('查看源码与编辑'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(
                    AppRoutePaths.sourcePreview,
                    extra: SourceImportPreviewArgs(
                      manifest: entry.manifest,
                      rawContent: entry.manifest.scriptCode ??
                          entry.record.manifestJson,
                      isExistingSource: true,
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.terminal_rounded),
                title: const Text('查看运行日志'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.push(AppRoutePaths.sourceLogs);
                },
              ),
              ListTile(
                leading: const Icon(Icons.cleaning_services_outlined),
                title: const Text('清除源本地缓存'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ref
                      .read(sourceExecutionServiceProvider)
                      .clearSourceCache(entry.manifest.id);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已清空该源持久化缓存')),
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  isHidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                title: Text(isHidden ? '取消隐藏' : '隐藏此源（长按顶部「解析源」显示）'),
                onTap: () async {
                  Navigator.pop(ctx);
                  await db.setSourceHidden(entry.manifest.id, !isHidden);
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.error,
                ),
                title: Text(
                  '删除此源',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('删除解析源'),
                      content: Text('确定删除「${entry.manifest.name}」吗？删除后需重新从本地文件导入。'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const Text('取消'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const Text('删除'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await db.deleteInstalledSource(entry.manifest.id);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final showHidden =
        ref.watch(appSettingsProvider).value?.showHiddenSources ?? false;
    final allSources = ref.watch(allInstalledSourcesProvider);
    final visible = allSources.whenData(
      (list) => list
          .where((e) => showHidden || !e.record.isHidden)
          .toList(growable: false),
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // 顶部标题栏：长按「解析源」切换显示隐藏源（复用旧版秘密模块交互）
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                child: Row(
                  children: [
                    GestureDetector(
                      onLongPress: () {
                        ref
                            .read(appSettingsProvider.notifier)
                            .toggleHiddenSourcesVisible();
                        final next = !(ref
                                .read(appSettingsProvider)
                                .value
                                ?.showHiddenSources ??
                            false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              next ? '已显示已隐藏的解析源' : '已隐藏私密解析源',
                            ),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          Text(
                            '解析源',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                          if (showHidden) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: colors.accentRed,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: () => _openDownloadScanner(context),
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                      label: const Text('扫描导入'),
                    ),
                  ],
                ),
              ),
            ),

            visible.when(
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2.2)),
              ),
              error: (err, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: Text('读取源列表失败：$err')),
              ),
              data: (entries) {
                if (entries.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 68,
                                height: 68,
                                decoration: BoxDecoration(
                                  color: colors.mutedSurface,
                                  borderRadius: BorderRadius.circular(22),
                                ),
                                child: Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 32,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                '尚未添加解析源',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '本应用不提供任何线上导入入口。请将 .ysp.json 或 .js 解析源下载到手机 Download 目录后，点击下方按钮扫描导入。',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.subtleText,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 22),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      _openDownloadScanner(context),
                                  icon: const Icon(
                                    Icons.qr_code_scanner_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('扫描下载目录导入'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  onPressed: () =>
                                      _pickLocalSourceFile(context, ref),
                                  child: const Text('从本地文件选择器导入'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      for (var i = 0; i < entries.length; i++) ...[
                        _SourceModuleCard(
                          entry: entries[i],
                          onTap: () {
                            ref
                                .read(activeSourceIdProvider.notifier)
                                .select(entries[i].manifest.id);
                            context.push(
                              AppRoutePaths.sourceFeed,
                              extra: SourceFeedRouteArgs(
                                source: entries[i].manifest,
                              ),
                            );
                          },
                          onLongPress: () =>
                              _showSourceActions(context, ref, entries[i]),
                          onMoreTap: () =>
                              _showSourceActions(context, ref, entries[i]),
                          onSearchTap: (entries[i].manifest.capabilities.isEmpty ||
                                  entries[i].manifest.capabilities.contains(
                                        SourceCapability.search,
                                      ))
                              ? () {
                                  context.push(
                                    AppRoutePaths.search,
                                    extra: SearchRouteArgs(
                                      initialSourceId: entries[i].manifest.id,
                                    ),
                                  );
                                }
                              : null,
                        ),
                        const SizedBox(height: 12),
                      ],
                      // 底部快速扫码导入条（参考旧版 HomeFragment 底部添加模块卡片）
                      InkWell(
                        onTap: () => _openDownloadScanner(context),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: colors.cardBorder,
                              width: 0.75,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 18,
                                color: colors.subtleText,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '扫描下载目录添加更多解析源',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.subtleText,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceModuleCard extends StatelessWidget {
  const _SourceModuleCard({
    required this.entry,
    required this.onTap,
    required this.onLongPress,
    required this.onMoreTap,
    this.onSearchTap,
  });

  final InstalledSourceEntry entry;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMoreTap;
  final VoidCallback? onSearchTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final m = entry.manifest;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.cardBorder, width: 0.75),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                m.name.isNotEmpty ? m.name.substring(0, 1) : '源',
                style: TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                      ),
                      if (entry.record.isHidden) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accentRed.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '隐藏',
                            style: TextStyle(
                              color: colors.accentRed,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'v${m.version} · ${m.engineType.name.toUpperCase()}${m.description.trim().isNotEmpty ? " · ${m.description}" : ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.subtleText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (onSearchTap != null)
              IconButton(
                tooltip: '站内搜索',
                onPressed: onSearchTap,
                icon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: colors.subtleText,
                ),
              ),
            IconButton(
              tooltip: '源操作菜单',
              onPressed: onMoreTap,
              icon: Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: colors.subtleText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
