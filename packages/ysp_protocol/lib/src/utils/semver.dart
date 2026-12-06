/// 轻量级 SemVer 版本解析与比较器（替代旧版全等字符串对比版本的缺陷）。
class SemVer implements Comparable<SemVer> {
  const SemVer({
    required this.major,
    required this.minor,
    required this.patch,
    this.preRelease = '',
  });

  /// 主版本号。
  final int major;

  /// 次版本号。
  final int minor;

  /// 修订版本号。
  final int patch;

  /// 预发布标识（如 beta.1）。
  final String preRelease;

  static final RegExp _pattern = RegExp(
    r'^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?(?:-([0-9A-Za-z.-]+))?(?:\+[0-9A-Za-z.-]+)?$',
  );

  /// 尝试解析版本字符串，解析失败时返回 null。
  static SemVer? tryParse(String raw) {
    final trimmed = raw.trim();
    final match = _pattern.firstMatch(trimmed);
    if (match == null) return null;
    return SemVer(
      major: int.parse(match.group(1)!),
      minor: int.tryParse(match.group(2) ?? '0') ?? 0,
      patch: int.tryParse(match.group(3) ?? '0') ?? 0,
      preRelease: match.group(4) ?? '',
    );
  }

  /// 判断当前版本是否严格高于 [other]。
  bool isNewerThan(SemVer other) => compareTo(other) > 0;

  @override
  int compareTo(SemVer other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (preRelease.isEmpty && other.preRelease.isNotEmpty) return 1;
    if (preRelease.isNotEmpty && other.preRelease.isEmpty) return -1;
    return preRelease.compareTo(other.preRelease);
  }

  /// 比较两个字符串版本号：若 [candidate] 比 [current] 更新则返回 true。
  static bool hasUpdate({
    required String current,
    required String candidate,
  }) {
    final cur = tryParse(current);
    final next = tryParse(candidate);
    if (cur == null || next == null) {
      return candidate.trim().isNotEmpty && candidate.trim() != current.trim();
    }
    return next.isNewerThan(cur);
  }

  @override
  String toString() {
    final base = '$major.$minor.$patch';
    return preRelease.isEmpty ? base : '$base-$preRelease';
  }
}
