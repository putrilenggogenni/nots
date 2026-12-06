import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'reminder_model.dart';

/// Error data layer dengan pesan berbahasa Indonesia.
class ReminderFailure implements Exception {
  const ReminderFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class ReminderRepository {
  static const _table = 'reminders';

  SupabaseClient get _client => Supabase.instance.client;

  /// Read: semua jadwal milik satu tugas, urut waktu.
  Future<List<Reminder>> fetchByTask(String taskId) {
    return _run('fetchByTask', () => _select(taskId));
  }

  /// Create + Delete: samakan jadwal preset dengan pilihan "Ingatkan Saya".
  /// Jadwal preset lama (dihitung dari tenggat lama) dihapus, lalu jadwal
  /// baru (dari tenggat baru) ditambahkan. Tidak memakai UPDATE.
  Future<void> syncPresets({
    required String taskId,
    required DateTime? oldDueAt,
    required DateTime? newDueAt,
    required Set<int> selected,
  }) {
    return _run('syncPresets', () async {
      final existing = await _select(taskId);

      final oldKeys = <int>{};
      if (oldDueAt != null) {
        for (final p in reminderPresets) {
          oldKeys.add(minuteKey(oldDueAt.subtract(p.before)));
        }
      }

      final toDelete = existing
          .where((r) => r.isScheduled && oldKeys.contains(minuteKey(r.remindAt)))
          .toList();
      if (toDelete.isNotEmpty) {
        await _deleteAll(toDelete.map((r) => r.id).toList());
      }

      if (newDueAt == null) return;

      final deletedIds = toDelete.map((r) => r.id).toSet();
      final keptKeys = existing
          .where((r) => r.isScheduled && !deletedIds.contains(r.id))
          .map((r) => minuteKey(r.remindAt))
          .toSet();

      final now = DateTime.now();
      final rows = <Map<String, dynamic>>[];
      for (final i in selected.toList()..sort()) {
        if (i < 0 || i >= reminderPresets.length) continue;
        final at = newDueAt.subtract(reminderPresets[i].before);
        if (!at.isAfter(now)) continue;
        if (keptKeys.contains(minuteKey(at))) continue;
        rows.add(_row(taskId, at));
      }
      if (rows.isNotEmpty) {
        await _client.from(_table).insert(rows);
      }
    });
  }

  /// Create: satu jadwal baru (tunda), default 30 menit dari sekarang.
  Future<void> snooze(
    String taskId, {
    Duration by = const Duration(minutes: 30),
  }) {
    return _run('snooze', () async {
      await _client
          .from(_table)
          .insert(_row(taskId, DateTime.now().add(by)));
    });
  }

  // ---- helper ----

  Future<List<Reminder>> _select(String taskId) async {
    final data = await _client
        .from(_table)
        .select()
        .eq('task_id', taskId)
        .order('remind_at', ascending: true);
    return (data as List)
        .map((e) => Reminder.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Map<String, dynamic> _row(String taskId, DateTime at) {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ReminderFailure('Kamu belum masuk. Masuk dulu ya.');
    }
    return <String, dynamic>{
      'user_id': user.id,
      'task_id': taskId,
      'remind_at': at.toUtc().toIso8601String(),
      'status': 'scheduled',
    };
  }

  /// Hapus beberapa baris. Kalau ada yang tidak terhapus (misalnya ditolak
  /// RLS), lempar error supaya tidak terlihat sukses.
  Future<void> _deleteAll(List<String> ids) async {
    final rows =
        await _client.from(_table).delete().inFilter('id', ids).select('id');
    if (rows.length < ids.length) {
      throw const ReminderFailure(
        'Sebagian jadwal tidak terhapus. Cek aturan RLS tabel reminders.',
      );
    }
  }

  Future<T> _run<T>(String op, Future<T> Function() body) async {
    try {
      return await body();
    } on ReminderFailure {
      rethrow;
    } on PostgrestException catch (e) {
      debugPrint('ReminderRepository $op error: ${e.code} ${e.message}');
      throw ReminderFailure(_message(e));
    } catch (e) {
      debugPrint('ReminderRepository $op network error: ${e.runtimeType}');
      throw const ReminderFailure(
        'Tidak bisa terhubung. Cek koneksi internetmu.',
      );
    }
  }

  String _message(PostgrestException e) {
    switch (e.code) {
      case '42501':
        return 'Belum diizinkan. Cek aturan RLS tabel reminders.';
      case '23503':
        return 'Tugas untuk pengingat ini tidak ditemukan.';
      case 'PGRST204':
      case '42703':
        return 'Kolom tabel reminders belum sesuai: ${e.message}';
      default:
        return 'Gagal memproses jadwal pengingat (kode ${e.code}).';
    }
  }
}