import 'package:flutter_test/flutter_test.dart';

import 'package:nots/features/capture/course_matcher.dart';
import 'package:nots/features/courses/course_repository.dart';

void main() {
  const courses = [
    Course(id: '1', name: 'Metodologi Penelitian'),
    Course(id: '2', name: 'Fisika'),
    Course(id: '3', name: 'Pemrograman Web Lanjut'),
  ];

  test('nama lengkap ada di teks', () {
    final c = detectCourse(
      'Tugas bab 2 Metodologi Penelitian dikumpul Senin',
      courses,
    );
    expect(c?.id, '1');
  });

  test('satu kata, huruf besar kecil tidak masalah', () {
    expect(detectCourse('Laporan fisika besok jam 3 sore', courses)?.id, '2');
  });

  test('kata tersebar tetap cocok kalau semua kata bermakna ada', () {
    final c = detectCourse('Praktikum web pemrograman lanjut jam 8', courses);
    expect(c?.id, '3');
  });

  test('tidak ada yang cocok', () {
    expect(detectCourse('Kumpul tugas minggu depan', courses), isNull);
  });

  test('daftar kosong', () {
    expect(detectCourse('Fisika besok', const []), isNull);
  });
}
