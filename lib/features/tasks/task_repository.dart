import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'task_model.dart';

/// Error data layer dengan pesan berbahasa Indonesia.
class TaskFailure implements Exception {
  const TaskFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class TaskRepository {
  SupabaseClient get _client => Supabase.instance.client;

  /// Mengembalikan id tugas yang baru disimpan.
  ///
  /// Kalau [dueAt] ada, jadwal notifikasi ikut dibuat di tabel `reminders`
  /// untuk tiap durasi di [remindBefore] (jadwal yang sudah lewat dilewati).
  /// Kalau jadwal gagal dibuat, tugasnya dibatalkan supaya tidak setengah jadi.
  Future<String> createTask({
    required String title,
    DateTime? dueAt,
    String? rawText,
    String source = 'clipboard',
    String? courseId,
    List<Duration> remindBefore = const [],
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const TaskFailure('Kamu belum masuk. Masuk dulu ya.');
    }

    String? id;
    try {
      final payload = <String, dynamic>{
        'user_id': user.id,
        'title': title,
        'raw_text': rawText,
        'source': source,
      };
      if (dueAt != null) {
        payload['due_at'] = dueAt.toUtc().toIso8601String();
      }
      if (courseId != null) {
        payload['course_id'] = courseId;
      }
      final row = await _client
          .from('tasks')
          .insert(payload)
          .select('id')
          .single();
      id = row['id'] as String;

      if (dueAt != null && remindBefore.isNotEmpty) {
        final now = DateTime.now();
        final reminders = <Map<String, dynamic>>[];
        for (final before in remindBefore) {
          final at = dueAt.subtract(before);
          if (!at.isAfter(now)) continue;
          reminders.add({
            'user_id': user.id,
            'task_id': id,
            'remind_at': at.toUtc().toIso8601String(),
          });
        }
        if (reminders.isNotEmpty) {
          await _client.from('reminders').insert(reminders);
        }
      }
      return id;
    } on PostgrestException catch (e) {
      debugPrint('TaskRepository createTask error: ${e.code} ${e.message}');
      await _discard(id);
      throw const TaskFailure('Gagal menyimpan tugas. Coba lagi.');
    } catch (e) {
      debugPrint('TaskRepository createTask network error: ${e.runtimeType}');
      await _discard(id);
      throw const TaskFailure('Tidak bisa terhubung. Cek koneksi internetmu.');
    }
  }

  /// Membatalkan tugas yang sudah masuk tapi jadwal pengingatnya gagal.
  Future<void> _discard(String? id) async {
    if (id == null) return;
    try {
      await _client.from('tasks').delete().eq('id', id);
    } catch (e) {
      debugPrint('TaskRepository discard error: ${e.runtimeType}');
    }
  }

  Future<List<Task>> fetchAll() async {
    try {
      final data = await _client
          .from('tasks')
          .select('*, courses(name)')
          .order('due_at', ascending: true, nullsFirst: false);
      return (data as List)
          .map((e) => Task.fromMap(e as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (e) {
      debugPrint('TaskRepository fetchAll error: ${e.code} ${e.message}');
      throw const TaskFailure('Gagal memuat tugas. Coba lagi.');
    } catch (e) {
      debugPrint('TaskRepository fetchAll network error: ${e.runtimeType}');
      throw const TaskFailure('Tidak bisa terhubung. Cek koneksi internetmu.');
    }
  }

  Future<void> setDone(String id, bool done) async {
    await _write(
      () => _client
          .from('tasks')
          .update({
            'status': done ? 'done' : 'todo',
            'completed_at': done
                ? DateTime.now().toUtc().toIso8601String()
                : null,
          })
          .eq('id', id)
          .select(),
      'Gagal mengubah status tugas.',
    );
  }

  Future<void> updateTask(
    String id, {
    required String title,
    DateTime? dueAt,
    String? notes,
    String? courseId,
  }) async {
    await _write(
      () => _client
          .from('tasks')
          .update({
            'title': title,
            'due_at': dueAt?.toUtc().toIso8601String(),
            'notes': notes,
            'course_id': courseId,
          })
          .eq('id', id)
          .select(),
      'Gagal menyimpan perubahan.',
    );
  }

  Future<void> deleteTask(String id) async {
    // Jadwal pengingat dihapus dulu supaya tidak menahan penghapusan tugas.
    try {
      await _client.from('reminders').delete().eq('task_id', id);
    } on PostgrestException catch (e) {
      debugPrint(
        'TaskRepository delete reminders error: ${e.code} ${e.message}',
      );
      throw const TaskFailure('Gagal menghapus tugas.');
    } catch (e) {
      debugPrint(
        'TaskRepository delete reminders network error: ${e.runtimeType}',
      );
      throw const TaskFailure('Tidak bisa terhubung. Cek koneksi internetmu.');
    }
    await _write(
      () => _client.from('tasks').delete().eq('id', id).select(),
      'Gagal menghapus tugas.',
    );
  }

  /// Jika tidak ada baris yang berubah, biasanya aturan RLS belum diizinkan.
  Future<void> _write(
    Future<List<Map<String, dynamic>>> Function() action,
    String failMessage,
  ) async {
    try {
      final rows = await action();
      if (rows.isEmpty) throw TaskFailure(failMessage);
    } on TaskFailure {
      rethrow;
    } on PostgrestException catch (e) {
      debugPrint('TaskRepository write error: ${e.code} ${e.message}');
      throw TaskFailure(failMessage);
    } catch (e) {
      debugPrint('TaskRepository write network error: ${e.runtimeType}');
      throw const TaskFailure('Tidak bisa terhubung. Cek koneksi internetmu.');
    }
  }
}
