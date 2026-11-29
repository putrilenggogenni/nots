import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/nots_buttons.dart';
import 'add_course_sheet.dart';
import 'course_colors.dart';
import 'course_repository.dart';
import 'courses_empty_view.dart';
import 'edit_course_sheet.dart';

/// Layar "Mata Kuliah", dibuka dari Pengaturan.
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  final _repo = CourseRepository();

  List<Course>? _courses; // null = belum selesai dimuat
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final courses = await _repo.fetchAll();
      if (!mounted) return;
      setState(() {
        _courses = courses;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      if (_courses == null) {
        setState(() {
          _error = '$e';
        });
      } else {
        _snack('$e');
      }
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addCourse() async {
    final saved = await showAddCourseSheet(context);
    if (saved != true || !mounted) return;
    _snack('Mata kuliah ditambahkan.');
    await _load();
  }

  Future<void> _editCourse(Course course) async {
    final result = await showEditCourseSheet(context, course);
    if (result == null || !mounted) return;
    _snack(
      result == CourseEditResult.updated
          ? 'Perubahan disimpan.'
          : 'Mata kuliah dihapus.',
    );
    await _load();
  }

  Future<void> _deleteCourse(Course course) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: Text(
          'Hapus mata kuliah?',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            height: 24 / 18,
            fontWeight: FontWeight.w600,
            color: NotsColors.textPrimary,
          ),
        ),
        content: Text(
          '“${course.name}” akan dihapus dari daftarmu. Tindakan ini tidak bisa dibatalkan.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 14,
            height: 20 / 14,
            color: NotsColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: NotsColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Hapus',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                color: NotsColors.error,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await _repo.delete(course.id);
      if (!mounted) return;
      _snack('Mata kuliah dihapus.');
      await _load();
    } catch (e) {
      if (!mounted) return;
      _snack('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = _courses;

    return Scaffold(
      backgroundColor: NotsColors.background,
      appBar: AppBar(
        toolbarHeight: 64,
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: NotsColors.background,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, size: 20),
          color: NotsColors.textPrimary,
        ),
        title: Text(
          'Mata Kuliah',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            height: 24 / 18,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.45,
            color: NotsColors.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Profil',
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const CircleAvatar(
                radius: 16,
                backgroundColor: NotsColors.primaryDark,
                child: Icon(
                  Icons.person_outline,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: courses == null ? _loadingOrError() : _content(courses),
      ),
    );
  }

  Widget _loadingOrError() {
    final error = _error;
    if (error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              error,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: NotsColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                setState(() {
                  _error = null;
                });
                _load();
              },
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(List<Course> courses) {
    return Column(
      children: [
        Expanded(
          child: courses.isEmpty ? _emptyState() : _courseList(courses),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: NotsPrimaryButton(
            label: 'Tambah mata kuliah',
            leadingIcon: Icons.add,
            showArrow: false,
            onPressed: _addCourse,
          ),
        ),
      ],
    );
  }

  /// Di tengah layar, tapi tetap bisa digulir di layar pendek.
  Widget _emptyState() {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Center(child: CoursesEmptyView()),
          ),
        ),
      ),
    );
  }

  Widget _courseList(List<Course> courses) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: _activeChip(courses.length),
          ),
          const SizedBox(height: 12),
          Text(
            'Daftar Perkuliahan',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              height: 24 / 18,
              fontWeight: FontWeight.w700,
              color: NotsColors.textPrimary,
            ),
          ),
          Text(
            'Kelola jadwal & pengingat tugas aktif kamu',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              height: 16 / 12,
              color: NotsColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          for (final course in courses)
            Padding(
              key: ValueKey(course.id),
              padding: const EdgeInsets.only(bottom: 14),
              child: _CourseCard(
                course: course,
                onTap: () => _editCourse(course),
                onDelete: () => _deleteCourse(course),
              ),
            ),
          const SizedBox(height: 8),
          _tipsBox(),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _activeChip(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: NotsColors.mint60,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: NotsColors.primaryDark,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count Mata Kuliah Aktif',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              height: 14 / 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.22,
              color: NotsColors.tealText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tipsBox() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: NotsColors.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.lightbulb_outline,
              size: 16,
              color: NotsColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Tips NOTS: ',
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(
                    text:
                        'Hubungkan setiap mata kuliah dengan grup belajar atau asisten dosen untuk update tugas lebih cepat.',
                  ),
                ],
              ),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                height: 16 / 11,
                color: NotsColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    required this.course,
    required this.onTap,
    required this.onDelete,
  });

  final Course course;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final lecturer = course.lecturer?.trim() ?? '';
    final color = courseColorFromHex(course.colorHex);
    final halo = Color.alphaBlend(color.withAlpha(51), Colors.white);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
            child: Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: halo,
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        course.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          height: 22 / 16,
                          fontWeight: FontWeight.w600,
                          color: NotsColors.textPrimary,
                        ),
                      ),
                      if (lecturer.isNotEmpty)
                        Row(
                          children: [
                            const Icon(
                              Icons.badge_outlined,
                              size: 14,
                              color: NotsColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                lecturer,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  height: 16 / 12,
                                  color: NotsColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                // TODO: badge "N pengingat" dipasang di sini kalau data tugas sudah ada.
                IconButton(
                  tooltip: 'Hapus ${course.name}',
                  onPressed: onDelete,
                  icon: const _TrashIcon(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ikon tong sampah 
class _TrashIcon extends StatelessWidget {
  const _TrashIcon();

  static const double _size = 20;

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(
      size: Size(_size, _size),
      painter: _TrashPainter(NotsColors.textSecondary),
    );
  }
}

class _TrashPainter extends CustomPainter {
  const _TrashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Digambar pada kanvas 24 x 24, lalu diskalakan.
    canvas.scale(size.width / 24, size.height / 24);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 2.2;

    // Tutup.
    canvas.drawLine(const Offset(3.5, 5.5), const Offset(20.5, 5.5), stroke);

    // Pegangan di atas tutup.
    final handle = Path()
      ..moveTo(9, 5.5)
      ..lineTo(9, 3.2)
      ..lineTo(15, 3.2)
      ..lineTo(15, 5.5);
    canvas.drawPath(handle, stroke);

    // Badan tong.
    final body = Path()
      ..moveTo(5.8, 5.5)
      ..lineTo(6.8, 19.5)
      ..quadraticBezierTo(6.9, 21, 8.4, 21)
      ..lineTo(15.6, 21)
      ..quadraticBezierTo(17.1, 21, 17.2, 19.5)
      ..lineTo(18.2, 5.5);
    canvas.drawPath(body, stroke);

    // Dua garis tebal di dalam tong.
    canvas.drawLine(const Offset(9.8, 9.5), const Offset(9.8, 16.5), stroke);
    canvas.drawLine(const Offset(14.2, 9.5), const Offset(14.2, 16.5), stroke);
  }

  @override
  bool shouldRepaint(_TrashPainter oldDelegate) => oldDelegate.color != color;
}