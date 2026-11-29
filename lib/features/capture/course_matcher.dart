import '../courses/course_repository.dart';

String _norm(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Menebak mata kuliah dari teks tugas. Mengembalikan null kalau tidak yakin.
///
/// 1. Nama lengkap mata kuliah muncul sebagai kata utuh di teks, atau
/// 2. Nama punya >= 2 kata bermakna (> 3 huruf) dan semuanya ada di teks.
Course? detectCourse(String text, List<Course> courses) {
  final hay = ' ${_norm(text)} ';
  Course? best;
  var bestScore = 0;

  for (final c in courses) {
    final name = _norm(c.name);
    if (name.isEmpty) continue;

    var score = 0;
    if (hay.contains(' $name ')) {
      score = 1000 + name.length;
    } else {
      final words = name.split(' ').where((w) => w.length > 3).toList();
      if (words.length >= 2 && words.every((w) => hay.contains(' $w '))) {
        score = words.length * 10;
      }
    }

    if (score > bestScore) {
      bestScore = score;
      best = c;
    }
  }
  return best;
}
