/// Pilihan "Ingatkan Saya" (sama dengan yang ada di layar Konfirmasi).
class ReminderPreset {
  const ReminderPreset(this.label, this.before);

  final String label;
  final Duration before;
}

const reminderPresets = <ReminderPreset>[
  ReminderPreset('1 hari sebelumnya', Duration(days: 1)),
  ReminderPreset('3 jam sebelumnya', Duration(hours: 3)),
  ReminderPreset('1 jam sebelumnya', Duration(hours: 1)),
];

/// Kunci per menit, supaya dua waktu dianggap sama kalau beda di bawah 1 menit.
int minuteKey(DateTime t) => t.toUtc().millisecondsSinceEpoch ~/ 60000;

/// Satu baris tabel `reminders` (jadwal notifikasi milik satu tugas).
class Reminder {
  const Reminder({
    required this.id,
    required this.taskId,
    required this.remindAt,
    required this.status,
  });

  final String id;
  final String taskId;
  final DateTime remindAt;

  /// 'scheduled', 'sent', atau 'cancelled'.
  final String status;

  bool get isScheduled => status == 'scheduled';

  factory Reminder.fromMap(Map<String, dynamic> m) {
    return Reminder(
      id: '${m['id']}',
      taskId: '${m['task_id']}',
      remindAt: DateTime.parse(m['remind_at'] as String).toLocal(),
      status: (m['status'] as String?) ?? 'scheduled',
    );
  }
}
