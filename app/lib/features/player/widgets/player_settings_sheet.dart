import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ysp_protocol/ysp_protocol.dart';

/// 视频画面填充与比例模式。
enum PlayerAspectMode {
  /// 自适应原始比例完整居中显示。
  contain('自适应'),

  /// 等比裁切铺满屏幕。
  cover('铺满裁剪'),

  /// 强制拉伸填满画面。
  fill('拉伸全屏'),

  /// 锁定 16:9 宽屏比例。
  ratio16x9('16:9'),

  /// 锁定 4:3 经典比例。
  ratio4x3('4:3');

  const PlayerAspectMode(this.label);

  /// 中文展示标签。
  final String label;
}

/// 定时关闭选项枚举。
enum SleepTimerPreset {
  off(0, '关闭'),
  afterCurrent(-1, '播完当前集'),
  min15(15, '15分钟'),
  min30(30, '30分钟'),
  min60(60, '60分钟');

  const SleepTimerPreset(this.minutes, this.label);

  /// 分钟数（0 表示关闭，-1 表示播完当前集后暂停）。
  final int minutes;

  /// 中文标签。
  final String label;
}

/// 播放器设置弹窗状态快照。
class PlayerSettingsData {
  const PlayerSettingsData({
    required this.playbackSpeed,
    required this.aspectMode,
    required this.skipIntroSec,
    required this.skipOutroSec,
    required this.loopPlay,
    required this.autoPlayNext,
    required this.sleepTimer,
    required this.danmakuEnabled,
    required this.danmakuOpacity,
    required this.danmakuFontSize,
    required this.danmakuAreaRatio,
    required this.availableStreams,
    required this.selectedStreamIndex,
    required this.selectedSubtitleIndex,
  });

  final double playbackSpeed;
  final PlayerAspectMode aspectMode;
  final int skipIntroSec;
  final int skipOutroSec;
  final bool loopPlay;
  final bool autoPlayNext;
  final SleepTimerPreset sleepTimer;
  final bool danmakuEnabled;
  final double danmakuOpacity;
  final double danmakuFontSize;
  final double danmakuAreaRatio;
  final List<PlayableStream> availableStreams;
  final int selectedStreamIndex;
  final int selectedSubtitleIndex;
}

/// 商业级播放器设置面板弹窗（支持倍速、清晰度、画面比例、跳过片头片尾、定时关闭与弹幕细调）。
class PlayerSettingsSheet extends StatefulWidget {
  const PlayerSettingsSheet({
    super.key,
    required this.initial,
    required this.onSpeedChanged,
    required this.onAspectChanged,
    required this.onSkipTimesChanged,
    required this.onLoopChanged,
    required this.onAutoNextChanged,
    required this.onSleepTimerChanged,
    required this.onDanmakuChanged,
    required this.onStreamSelected,
    required this.onSubtitleSelected,
    this.onSaveSkipAsDefault,
  });

  final PlayerSettingsData initial;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<PlayerAspectMode> onAspectChanged;
  final void Function(int introSec, int outroSec) onSkipTimesChanged;
  final ValueChanged<bool> onLoopChanged;
  final ValueChanged<bool> onAutoNextChanged;
  final ValueChanged<SleepTimerPreset> onSleepTimerChanged;
  final void Function({
    bool? enabled,
    double? opacity,
    double? fontSize,
    double? areaRatio,
  }) onDanmakuChanged;
  final ValueChanged<int> onStreamSelected;
  final ValueChanged<int> onSubtitleSelected;
  final void Function(int introSec, int outroSec)? onSaveSkipAsDefault;

  @override
  State<PlayerSettingsSheet> createState() => _PlayerSettingsSheetState();
}

class _PlayerSettingsSheetState extends State<PlayerSettingsSheet> {
  static const List<double> _speeds = [
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    2.0,
    2.5,
    3.0,
  ];

  late double _speed;
  late PlayerAspectMode _aspectMode;
  late int _skipIntroSec;
  late int _skipOutroSec;
  late bool _loopPlay;
  late bool _autoPlayNext;
  late SleepTimerPreset _sleepTimer;
  late bool _danmakuEnabled;
  late double _danmakuOpacity;
  late double _danmakuFontSize;
  late double _danmakuAreaRatio;
  late int _selectedStreamIndex;
  late int _selectedSubtitleIndex;

  @override
  void initState() {
    super.initState();
    final d = widget.initial;
    _speed = d.playbackSpeed;
    _aspectMode = d.aspectMode;
    _skipIntroSec = d.skipIntroSec;
    _skipOutroSec = d.skipOutroSec;
    _loopPlay = d.loopPlay;
    _autoPlayNext = d.autoPlayNext;
    _sleepTimer = d.sleepTimer;
    _danmakuEnabled = d.danmakuEnabled;
    _danmakuOpacity = d.danmakuOpacity;
    _danmakuFontSize = d.danmakuFontSize;
    _danmakuAreaRatio = d.danmakuAreaRatio;
    _selectedStreamIndex = d.selectedStreamIndex;
    _selectedSubtitleIndex = d.selectedSubtitleIndex;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currentStream = widget.initial.availableStreams.isNotEmpty
        ? widget.initial.availableStreams[
            _selectedStreamIndex.clamp(0, widget.initial.availableStreams.length - 1)]
        : null;
    final subtitles = currentStream?.subtitles ?? const <SubtitleTrack>[];

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, color: theme.colorScheme.primary),
                    const SizedBox(width: 10),
                    Text(
                      '播放设置与控制',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: '关闭面板',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    const _SectionHeader(title: '播放倍速', icon: Icons.speed_rounded),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _speeds.map((s) {
                        final selected = (_speed - s).abs() < 0.01;
                        return ChoiceChip(
                          label: Text('${s}x'),
                          selected: selected,
                          onSelected: (_) {
                            setState(() => _speed = s);
                            widget.onSpeedChanged(s);
                          },
                        );
                      }).toList(),
                    ),
                    if (widget.initial.availableStreams.length > 1) ...[
                      const SizedBox(height: 20),
                      const _SectionHeader(
                        title: '清晰度切换',
                        icon: Icons.high_quality_rounded,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: List.generate(
                          widget.initial.availableStreams.length,
                          (idx) {
                            final st = widget.initial.availableStreams[idx];
                            final label = (st.quality?.trim().isNotEmpty ?? false)
                                ? st.quality!
                                : (idx == 0 ? '默认画质' : '线路 ${idx + 1}');
                            return ChoiceChip(
                              label: Text(label),
                              selected: _selectedStreamIndex == idx,
                              onSelected: (_) {
                                setState(() => _selectedStreamIndex = idx);
                                widget.onStreamSelected(idx);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                    if (subtitles.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      const _SectionHeader(
                        title: '外挂字幕轨',
                        icon: Icons.subtitles_rounded,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('关闭字幕'),
                            selected: _selectedSubtitleIndex == -1,
                            onSelected: (_) {
                              setState(() => _selectedSubtitleIndex = -1);
                              widget.onSubtitleSelected(-1);
                            },
                          ),
                          ...List.generate(subtitles.length, (idx) {
                            final sub = subtitles[idx];
                            return ChoiceChip(
                              label: Text(sub.label),
                              selected: _selectedSubtitleIndex == idx,
                              onSelected: (_) {
                                setState(() => _selectedSubtitleIndex = idx);
                                widget.onSubtitleSelected(idx);
                              },
                            );
                          }),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    const _SectionHeader(
                      title: '画面比例与填充',
                      icon: Icons.aspect_ratio_rounded,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: PlayerAspectMode.values.map((mode) {
                        return ChoiceChip(
                          label: Text(mode.label),
                          selected: _aspectMode == mode,
                          onSelected: (_) {
                            setState(() => _aspectMode = mode);
                            widget.onAspectChanged(mode);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Expanded(
                          child: _SectionHeader(
                            title: '跳过片头与片尾（自动生效）',
                            icon: Icons.skip_next_rounded,
                          ),
                        ),
                        if (widget.onSaveSkipAsDefault != null)
                          TextButton.icon(
                            onPressed: () {
                              widget.onSaveSkipAsDefault!(
                                _skipIntroSec,
                                _skipOutroSec,
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('已将当前片头/片尾时长设为全局默认'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                            label: const Text('设为默认'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _SkipTimeStepperCard(
                      label: '跳过片头',
                      seconds: _skipIntroSec,
                      onChanged: (val) {
                        setState(() => _skipIntroSec = val);
                        widget.onSkipTimesChanged(_skipIntroSec, _skipOutroSec);
                      },
                    ),
                    const SizedBox(height: 8),
                    _SkipTimeStepperCard(
                      label: '跳过片尾',
                      seconds: _skipOutroSec,
                      onChanged: (val) {
                        setState(() => _skipOutroSec = val);
                        widget.onSkipTimesChanged(_skipIntroSec, _skipOutroSec);
                      },
                    ),
                    const SizedBox(height: 20),
                    const _SectionHeader(
                      title: '连播与定时关闭',
                      icon: Icons.playlist_play_rounded,
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('单集循环播放'),
                      subtitle: const Text('当前视频播放结束后自动重播'),
                      value: _loopPlay,
                      onChanged: (v) {
                        setState(() => _loopPlay = v);
                        widget.onLoopChanged(v);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('自动连播下一集'),
                      subtitle: const Text('播完或触发跳过片尾时自动切换下一集'),
                      value: _autoPlayNext,
                      onChanged: (v) {
                        setState(() => _autoPlayNext = v);
                        widget.onAutoNextChanged(v);
                      },
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: SleepTimerPreset.values.map((preset) {
                        return ChoiceChip(
                          label: Text(preset.label),
                          selected: _sleepTimer == preset,
                          onSelected: (_) {
                            setState(() => _sleepTimer = preset);
                            widget.onSleepTimerChanged(preset);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    const _SectionHeader(
                      title: '弹幕显示调节',
                      icon: Icons.subtitles_outlined,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('开启弹幕叠加'),
                      value: _danmakuEnabled,
                      onChanged: (v) {
                        setState(() => _danmakuEnabled = v);
                        widget.onDanmakuChanged(enabled: v);
                      },
                    ),
                    if (_danmakuEnabled) ...[
                      _LabeledSlider(
                        label: '不透明度',
                        valueText: '${(_danmakuOpacity * 100).round()}%',
                        value: _danmakuOpacity,
                        min: 0.2,
                        max: 1.0,
                        divisions: 8,
                        onChanged: (v) {
                          setState(() => _danmakuOpacity = v);
                          widget.onDanmakuChanged(opacity: v);
                        },
                      ),
                      _LabeledSlider(
                        label: '弹幕字号',
                        valueText: '${_danmakuFontSize.round()} px',
                        value: _danmakuFontSize,
                        min: 12,
                        max: 28,
                        divisions: 8,
                        onChanged: (v) {
                          setState(() => _danmakuFontSize = v);
                          widget.onDanmakuChanged(fontSize: v);
                        },
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text('显示区域', style: theme.textTheme.bodyMedium),
                          const Spacer(),
                          SegmentedButton<double>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: 0.25, label: Text('1/4屏')),
                              ButtonSegment(value: 0.5, label: Text('半屏')),
                              ButtonSegment(value: 0.75, label: Text('3/4屏')),
                              ButtonSegment(value: 1.0, label: Text('全屏')),
                            ],
                            selected: {_danmakuAreaRatio},
                            onSelectionChanged: (set) {
                              final v = set.first;
                              setState(() => _danmakuAreaRatio = v);
                              widget.onDanmakuChanged(areaRatio: v);
                            },
                          ),
                        ],
                      ),
                    ],
                    if (currentStream != null &&
                        currentStream.url.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      const _SectionHeader(
                        title: '流地址与外部播放',
                        icon: Icons.link_rounded,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: currentStream.url),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('已复制流媒体播放地址'),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.copy_rounded, size: 18),
                              label: const Text('复制流链接'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.tonalIcon(
                              onPressed: () async {
                                final uri = Uri.tryParse(currentStream.url);
                                if (uri != null) {
                                  await launchUrl(
                                    uri,
                                    mode: LaunchMode.externalApplication,
                                  );
                                }
                              },
                              icon: const Icon(Icons.open_in_new_rounded, size: 18),
                              label: const Text('外部应用打开'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _SkipTimeStepperCard extends StatelessWidget {
  const _SkipTimeStepperCard({
    required this.label,
    required this.seconds,
    required this.onChanged,
  });

  final String label;
  final int seconds;
  final ValueChanged<int> onChanged;

  String _formatMinSec(int sec) {
    final m = sec ~/ 60;
    final s = sec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.bodyMedium),
              Text(
                seconds == 0
                    ? '未开启'
                    : '${_formatMinSec(seconds)}（$seconds秒）',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const Spacer(),
          IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            tooltip: '减少 15 秒',
            onPressed: seconds >= 15 ? () => onChanged(seconds - 15) : null,
            icon: const Text('-15', style: TextStyle(fontSize: 12)),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            tooltip: '减少 5 秒',
            onPressed: seconds >= 5
                ? () => onChanged(seconds - 5)
                : (seconds > 0 ? () => onChanged(0) : null),
            icon: const Icon(Icons.remove_rounded, size: 18),
          ),
          IconButton.outlined(
            visualDensity: VisualDensity.compact,
            tooltip: '增加 5 秒',
            onPressed:
                seconds <= 595 ? () => onChanged(seconds + 5) : null,
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
          IconButton.filledTonal(
            visualDensity: VisualDensity.compact,
            tooltip: '增加 15 秒',
            onPressed:
                seconds <= 585 ? () => onChanged(seconds + 15) : null,
            icon: const Text('+15', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(label, style: theme.textTheme.bodyMedium),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(
            valueText,
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
