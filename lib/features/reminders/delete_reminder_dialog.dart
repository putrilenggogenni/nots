import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../tasks/task_model.dart';
import 'task_logic.dart';

TextStyle _ts(double size, FontWeight weight, Color color, {double? height}) =>
    GoogleFonts.plusJakartaSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
    );

/// Dialog "Hapus pengingat?" sesuai Figma. Mengembalikan true kalau dihapus.
Future<bool> showDeleteReminderDialog(BuildContext context, Task task) async {
  final due = task.dueAt;
  final dueText = due == null ? 'Tanpa tenggat' : dueLabel(due, DateTime.now());

  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: NotsColors.errorContainerSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.delete_forever,
                size: 28,
                color: NotsColors.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hapus pengingat?',
              textAlign: TextAlign.center,
              style: _ts(20, FontWeight.w700, NotsColors.textPrimary),
            ),
            const SizedBox(height: 8),
            Text(
              'Pengingat ini akan dihapus dan tidak bisa dikembalikan ke daftar tugas kamu.',
              textAlign: TextAlign.center,
              style: _ts(
                14,
                FontWeight.w400,
                NotsColors.textSecondary,
                height: 20 / 14,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: NotsColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.assignment_late,
                    size: 20,
                    color: NotsColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _ts(
                            14,
                            FontWeight.w700,
                            NotsColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule,
                              size: 14,
                              color: NotsColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              dueText,
                              style: _ts(
                                12,
                                FontWeight.w400,
                                NotsColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: FilledButton.styleFrom(
                  backgroundColor: NotsColors.error,
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.delete_outline, size: 20),
                label: Text(
                  'Hapus',
                  style: _ts(15, FontWeight.w600, Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                style: FilledButton.styleFrom(
                  backgroundColor: NotsColors.buttonNeutral,
                  foregroundColor: NotsColors.textSecondary,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  'Batal',
                  style: _ts(15, FontWeight.w600, NotsColors.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return ok == true;
}
