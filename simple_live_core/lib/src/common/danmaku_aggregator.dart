import '../model/live_message.dart';

/// 合并后需要上屏的一条弹幕。
class DanmakuEmission {
  const DanmakuEmission({
    required this.text,
    required this.color,
    required this.count,
  });

  /// 展示文本，count > 1 时带 “×N”。
  final String text;

  /// 弹幕颜色，取这一组最近一条消息的颜色。
  final LiveMessageColor color;

  /// 当前累计条数。
  final int count;
}

/// 把短时间内的重复弹幕合并成带计数的单条弹幕。
///
/// 纯 Dart 实现，不持有定时器：调用方使用 [add] 的返回值，
/// 并按固定间隔调用 [flush] 获取窗口结束/节流补发的事件。
class DanmakuAggregator {
  DanmakuAggregator({
    this.window = const Duration(seconds: 4),
    this.minMergeCount = 3,
    this.throttle = const Duration(milliseconds: 1500),
    this.maxGroups = 200,
    this.maxTextLength = 50,
  });

  /// 同一文本的聚合时间窗。
  final Duration window;

  /// 达到多少条时第一次补发 “×N”。
  final int minMergeCount;

  /// 两次补发之间的最短间隔。
  final Duration throttle;

  /// 同时跟踪的最大分组数，超出时丢弃最久未活跃的组。
  final int maxGroups;

  /// 超过该长度的文本不参与合并。
  final int maxTextLength;

  final Map<String, _DanmakuGroup> _groups = {};

  /// 输入一条聊天消息，返回需要立即上屏的事件。
  List<DanmakuEmission> add(LiveMessage message, DateTime now) {
    final out = <DanmakuEmission>[];
    if (!_canMerge(message)) {
      out.add(DanmakuEmission(
        text: message.message,
        color: message.color,
        count: 1,
      ));
      return out;
    }

    final key = message.message.trim();
    var group = _groups[key];
    if (group != null && now.difference(group.lastSeen) > window) {
      // 窗口已结束但定时器还没来清理：先补发旧组的最终计数。
      final finalEmission = _finishGroup(group);
      if (finalEmission != null) {
        out.add(finalEmission);
      }
      group = null;
    }
    if (group == null) {
      group = _DanmakuGroup(
        text: message.message,
        color: message.color,
        seenAt: now,
      );
      _groups[key] = group;
      _enforceLimit();
    }

    group.count += 1;
    group.lastSeen = now;
    group.color = message.color;

    if (group.count == 1) {
      // 第一条照常上屏。
      group.lastEmittedCount = 1;
      out.add(DanmakuEmission(
        text: group.text,
        color: group.color,
        count: 1,
      ));
      return out;
    }

    if (group.count < minMergeCount) {
      // 还没到合并门槛：重复项先不上屏。
      return out;
    }

    // 达到最小条数、计数翻倍，或距离上次补发超过节流间隔时补发一条。
    final dueByMilestone = group.count == minMergeCount ||
        group.count >= group.lastEmittedCount * 2;
    final dueByThrottle = now.difference(group.lastEmitAt) >= throttle;
    if (dueByMilestone || dueByThrottle) {
      group.lastEmittedCount = group.count;
      group.lastEmitAt = now;
      out.add(DanmakuEmission(
        text: _displayText(group.text, group.count),
        color: group.color,
        count: group.count,
      ));
    }
    return out;
  }

  /// 定时调用：结束超时分组并补发最终计数。
  List<DanmakuEmission> flush(DateTime now) {
    final out = <DanmakuEmission>[];
    final expired = <String>[];
    for (final entry in _groups.entries) {
      if (now.difference(entry.value.lastSeen) > window) {
        expired.add(entry.key);
        final emission = _finishGroup(entry.value);
        if (emission != null) {
          out.add(emission);
        }
      }
    }
    for (final key in expired) {
      _groups.remove(key);
    }
    return out;
  }

  /// 清空所有分组（换房间/退出时调用）。
  void clear() {
    _groups.clear();
  }

  DanmakuEmission? _finishGroup(_DanmakuGroup group) {
    if (group.count < minMergeCount || group.count <= group.lastEmittedCount) {
      return null;
    }
    group.lastEmittedCount = group.count;
    return DanmakuEmission(
      text: _displayText(group.text, group.count),
      color: group.color,
      count: group.count,
    );
  }

  void _enforceLimit() {
    if (_groups.length <= maxGroups) {
      return;
    }
    final keys = _groups.keys.toList()
      ..sort((a, b) {
        return _groups[a]!.lastSeen.compareTo(_groups[b]!.lastSeen);
      });
    final removeCount = _groups.length - maxGroups;
    for (var i = 0; i < removeCount; i++) {
      _groups.remove(keys[i]);
    }
  }

  bool _canMerge(LiveMessage message) {
    if (message.type != LiveMessageType.chat) {
      return false;
    }
    final text = message.message.trim();
    if (text.isEmpty || text.length > maxTextLength) {
      return false;
    }
    if (text.contains('@') ||
        text.contains('http://') ||
        text.contains('https://') ||
        text.contains('www.') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return false;
    }
    return true;
  }

  String _displayText(String text, int count) {
    return count > 1 ? '$text ×$count' : text;
  }
}

class _DanmakuGroup {
  _DanmakuGroup({
    required this.text,
    required this.color,
    required DateTime seenAt,
  })  : lastSeen = seenAt,
        lastEmitAt = seenAt;

  final String text;
  LiveMessageColor color;
  DateTime lastSeen;
  DateTime lastEmitAt;
  int count = 0;
  int lastEmittedCount = 0;
}
