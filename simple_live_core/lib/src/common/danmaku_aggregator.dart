import '../model/live_message.dart';

/// 聚合后的弹幕数据。
class DanmakuEmission {
  const DanmakuEmission({
    required this.text,
    required this.color,
    required this.count,
  });

  /// 弹幕原文。
  final String text;

  /// 弹幕颜色，取这一组最近一条消息的颜色。
  final LiveMessageColor color;

  /// 当前累计条数。
  final int count;
}

/// 把短时间内的重复弹幕聚合成热词，供固定热词条展示。
///
/// 纯 Dart 实现，不持有定时器：调用方使用 [add] 获取首条上屏事件，
/// 并按固定间隔调用 [hotWords] 刷新热词条。
class DanmakuAggregator {
  DanmakuAggregator({
    this.window = const Duration(seconds: 4),
    this.minMergeCount = 3,
    this.maxGroups = 200,
    this.maxTextLength = 50,
    this.maxHotWords = 3,
  });

  /// 同一文本的聚合时间窗。可在运行时调整，新值从下一次调用起生效。
  Duration window;

  /// 达到多少条后进入热词条。可在运行时调整。
  int minMergeCount;

  /// 同时跟踪的最大分组数，超出时丢弃最久未活跃的组。
  int maxGroups;

  /// 超过该长度的文本不参与聚合。
  int maxTextLength;

  /// 热词条最多展示的条数。可在运行时调整。
  int maxHotWords;

  final Map<String, _DanmakuGroup> _groups = {};

  /// 输入一条聊天消息。
  ///
  /// 返回需要正常上屏的事件：可聚合的消息只在首次出现时返回，
  /// 后续重复由 [hotWords] 展示在热词条里，不再上屏。
  List<DanmakuEmission> add(LiveMessage message, DateTime now) {
    if (!_canMerge(message)) {
      return [
        DanmakuEmission(
          text: message.message,
          color: message.color,
          count: 1,
        ),
      ];
    }

    final key = message.message.trim();
    var group = _groups[key];
    if (group != null && now.difference(group.lastSeen) > window) {
      _groups.remove(key);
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
      return [
        DanmakuEmission(
          text: group.text,
          color: group.color,
          count: 1,
        ),
      ];
    }
    // 重复弹幕不再上屏，只在热词条里累计计数。
    return const [];
  }

  /// 获取当前热词（按出现次数倒序），同时清理过期分组。
  List<DanmakuEmission> hotWords(DateTime now) {
    final expired = <String>[];
    final active = <_DanmakuGroup>[];
    for (final entry in _groups.entries) {
      if (now.difference(entry.value.lastSeen) > window) {
        expired.add(entry.key);
      } else if (entry.value.count >= minMergeCount) {
        active.add(entry.value);
      }
    }
    for (final key in expired) {
      _groups.remove(key);
    }
    active.sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      if (byCount != 0) {
        return byCount;
      }
      return b.lastSeen.compareTo(a.lastSeen);
    });
    return active
        .take(maxHotWords)
        .map(
          (group) => DanmakuEmission(
            text: group.text,
            color: group.color,
            count: group.count,
          ),
        )
        .toList();
  }

  /// 清空所有分组（换房间/退出时调用）。
  void clear() {
    _groups.clear();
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
}

class _DanmakuGroup {
  _DanmakuGroup({
    required this.text,
    required this.color,
    required DateTime seenAt,
  }) : lastSeen = seenAt;

  final String text;
  LiveMessageColor color;
  DateTime lastSeen;
  int count = 0;
}
