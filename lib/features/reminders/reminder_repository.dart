import 'reminder_model.dart';

/// Error data layer dengan pesan berbahasa Indonesia.
class ReminderFailure implements Exception {
  const ReminderFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class ReminderRepository {
  static final Map<String, List<Reminder>> _memory = {};
  static int _nextId = 1;

  Future<List<Reminder>> fetchByTask(String taskId) async {
    final list = List<Reminder>.of(_memory[taskId] ?? const []);
    list.sort((a, b) => a.remindAt.compareTo(b.remindAt));
    return list;
  }

  Future<void> syncPresets({
    required String taskId,
    required DateTime? oldDueAt,
    required DateTime? newDueAt,
    required Set<int> selected,
  }) async {
    final list = _memory.putIfAbsent(taskId, () => []);

    final oldKeys = <int>{};
    if (oldDueAt != null) {
      for (final p in reminderPresets) {
        oldKeys.add(minuteKey(oldDueAt.subtract(p.before)));
      }
    }
    list.removeWhere(
      (r) => r.isScheduled && oldKeys.contains(minuteKey(r.remindAt)),
    );

    if (newDueAt == null) return;
    final now = DateTime.now();
    for (final i in selected.toList()..sort()) {
      if (i < 0 || i >= reminderPresets.length) continue;
      final at = newDueAt.subtract(reminderPresets[i].before);
      if (!at.isAfter(now)) continue;
      list.add(
        Reminder(
          id: 'lokal-${_nextId++}',
          taskId: taskId,
          remindAt: at,
          status: 'scheduled',
        ),
      );
    }
  }

  Future<void> snooze(
    String taskId, {
    Duration by = const Duration(minutes: 30),
  }) async {
    final list = _memory.putIfAbsent(taskId, () => []);
    list.add(
      Reminder(
        id: 'lokal-${_nextId++}',
        taskId: taskId,
        remindAt: DateTime.now().add(by),
        status: 'scheduled',
      ),
    );
  }
}
