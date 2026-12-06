import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets/nots_buttons.dart';
import '../courses/course_colors.dart';
import '../courses/course_repository.dart';
import '../tasks/task_model.dart';
import '../tasks/task_repository.dart';
import 'delete_reminder_dialog.dart';
import 'reminder_model.dart';
import 'reminder_repository.dart';
import 'task_logic.dart';

const _dayNames = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
const _monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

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

String _hhmm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

String _longDate(DateTime d) =>
    '${_dayNames[d.weekday - 1]}, ${d.day} ${_monthNames[d.month - 1]} ${d.year}';

String _span(Duration d) {
  if (d.inMinutes < 60) return '${d.inMinutes < 1 ? 1 : d.inMinutes} menit';
  if (d.inHours < 24) return '${d.inHours} jam';
  return '${d.inDays} hari';
}

/// Layar "Detail Pengingat" sesuai Figma.
///
/// Menutup layar dengan hasil `true` kalau ada yang berubah, supaya daftar
/// di halaman Pengingat dimuat ulang.
class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({super.key, required this.task});

  final Task task;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  final _repo = TaskRepository();
  final _reminderRepo = ReminderRepository();
  final _courseRepo = CourseRepository();

  late final TextEditingController _title;
  DateTime? _due;
  String? _courseId;
  String? _courseName;
  List<Course>? _courses;

  /// Indeks chip "Ingatkan Saya" yang aktif (indeks di [reminderPresets]).
  final Set<int> _selected = {};

  /// Chip baru bisa dipakai kalau jadwal lama sudah berhasil dimuat. Kalau
  /// gagal dimuat, jadwal tidak disentuh saat simpan supaya tidak terhapus.
  bool _remindersReady = false;

  /// Nama aksi yang sedang berjalan ('save', 'done', 'snooze', 'delete').
  String? _busy;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.task.title);
    _due = widget.task.dueAt;
    _courseId = widget.task.courseId;
    _courseName = widget.task.courseName;
    _loadReminders();
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _loadReminders() async {
    try {
      final list = await _reminderRepo.fetchByTask(widget.task.id);
      if (!mounted) return;
      final due = widget.task.dueAt;
      final keys = {
        for (final r in list)
          if (r.isScheduled) minuteKey(r.remindAt),
      };
      setState(() {
        if (due != null) {
          for (var i = 0; i < reminderPresets.length; i++) {
            final at = due.subtract(reminderPresets[i].before);
            if (keys.contains(minuteKey(at))) _selected.add(i);
          }
        }
        _remindersReady = true;
      });
    } catch (e) {
      if (!mounted) return;
      _snack('$e');
    }
  }

  Future<void> _pickCourse() async {
    try {
      _courses ??= await _courseRepo.fetchAll();
    } catch (e) {
      if (!mounted) return;
      _snack('$e');
      return;
    }
    if (!mounted) return;
    final pick = await showModalBottomSheet<_CoursePick>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) =>
          _CoursePickerSheet(courses: _courses!, selectedId: _courseId),
    );
    if (pick == null || !mounted) return;
    setState(() {
      _courseId = pick.course?.id;
      _courseName = pick.course?.name;
    });
  }

  Future<void> _pickDate() async {
    final base = _due ?? DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    setState(
      () => _due = DateTime(d.year, d.month, d.day, base.hour, base.minute),
    );
  }

  Future<void> _pickTime() async {
    final base = _due ?? DateTime.now();
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: base.hour, minute: base.minute),
    );
    if (t == null) return;
    setState(
      () => _due = DateTime(base.year, base.month, base.day, t.hour, t.minute),
    );
  }

  Future<void> _run(
    String key,
    Future<void> Function() action,
    String okMsg,
  ) async {
    setState(() => _busy = key);
    try {
      await action();
      if (!mounted) return;
      _snack(okMsg);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = null);
      _snack('$e');
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      _snack('Judul wajib diisi');
      return;
    }
    final due = _due;

    // Jadwal yang waktunya sudah lewat akan dilewati oleh repository.
    var skipped = 0;
    if (due != null) {
      final now = DateTime.now();
      for (final i in _selected) {
        if (!due.subtract(reminderPresets[i].before).isAfter(now)) skipped++;
      }
    }

    await _run('save', () async {
      await _repo.updateTask(
        widget.task.id,
        title: title,
        dueAt: due,
        // Figma tidak punya kolom catatan, jadi nilai lama dipertahankan.
        notes: widget.task.notes,
        courseId: _courseId,
      );
      if (_remindersReady) {
        await _reminderRepo.syncPresets(
          taskId: widget.task.id,
          oldDueAt: widget.task.dueAt,
          newDueAt: due,
          selected: Set<int>.of(_selected),
        );
      }
    }, skipped > 0
        ? 'Perubahan disimpan. Pengingat yang waktunya sudah lewat dilewati.'
        : 'Perubahan disimpan');
  }

  Future<void> _complete() => _run(
    'done',
    () => _repo.setDone(widget.task.id, !widget.task.isDone),
    widget.task.isDone ? 'Ditandai belum selesai' : 'Ditandai selesai',
  );

  Future<void> _snooze() => _run(
    'snooze',
    () => _reminderRepo.snooze(widget.task.id),
    'Pengingat ditunda 30 menit',
  );

  Future<void> _delete() async {
    final ok = await showDeleteReminderDialog(context, widget.task);
    if (!ok || !mounted) return;
    await _run(
      'delete',
      () => _repo.deleteTask(widget.task.id),
      'Pengingat dihapus',
    );
  }

  @override
  Widget build(BuildContext context) {
    final due = _due;
    final idle = _busy == null;
    final chipsEnabled = idle && _remindersReady && due != null;

    return Scaffold(
      backgroundColor: NotsColors.background,
      appBar: AppBar(
        backgroundColor: NotsColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back, size: 22),
          color: NotsColors.primaryDark,
        ),
        title: Text(
          'Detail Pengingat',
          style: _ts(16, FontWeight.w600, NotsColors.textPrimary),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            _buildHeader(due),
            const SizedBox(height: 20),
            _buildFormCard(due, chipsEnabled, idle),
            if (widget.task.rawText != null) ...[
              const SizedBox(height: 16),
              _buildRawText(widget.task.rawText!),
            ],
            const SizedBox(height: 24),
            NotsPrimaryButton(
              label: 'Simpan perubahan',
              leadingIcon: Icons.save_outlined,
              showArrow: false,
              loading: _busy == 'save',
              onPressed: idle ? _save : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ActionButton(
                    label: widget.task.isDone ? 'Belum selesai' : 'Selesai',
                    icon: Icons.check_circle_outline,
                    background: NotsColors.mint,
                    foreground: NotsColors.mintText,
                    onPressed: idle ? _complete : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ActionButton(
                    label: 'Tunda 30 mnt',
                    icon: Icons.alarm,
                    background: NotsColors.buttonNeutral,
                    foreground: NotsColors.textSecondary,
                    onPressed: idle && !widget.task.isDone ? _snooze : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _ActionButton(
              label: 'Hapus pengingat',
              icon: Icons.delete_outline,
              background: NotsColors.errorContainerSoft,
              foreground: const Color(0xFF93000A),
              onPressed: idle ? _delete : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(DateTime? due) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (due != null) _buildCountdown(due),
        const SizedBox(height: 12),
        Text(
          widget.task.title,
          style: _ts(
            26,
            FontWeight.w700,
            NotsColors.primaryDark,
            height: 32 / 26,
          ),
        ),
        const SizedBox(height: 12),
        if (due == null)
          Text(
            'Belum ada tenggat',
            style: _ts(15, FontWeight.w500, NotsColors.textMuted),
          )
        else
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                _hhmm(due),
                style: _ts(34, FontWeight.w800, NotsColors.primary),
              ),
              Text(
                _longDate(due),
                style: _ts(14, FontWeight.w400, NotsColors.textSecondary),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: NotsColors.buttonNeutral,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'WIB',
                  style: _ts(11, FontWeight.w600, NotsColors.textSecondary),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildCountdown(DateTime due) {
    final now = DateTime.now();
    final Color bg;
    final Color fg;
    final IconData icon;
    final String text;
    if (widget.task.isDone) {
      bg = NotsColors.mint;
      fg = NotsColors.mintText;
      icon = Icons.check_circle_outline;
      text = 'Sudah selesai';
    } else if (due.isBefore(now)) {
      bg = const Color(0xFFF9E4E0);
      fg = const Color(0xFFB3402F);
      icon = Icons.error_outline;
      text = 'Terlambat ${_span(now.difference(due))}';
    } else {
      bg = const Color(0xFFFBEBD6);
      fg = const Color(0xFFB5651D);
      icon = Icons.timer_outlined;
      text = '${_span(due.difference(now))} menuju tenggat';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(text, style: _ts(12, FontWeight.w600, fg)),
        ],
      ),
    );
  }

  Widget _buildFormCard(DateTime? due, bool chipsEnabled, bool idle) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _FieldLabel('MATA KULIAH'),
          _PillTile(
            leading: const Icon(
              Icons.school_outlined,
              size: 22,
              color: NotsColors.primaryDark,
            ),
            text: _courseName ?? 'Tanpa mata kuliah',
            bold: true,
            muted: _courseName == null,
            trailing: const Icon(
              Icons.keyboard_arrow_down,
              size: 22,
              color: NotsColors.textSecondary,
            ),
            onTap: idle ? _pickCourse : null,
          ),
          const SizedBox(height: 16),
          const _FieldLabel('JUDUL PENGINGAT'),
          TextField(
            controller: _title,
            enabled: idle,
            textCapitalization: TextCapitalization.sentences,
            style: _ts(15, FontWeight.w500, NotsColors.textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: NotsColors.surfaceMuted,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 16,
              ),
              suffixIcon: const Icon(
                Icons.edit_outlined,
                size: 20,
                color: NotsColors.textSecondary,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(
                  color: NotsColors.primary,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel('TANGGAL'),
                    _PillTile(
                      text: due == null
                          ? 'Pilih tanggal'
                          : '${shortDate(due)} ${due.year}',
                      muted: due == null,
                      trailing: const Icon(
                        Icons.calendar_today_outlined,
                        size: 20,
                        color: NotsColors.textSecondary,
                      ),
                      onTap: idle ? _pickDate : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel('JAM'),
                    _PillTile(
                      text: due == null ? 'Pilih jam' : clockLabel(due),
                      muted: due == null,
                      trailing: const Icon(
                        Icons.schedule,
                        size: 20,
                        color: NotsColors.textSecondary,
                      ),
                      onTap: idle ? _pickTime : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const _FieldLabel('INGATKAN SAYA'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < reminderPresets.length; i++)
                _PresetChip(
                  label: reminderPresets[i].label,
                  selected: _selected.contains(i),
                  onTap: chipsEnabled
                      ? () => setState(() {
                          if (!_selected.remove(i)) _selected.add(i);
                        })
                      : null,
                ),
            ],
          ),
          if (due == null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Atur tanggal dan jam dulu untuk memilih pengingat.',
                style: _ts(12, FontWeight.w400, NotsColors.textMuted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRawText(String text) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: const Icon(
            Icons.chat_bubble_outline,
            size: 22,
            color: NotsColors.primaryDark,
          ),
          title: Text(
            'TEKS ASLI',
            style: _ts(
              13,
              FontWeight.w700,
              NotsColors.textPrimary,
              spacing: 0.6,
            ),
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  text,
                  style: _ts(
                    14,
                    FontWeight.w400,
                    NotsColors.textSecondary,
                    height: 20 / 14,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: _ts(11, FontWeight.w700, NotsColors.textSecondary, spacing: 0.8),
      ),
    );
  }
}

class _PillTile extends StatelessWidget {
  const _PillTile({
    required this.text,
    required this.onTap,
    this.leading,
    this.trailing,
    this.bold = false,
    this.muted = false,
  });

  final String text;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool bold;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: NotsColors.surfaceMuted,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _ts(
                  15,
                  bold ? FontWeight.w700 : FontWeight.w500,
                  muted ? NotsColors.textMuted : NotsColors.textPrimary,
                ),
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? NotsColors.primary : NotsColors.segmentTrack;
    final fg = selected ? Colors.white : NotsColors.textSecondary;
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: InkWell(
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
              if (selected) ...[
                Icon(Icons.check, size: 18, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label, style: _ts(14, FontWeight.w600, fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background.withValues(alpha: 0.5),
          disabledForegroundColor: foreground.withValues(alpha: 0.5),
          shape: const StadiumBorder(),
        ),
        icon: Icon(icon, size: 20),
        label: Text(label, style: _ts(14, FontWeight.w600, foreground)),
      ),
    );
  }
}

/// Hasil pilihan di sheet. `course == null` berarti "Tanpa mata kuliah".
class _CoursePick {
  const _CoursePick(this.course);

  final Course? course;
}

class _CoursePickerSheet extends StatelessWidget {
  const _CoursePickerSheet({required this.courses, required this.selectedId});

  final List<Course> courses;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
            child: Text(
              'Pilih mata kuliah',
              style: _ts(18, FontWeight.w700, NotsColors.textPrimary),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              children: [
                _option(
                  context,
                  label: 'Tanpa mata kuliah',
                  color: NotsColors.textMuted,
                  selected: selectedId == null,
                  pick: const _CoursePick(null),
                ),
                for (final c in courses)
                  _option(
                    context,
                    label: c.name,
                    color: courseColorFromHex(c.colorHex),
                    selected: c.id == selectedId,
                    pick: _CoursePick(c),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _option(
    BuildContext context, {
    required String label,
    required Color color,
    required bool selected,
    required _CoursePick pick,
  }) {
    return ListTile(
      onTap: () => Navigator.of(context).pop(pick),
      leading: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      title: Text(
        label,
        style: _ts(
          15,
          selected ? FontWeight.w700 : FontWeight.w500,
          NotsColors.textPrimary,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check, color: NotsColors.primary)
          : null,
    );
  }
}
