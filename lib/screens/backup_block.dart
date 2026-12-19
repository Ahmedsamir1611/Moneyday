import 'package:flutter/material.dart';

import '../design/components.dart';
import '../design/theme.dart';
import '../design/tokens.dart';
import '../i18n/strings.dart';

/// The export and import block, drawn for approval before it is wired to
/// anything. Two families, because there are two products and not two formats:
///
/// - a report is a copy he looks at and sends. It only ever leaves, it changes
///   nothing, and getting it wrong costs a file.
/// - a backup is a copy he keeps. It goes out and comes back, and the coming
///   back replaces the ledger he is holding now. Getting that one wrong costs
///   his data.
///
/// So the reports are flat rows on the page, and the backup family sits in its
/// own raised card with the restore row in the warning colour and the words
/// about replacement on it. Restore asks before it does anything, in a sheet
/// that names what it is about to replace.
///
/// Review only: nothing here writes, reads or deletes. The words live here
/// rather than in MoneyStrings until he has picked a shape.
class BackupBlock extends StatelessWidget {
  const BackupBlock({
    super.key,
    required this.p,
    required this.ar,
    this.onRestore,
    this.onExportBackup,
    this.onReport,
  });

  final Palette p;
  final bool ar;
  final VoidCallback? onRestore;
  final VoidCallback? onExportBackup;
  final void Function(String kind)? onReport;

  String t(String en, String arText) => ar ? arText : en;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.page, 8, Space.page, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _head(t('Reports', 'تقارير')),
          const SizedBox(height: 6),
          Text(
            t(
              'A copy to read and send. It changes nothing in your account.',
              'نسخة تقراها وتبعتها. مش بتغيّر حاجة في حسابك.',
            ),
            style: MoneyText.base(
              p,
              size: 11.5,
              color: p.ink3,
              height: 1.35,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              // The lighter family: the page's own surface and a hairline, no
              // fill of its own, so it reads as content rather than as a thing
              // that does something to his data.
              color: p.surface,
              borderRadius: BorderRadius.circular(Radii.tile),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              children: <Widget>[
                _row(
                  context,
                  icon: Icons.table_chart_rounded,
                  title: t('Excel', 'إكسل'),
                  sub: t(
                    'A month by month sheet, open it anywhere',
                    'شيت شهر بشهر، تفتحه في أي مكان',
                  ),
                  onTap: onReport == null ? null : () => onReport!('xlsx'),
                  showTop: false,
                ),
                _row(
                  context,
                  icon: Icons.picture_as_pdf_rounded,
                  title: t('PDF', 'PDF'),
                  sub: t(
                    'A report to look at, print or send',
                    'تقرير تشوفه أو تطبعه أو تبعته',
                  ),
                  onTap: onReport == null ? null : () => onReport!('pdf'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _head(t('Backup', 'نسخة احتياطية')),
          const SizedBox(height: 6),
          Text(
            t(
              'A copy you keep. It carries everything the app knows, and it can come back.',
              'نسخة بتحتفظ بيها. فيها كل اللي التطبيق عارفه، وتقدر ترجعها.',
            ),
            style: MoneyText.base(
              p,
              size: 11.5,
              color: p.ink3,
              height: 1.35,
              tracking: 0,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              // The heavier family: its own surface and a border, so the two
              // halves of this block are told apart before a word is read.
              color: p.surface2,
              borderRadius: BorderRadius.circular(Radii.tile),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              children: <Widget>[
                _row(
                  context,
                  icon: Icons.archive_outlined,
                  title: t('Export a backup', 'صدّر نسخة'),
                  sub: t(
                    'Accounts with their type, currency, opening balance and limit, every entry, categories, budgets, bills, goals and settings',
                    'الحسابات بأنواعها وعملاتها وأرصدتها وحدودها، كل الحركات، التصنيفات، الميزانيات، الفواتير، الأهداف، والإعدادات',
                  ),
                  onTap: onExportBackup,
                  showTop: false,
                ),
                _row(
                  context,
                  icon: Icons.settings_backup_restore_rounded,
                  title: t('Restore a backup', 'رجّع نسخة'),
                  sub: t(
                    'Replaces what is in the app now with what is in the file. It asks first, and there is no undo after.',
                    'بيستبدل اللي في التطبيق دلوقتي باللي في الملف. بيسأل الأول، ومفيش رجوع بعدها.',
                  ),
                  onTap: onRestore,
                  danger: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A section label with no dependency on the app's scope: this block is
  /// shown on its own while it is being judged, and a head that reaches for
  /// MoneyScope cannot be drawn outside a screen.
  Widget _head(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 2),
    child: Text(
      label,
      style: MoneyText.base(
        p,
        size: 11.5,
        w: FontWeight.w700,
        color: p.ink2,
        height: 1.2,
        tracking: 0.2,
      ),
    ),
  );

  Widget _row(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String sub,
    VoidCallback? onTap,
    bool showTop = true,
    bool danger = false,
  }) {
    final Color ink = danger ? p.neg : p.ink;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.tile),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          border: showTop
              ? Border(top: BorderSide(color: p.ring))
              : const Border(),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: danger ? p.neg.withValues(alpha: 0.14) : p.accentWash,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: danger ? p.neg : p.accentText),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: MoneyText.base(
                      p,
                      size: 13.5,
                      w: FontWeight.w600,
                      color: ink,
                      height: 1.2,
                      tracking: 0,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    style: MoneyText.base(
                      p,
                      size: 11,
                      // The title carries the warning; the sentence under it
                      // stays readable ink, because three lines of red is a
                      // shout rather than a warning.
                      color: p.ink3,
                      height: 1.35,
                      tracking: 0,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              // One icon, and the text direction turns it round. Choosing by
              // language here flipped it twice: these chevrons already follow
              // Directionality, so the Arabic sheet drew a right chevron at the
              // trailing edge and pointed back out of the row.
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: danger ? p.neg : p.ink3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What restoring asks before it touches anything. It names the file, says what
/// it replaces in figures, and says plainly that the current ledger does not
/// come back. The confirm is the warning colour, not the accent: it is the one
/// irreversible action in Settings.
Future<bool> showRestoreConfirm(
  BuildContext context, {
  required Palette p,
  required bool ar,
  String fileName = 'moneyday-backup-2026-12-19.json',
  String figures = '',
}) async {
  String t(String en, String arText) => ar ? arText : en;
  final bool ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (BuildContext ctx) => Directionality(
          textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
          child: Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.ring),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  t('Restore this backup?', 'ترجّع النسخة دي؟'),
                  style: MoneyText.base(
                    p,
                    size: 17,
                    w: FontWeight.w700,
                    height: 1.2,
                    tracking: -0.01,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'This replaces everything in the app now: accounts, entries, categories, budgets, bills, goals and settings. What is there today is gone, and there is no undo.',
                    'ده بيستبدل كل اللي في التطبيق دلوقتي: الحسابات، الحركات، التصنيفات، الميزانيات، الفواتير، الأهداف، والإعدادات. اللي موجود النهاردة بيروح، ومفيش رجوع.',
                  ),
                  style: MoneyText.base(
                    p,
                    size: 12.5,
                    color: p.ink2,
                    height: 1.45,
                    tracking: 0,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: p.surface2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.ring),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.insert_drive_file_outlined, size: 16, color: p.ink3),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          fileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: MoneyText.base(
                            p,
                            size: 11.5,
                            w: FontWeight.w500,
                            color: p.ink2,
                            height: 1.2,
                            tracking: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (figures.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    figures,
                    style: MoneyText.base(
                      p,
                      size: 11.5,
                      color: p.ink3,
                      height: 1.3,
                      tracking: 0,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(ctx).pop(true),
                        child: Container(
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: p.neg.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.neg.withValues(alpha: 0.5)),
                          ),
                          child: Text(
                            t('Restore', 'رجّع'),
                            style: MoneyText.base(
                              p,
                              size: 13.5,
                              w: FontWeight.w700,
                              color: p.neg,
                              height: 1.1,
                              tracking: 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.of(ctx).pop(false),
                        child: Container(
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.ring),
                          ),
                          child: Text(
                            t('Cancel', 'إلغاء'),
                            style: MoneyText.base(
                              p,
                              size: 13.5,
                              w: FontWeight.w600,
                              color: p.ink2,
                              height: 1.1,
                              tracking: 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ) ??
      false;
  return ok;
}

/// The block as a sheet, so it can be captured on its own without the rest of
/// Settings behind it. Review only.
Future<void> showBackupReview(
  BuildContext context, {
  required Palette p,
  required MoneyStrings t,
  String state = '',
}) {
  final bool ar = t.ar;
  const String figuresAr = '٤ حسابات · ٢٦٣ حركة · ١٨ تصنيف';
  const String figuresEn = '4 accounts · 263 entries · 18 categories';
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) => Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.ring),
        ),
        child: Builder(
          builder: (BuildContext inner) {
            if (state == 'restore') {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!inner.mounted) return;
                showRestoreConfirm(
                  inner,
                  p: p,
                  ar: ar,
                  figures: ar ? figuresAr : figuresEn,
                );
              });
            }
            return SingleChildScrollView(
              child: BackupBlock(
            p: p,
            ar: ar,
            onRestore: state == 'restore'
                ? () => showRestoreConfirm(
                    ctx,
                    p: p,
                    ar: ar,
                    figures: ar
                        ? '٤ حسابات · ٢٦٣ حركة · ١٨ تصنيف'
                        : '4 accounts · 263 entries · 18 categories',
                  )
                : () {},
            onExportBackup: () {},
                onReport: (String kind) {},
              ),
            );
          },
        ),
      ),
    ),
  );
}
