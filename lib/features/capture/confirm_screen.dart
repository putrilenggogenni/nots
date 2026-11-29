import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/nots_buttons.dart';
import '../../core/widgets/nots_common.dart';
import '../courses/add_course_sheet.dart';
import '../courses/course_colors.dart';
import '../courses/course_repository.dart';
import '../tasks/task_repository.dart';
import 'capture_parser.dart';
import 'course_matcher.dart';

/// Layar "Sudah sesuai?" antara Analisis Catatan dan penyimpanan.
///
/// Dua tampilan sesuai Figma:
///  * Usulan Otomatis: tanggal ketemu, tinggal dicek.
///  * Perlu dicek manual: tanggal tidak ketemu, user mengisi sendiri.
///
/// Tombol "Simpan Pengingat" menyimpan ke tabel `tasks` dan `reminders`, lalu
/// menutup layar ini dengan id tugas baru sebagai hasilnya.
class ConfirmScreen extends StatefulWidget {
  const ConfirmScreen({
    super.key,
    required this.text,
    required this.source,
    required this.parsed,
  });

  final String text;
  final String source;
  final ParsedCapture parsed;

  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

// Warna khusus layar ini (belum ada di NotsColors).
class _C {
  _C._();
  static const amberBg = Color(0xFFFDEFC2);
  static const amberText = Color(0xFF9A4B05);
  static const amberBorder = Color(0xFFE8820C);
  static const amberField = Color(0xFFFFF7DD);
  static const amberHint = Color(0xFFE3A55A);
  static const amberNote = Color(0xFFFFF8E1);
  static const shadow = Color(0x0F000000);
}

/// Jam + menit sederhana. Sengaja bukan TimeOfDay supaya tidak bentrok antara
/// TimeOfDay milik capture_parser (flutter/material) dan milik material_ui.
class _Clock {
  const _Clock(this.hour, this.minute);
  final int hour;
  final int minute;
}

class _ReminderOffset {
  const _ReminderOffset(this.label, this.before);
  final String label;
  final Duration before;
}

const _offsets = [
  _ReminderOffset('1 hari sebelumnya', Duration(days: 1)),
  _ReminderOffset('3 jam sebelumnya', Duration(hours: 3)),
  _ReminderOffset('1 jam sebelumnya', Duration(hours: 1)),
];

const _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];
const _weekdaysId = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String _dateLabel(DateTime d) =>
    '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';
String _timeLabel(_Clock t) =>
    '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

TextStyle _ts(
  double size,
  FontWeight weight,
  Color color, {
  double? height,
  double? spacing,
}) => GoogleFonts.plusJakartaSans(
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: spacing,
);

class _ConfirmScreenState extends State<ConfirmScreen> {
  final _courseRepo = CourseRepository();
  final _taskRepo = TaskRepository();
  bool _saving = false;
  final _title = TextEditingController();

  late final bool _manual = widget.parsed.date == null;
  late DateTime? _date = widget.parsed.date;
  late _Clock? _time = _initialTime();
  late bool _timeDetected = widget.parsed.time != null;

  _Clock? _initialTime() {
    final t = widget.parsed.time;
    if (t != null) return _Clock(t.hour, t.minute);
    if (widget.parsed.date != null) return const _Clock(23, 59);
    return null;
  }

  // Pilihan "Ingatkan Saya"; default 3 jam sebelumnya seperti di Figma.
  final Set<int> _reminders = {1};

  List<Course> _courses = const [];
  Course? _course;
  bool _noCourse = false;
  bool _autoCourse = false;
  bool _loadingCourses = true;
  String? _coursesError;

  late bool _rawOpen = !_manual;

  @override
  void initState() {
    super.initState();
    _title.text = suggestTitle(widget.text);
    _loadCourses();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _loadCourses({Set<String>? previousIds}) async {
    setState(() {
      _loadingCourses = true;
      _coursesError = null;
    });
    try {
      final list = await _courseRepo.fetchAll();
      if (!mounted) return;
      setState(() {
        _courses = list;
        _loadingCourses = false;
        if (previousIds != null) {
          // Setelah "Tambah baru": pilih mata kuliah yang baru muncul.
          final fresh = list.where((c) => !previousIds.contains(c.id));
          if (fresh.isNotEmpty) {
            _course = fresh.first;
            _noCourse = false;
            _autoCourse = false;
          }
        } else {
          _course = detectCourse(widget.text, list);
          _autoCourse = _course != null;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCourses = false;
        _coursesError = e is CourseFailure
            ? e.message
            : 'Tidak bisa memuat mata kuliah.';
      });
    }
  }

  Future<void> _pickCourse() async {
    if (_loadingCourses) return;
    final picked = await showModalBottomSheet<Course>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) =>
          _CoursePickerSheet(courses: _courses, selectedId: _course?.id),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _course = picked;
      _noCourse = false;
      _autoCourse = false;
    });
  }

  Future<void> _addCourse() async {
    final before = _courses.map((c) => c.id).toSet();
    final saved = await showAddCourseSheet(context);
    if (saved != true || !mounted) return;
    await _loadCourses(previousIds: before);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(now.year, now.month, now.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return;
    setState(() => _date = DateTime(d.year, d.month, d.day));
  }

  Future<void> _pickTime() async {
    final cur = _time ?? const _Clock(23, 59);
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur.hour, minute: cur.minute),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (t == null || !mounted) return;
    setState(() {
      _time = _Clock(t.hour, t.minute);
      _timeDetected = true;
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    final date = _date;
    final time = _time;
    if (title.isEmpty) {
      _snack('Judul pengingat wajib diisi.');
      return;
    }
    if (date == null || time == null) {
      _snack('Pilih tanggal dan jam dulu.');
      return;
    }
    final due = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    final course = _noCourse ? null : _course;
    final raw = widget.text.trim();
    final offsets = _reminders.toList()..sort();

    setState(() => _saving = true);
    try {
      final id = await _taskRepo.createTask(
        title: title,
        dueAt: due,
        rawText: raw.isEmpty ? null : widget.text,
        source: widget.source,
        courseId: course?.id,
        remindBefore: [for (final i in offsets) _offsets[i].before],
      );
      if (!mounted) return;
      Navigator.of(context).pop(id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final manual = _manual;
    return Scaffold(
      appBar: const NotsBackAppBar(),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusBadge(manual: manual),
              const SizedBox(height: 12),
              Text(
                'Sudah sesuai?',
                style: _ts(
                  32,
                  FontWeight.w800,
                  NotsColors.textPrimary,
                  height: 1.15,
                  spacing: -0.8,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                manual
                    ? 'Satu sentuhan lagi sebelum jadwalmu aman tercatat di NOTS.'
                    : 'Cek dan sesuaikan jadwal sebelum disimpan ke agenda kamu.',
                style: _ts(
                  15,
                  FontWeight.w400,
                  NotsColors.dateText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              _buildCard(manual),
              const SizedBox(height: 20),
              if (!manual)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.verified_outlined,
                        size: 18,
                        color: NotsColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Dianalisis otomatis, periksa sebelum menyimpan',
                          style: _ts(
                            13,
                            FontWeight.w500,
                            NotsColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              NotsPrimaryButton(
                label: 'Simpan Pengingat',
                showArrow: false,
                leadingIcon: manual
                    ? Icons.bookmark_added_outlined
                    : Icons.check_circle_outline,
                height: 56,
                fontSize: 17,
                loading: _saving,
                onPressed: _save,
              ),
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: Text(
                    'Batal',
                    style: _ts(
                      16,
                      FontWeight.w600,
                      manual ? NotsColors.primary : NotsColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard(bool manual) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(manual ? 36 : 8),
        boxShadow: const [
          BoxShadow(color: _C.shadow, blurRadius: 16, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // --- Mata kuliah ---
          Row(
            children: [
              Text(
                'Mata Kuliah',
                style: _ts(15, FontWeight.w600, NotsColors.textPrimary),
              ),
              const Spacer(),
              Text(
                _autoCourse ? 'Otomatis Terdeteksi' : 'Wajib',
                style: _ts(13, FontWeight.w600, NotsColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildCourseField(manual),
          if (!manual || _course == null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MiniChip(
                  icon: Icons.block,
                  label: 'Tanpa mata kuliah',
                  selected: _noCourse,
                  onTap: () => setState(() {
                    _noCourse = true;
                    _course = null;
                    _autoCourse = false;
                  }),
                ),
                _MiniChip(
                  icon: Icons.add,
                  label: 'Tambah baru',
                  accent: true,
                  onTap: _addCourse,
                ),
              ],
            ),
          ],
          if (_coursesError != null) ...[
            const SizedBox(height: 6),
            Text(
              _coursesError!,
              style: _ts(12, FontWeight.w500, NotsColors.error),
            ),
          ],
          const SizedBox(height: 20),

          // --- Judul ---
          Text(
            'Judul Pengingat',
            style: _ts(15, FontWeight.w600, NotsColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: NotsColors.surfaceMuted,
              borderRadius: BorderRadius.circular(manual ? 28 : 6),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _title,
                    minLines: 1,
                    maxLines: 3,
                    style: _ts(
                      16,
                      FontWeight.w500,
                      NotsColors.textPrimary,
                      height: 1.35,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 18),
                      hintText: 'Judul pengingat',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: NotsColors.textSecondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // --- Tanggal & jam ---
          if (manual) _buildManualDateTime() else _buildSuggestedDateTime(),
          const SizedBox(height: 24),

          // --- Ingatkan saya ---
          Row(
            children: [
              Text(
                'Ingatkan Saya',
                style: _ts(15, FontWeight.w600, NotsColors.textPrimary),
              ),
              const Spacer(),
              if (!manual)
                const Icon(
                  Icons.notifications_active_outlined,
                  size: 22,
                  color: NotsColors.primary,
                ),
            ],
          ),
          const SizedBox(height: 10),
          _buildReminderChips(manual),
          const SizedBox(height: 20),

          // --- Teks asli ---
          _buildRawText(manual),
        ],
      ),
    );
  }

  Widget _buildCourseField(bool manual) {
    final c = _course;
    final String label;
    var muted = false;
    if (_loadingCourses) {
      label = 'Memuat mata kuliah…';
      muted = true;
    } else if (c != null) {
      label = c.name;
    } else if (_noCourse) {
      label = 'Tanpa mata kuliah';
      muted = true;
    } else {
      label = 'Pilih mata kuliah';
      muted = true;
    }
    final accent = c == null
        ? NotsColors.primary
        : courseColorFromHex(c.colorHex);

    return InkWell(
      onTap: _pickCourse,
      borderRadius: BorderRadius.circular(manual ? 28 : 6),
      child: Container(
        height: manual ? 56 : 60,
        padding: EdgeInsets.symmetric(horizontal: manual ? 20 : 16),
        decoration: BoxDecoration(
          color: NotsColors.surfaceMuted,
          borderRadius: BorderRadius.circular(manual ? 28 : 6),
        ),
        child: Row(
          children: [
            if (manual)
              Icon(Icons.school, size: 24, color: accent)
            else
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: NotsColors.mint,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.menu_book_outlined, size: 20, color: accent),
              ),
            SizedBox(width: manual ? 12 : 16),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _ts(
                  manual ? 16 : 17,
                  FontWeight.w600,
                  muted ? NotsColors.textMuted : NotsColors.textPrimary,
                ),
              ),
            ),
            const Icon(
              Icons.keyboard_arrow_down,
              size: 24,
              color: NotsColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  // Tampilan "Perlu dicek manual": kolom kosong diberi garis oranye.
  Widget _buildManualDateTime() {
    Widget field({
      required String label,
      required String? value,
      required String placeholder,
      required IconData icon,
      required VoidCallback onTap,
    }) {
      final empty = value == null;
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              empty ? '$label *' : label,
              style: _ts(
                15,
                FontWeight.w600,
                empty ? _C.amberText : NotsColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(28),
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: empty ? _C.amberField : NotsColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: empty ? _C.amberBorder : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value ?? placeholder,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: empty
                            ? _ts(15, FontWeight.w500, _C.amberHint)
                            : _ts(15, FontWeight.w600, NotsColors.textPrimary),
                      ),
                    ),
                    Icon(
                      icon,
                      size: 22,
                      color: empty ? _C.amberText : NotsColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field(
              label: 'Tanggal',
              value: _date == null ? null : _dateLabel(_date!),
              placeholder: 'Pilih tanggal...',
              icon: Icons.calendar_month,
              onTap: _pickDate,
            ),
            const SizedBox(width: 12),
            field(
              label: 'Jam · WIB',
              value: _time == null ? null : _timeLabel(_time!),
              placeholder: '--:--',
              icon: Icons.access_time_filled,
              onTap: _pickTime,
            ),
          ],
        ),
        if (_date == null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _C.amberNote,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.info, size: 20, color: _C.amberBorder),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kami belum menemukan tanggalnya',
                        style: _ts(15, FontWeight.w700, _C.amberText),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pilih tanggal dan jam manual agar alarm dapat diatur dengan tepat.',
                        style: _ts(
                          13,
                          FontWeight.w400,
                          _C.amberText,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // Tampilan "Usulan Otomatis": dua kartu tanggal dan jam.
  Widget _buildSuggestedDateTime() {
    final d = _date!;
    final t = _time!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _InfoTile(
                label: 'TANGGAL',
                onTap: _pickDate,
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 22,
                      color: NotsColors.primary,
                    ),
                    const SizedBox(width: 8),
                    // FittedBox: kecilkan teks otomatis kalau tile sempit,
                    // jadi tidak pernah overflow di layar kecil.
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _dateLabel(d),
                              maxLines: 1,
                              style: _ts(
                                17,
                                FontWeight.w700,
                                NotsColors.textPrimary,
                              ),
                            ),
                            Text(
                              _weekdaysId[d.weekday - 1],
                              maxLines: 1,
                              style: _ts(
                                13,
                                FontWeight.w400,
                                NotsColors.dateText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoTile(
                label: 'JAM · WIB',
                onTap: _pickTime,
                child: Row(
                  children: [
                    const Icon(
                      Icons.schedule,
                      size: 22,
                      color: NotsColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              _timeLabel(t),
                              maxLines: 1,
                              style: _ts(
                                26,
                                FontWeight.w700,
                                NotsColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'WIB',
                              maxLines: 1,
                              style: _ts(
                                13,
                                FontWeight.w500,
                                NotsColors.dateText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (!_timeDetected) ...[
          const SizedBox(height: 8),
          Text(
            'Jam tidak ditemukan, diisi 23.59. Ketuk untuk mengubah.',
            style: _ts(12, FontWeight.w500, NotsColors.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _buildReminderChips(bool manual) {
    final chips = <Widget>[
      for (var i = 0; i < _offsets.length; i++)
        _ReminderChip(
          label: _offsets[i].label,
          selected: _reminders.contains(i),
          solid: !manual,
          onTap: () => setState(() {
            if (!_reminders.remove(i)) _reminders.add(i);
          }),
        ),
    ];
    if (manual) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              chips[i],
            ],
          ],
        ),
      );
    }
    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }

  String get _sourceLabel {
    switch (widget.source) {
      case 'clipboard':
        return 'Teks ditempel';
      case 'photo':
        return 'Hasil foto';
      case 'voice':
        return 'Hasil suara';
      default:
        return 'Teks manual';
    }
  }

  Widget _buildRawText(bool manual) {
    return Container(
      decoration: BoxDecoration(
        color: NotsColors.surfaceMuted,
        borderRadius: BorderRadius.circular(manual ? 28 : 6),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _rawOpen = !_rawOpen),
            borderRadius: BorderRadius.circular(manual ? 28 : 6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Row(
                children: [
                  const Icon(
                    Icons.speaker_notes_outlined,
                    size: 22,
                    color: NotsColors.tealText,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'TEKS ASLI',
                    style: _ts(
                      14,
                      FontWeight.w700,
                      NotsColors.tealText,
                      spacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: _rawOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      size: 24,
                      color: NotsColors.tealText,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_rawOpen)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.forum_outlined,
                          size: 18,
                          color: NotsColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _sourceLabel,
                          style: _ts(15, FontWeight.w700, NotsColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '\u201C${widget.text.trim()}\u201D',
                      style: _ts(
                        15,
                        FontWeight.w400,
                        NotsColors.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.manual});

  final bool manual;

  @override
  Widget build(BuildContext context) {
    final bg = manual ? _C.amberBg : NotsColors.mint;
    final fg = manual ? _C.amberText : NotsColors.mintText;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(manual ? Icons.error : Icons.auto_awesome, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            manual ? 'Perlu dicek manual' : 'Usulan Otomatis',
            style: _ts(13, FontWeight.w600, fg),
          ),
        ],
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? NotsColors.primaryDark
        : accent
        ? NotsColors.mint70
        : NotsColors.surfaceMuted;
    final fg = selected
        ? Colors.white
        : accent
        ? NotsColors.primary
        : NotsColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: fg),
            const SizedBox(width: 6),
            Text(label, style: _ts(14, FontWeight.w600, fg)),
          ],
        ),
      ),
    );
  }
}

class _ReminderChip extends StatelessWidget {
  const _ReminderChip({
    required this.label,
    required this.selected,
    required this.solid,
    required this.onTap,
  });

  final String label;
  final bool selected;

  /// true: gaya Usulan (hijau tua + centang), false: gaya Manual (mint).
  final bool solid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (!selected) {
      bg = NotsColors.segmentTrack;
      fg = NotsColors.textSecondary;
    } else if (solid) {
      bg = NotsColors.primaryDark;
      fg = Colors.white;
    } else {
      bg = NotsColors.mint;
      fg = NotsColors.textOnMint;
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected && solid) ...[
              Icon(Icons.check, size: 18, color: fg),
              const SizedBox(width: 6),
            ],
            Text(label, style: _ts(15, FontWeight.w600, fg)),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.child,
    required this.onTap,
  });

  final String label;
  final Widget child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: NotsColors.surfaceMuted,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: _ts(
                12,
                FontWeight.w600,
                NotsColors.textSecondary,
                spacing: 1.0,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _CoursePickerSheet extends StatelessWidget {
  const _CoursePickerSheet({required this.courses, required this.selectedId});

  final List<Course> courses;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pilih mata kuliah',
              style: _ts(18, FontWeight.w700, NotsColors.textPrimary),
            ),
            const SizedBox(height: 12),
            if (courses.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Belum ada mata kuliah. Tutup sheet ini lalu ketuk "Tambah baru".',
                  style: _ts(
                    14,
                    FontWeight.w400,
                    NotsColors.textMuted,
                    height: 1.4,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: courses.length,
                  itemBuilder: (_, i) {
                    final c = courses[i];
                    final selected = c.id == selectedId;
                    return InkWell(
                      onTap: () => Navigator.of(context).pop(c),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: courseColorFromHex(c.colorHex),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                c.name,
                                style: _ts(
                                  16,
                                  selected ? FontWeight.w700 : FontWeight.w500,
                                  NotsColors.textPrimary,
                                ),
                              ),
                            ),
                            if (selected)
                              const Icon(
                                Icons.check,
                                size: 20,
                                color: NotsColors.primary,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
