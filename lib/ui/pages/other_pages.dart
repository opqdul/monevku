import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/calc.dart' as calc;
import '../../core/formatters.dart';
import '../../core/umk_data.dart';
import '../../data/local/app_settings.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../../sync/notification_service.dart';
import '../../sync/sync_scheduler.dart';
import '../../sync/sync_tasks.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

// ---------------------------------------------------------------- Riwayat

class RiwayatPage extends StatelessWidget {
  const RiwayatPage({super.key, this.state});

  final BerandaState? state;

  @override
  Widget build(BuildContext context) {
    final current = state;
    if (current == null) return const LoadingSkeleton();

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final attendanceByDate = {
      for (final item in current.attendance) _dateKey(item.date): item,
    };
    final logsByDate = {
      for (final item in current.logs) _dateKey(item.date): item,
    };
    final holidaysByDate = {
      for (final item in current.holidays) _dateKey(item.date): item,
    };

    final present = current.attendance
        .where((item) => calc.statusToKind(item.status) == calc.DayKind.present)
        .length;
    final leave = current.attendance
        .where((item) => calc.statusToKind(item.status) == calc.DayKind.leave)
        .length;
    final absent = current.attendance
        .where((item) => calc.statusToKind(item.status) == calc.DayKind.absent)
        .length;

    final weeks = _buildWeeks(current.periodStart, current.periodEnd);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      children: [
        Text('Riwayat', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Periode ${current.periodIndex}  ·  '
          '${formatDate(current.periodStart)} - ${formatDate(current.periodEnd)}',
          style: text.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _SummaryChip(
                  label: 'Hadir',
                  value: present,
                  background: context.pastel.mint,
                  foreground: context.pastel.onMint,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _SummaryChip(
                  label: 'Izin',
                  value: leave,
                  background: context.pastel.pink,
                  foreground: context.pastel.onPink,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _SummaryChip(
                  label: 'Alpa',
                  value: absent,
                  background: context.pastel.softDanger,
                  foreground: context.pastel.onSoftDanger,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _SummaryChip(
                  label: 'Laporan',
                  value: current.logs.length,
                  background: context.pastel.lilac,
                  foreground: context.pastel.onLilac,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        const SectionHeader(title: 'Kalender kehadiran'),
        GroupCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Row(
              children: [
                for (final label in const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'])
                  Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            for (final week in weeks)
              Row(
                children: [
                  for (final date in week)
                    Expanded(
                      child: _DayCell(
                        date: date,
                        inPeriod: date != null &&
                            !date.isBefore(current.periodStart) &&
                            !date.isAfter(current.periodEnd),
                        attendance:
                            date == null ? null : attendanceByDate[_dateKey(date)],
                        log: date == null ? null : logsByDate[_dateKey(date)],
                        holiday: date == null ? null : holidaysByDate[_dateKey(date)],
                        isToday: date != null && _sameDay(date, today),
                        isPast: date != null && date.isBefore(today),
                        onTap: date == null
                            ? null
                            : () => _openDayDetail(
                                  context,
                                  date: date,
                                  attendance: attendanceByDate[_dateKey(date)],
                                  log: logsByDate[_dateKey(date)],
                                  holiday: holidaysByDate[_dateKey(date)],
                                ),
                      ),
                    ),
                ],
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader(title: 'Keterangan status kehadiran'),
        GroupCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          children: [
            Wrap(
              spacing: AppSpacing.lg,
              runSpacing: AppSpacing.sm,
              children: [
                for (final status in calc.PresenceStatus.values)
                  _LegendItem(status: status),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.value,
    required this.background,
    required this.foreground,
  });

  final String label;
  final int value;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PastelCard(
      background: background,
      foreground: foreground,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: text.titleLarge?.copyWith(
              color: foreground,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: text.bodySmall?.copyWith(
              color: foreground.withValues(alpha: 0.8),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PresenceIcon extends StatelessWidget {
  const _PresenceIcon({required this.status, this.size = 16});

  final calc.PresenceStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final visual = context.presenceVisual(status);
    final color = visual.accent;

    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: switch (status) {
          calc.PresenceStatus.hadirDisetujui => Icon(
              Icons.check_rounded,
              size: size,
              color: color,
            ),
          calc.PresenceStatus.izinDisetujui => Container(
              width: size * 0.85,
              height: 3,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          calc.PresenceStatus.tidakHadir => Container(
              width: size * 0.7,
              height: size * 0.7,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          calc.PresenceStatus.kehadiranDitolak => Icon(
              Icons.close_rounded,
              size: size,
              color: color,
            ),
          calc.PresenceStatus.perluTindakanAnda => CustomPaint(
              size: Size(size * 0.8, size * 0.72),
              painter: _TrianglePainter(color: color),
            ),
          calc.PresenceStatus.menungguMentor => Transform.rotate(
              angle: 0.785398, // 45 derajat
              child: Container(
                width: size * 0.62,
                height: size * 0.62,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
          calc.PresenceStatus.belumDiisi => Container(
              width: size * 0.7,
              height: size * 0.7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
              ),
            ),
          calc.PresenceStatus.hariLibur => Container(
              width: size * 0.7,
              height: size * 0.7,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        },
      ),
    );
  }
}

class _TrianglePainter extends CustomPainter {
  const _TrianglePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      color != oldDelegate.color;
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.status});

  final calc.PresenceStatus status;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PresenceIcon(status: status, size: 15),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: text.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.inPeriod,
    required this.attendance,
    required this.log,
    required this.holiday,
    required this.isToday,
    required this.isPast,
    this.onTap,
  });

  final DateTime? date;
  final bool inPeriod;
  final Attendance? attendance;
  final DailyLog? log;
  final Holiday? holiday;
  final bool isToday;
  final bool isPast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (date == null || !inPeriod) {
      return const SizedBox(height: 48);
    }

    final kind = attendance == null ? null : calc.statusToKind(attendance!.status);
    final isWeekend =
        date!.weekday == DateTime.saturday || date!.weekday == DateTime.sunday;
    final presence = calc.CalendarDay.resolvePresence(
      kind: kind,
      approvalStatus: attendance?.approvalStatus,
      logState: log?.state,
      hasLog: log != null,
      isHoliday: holiday != null,
      isWeekend: isWeekend,
      isPast: isPast,
    );

    final visual = context.presenceVisual(presence);
    final isApproved = presence == calc.PresenceStatus.hadirDisetujui ||
        presence == calc.PresenceStatus.izinDisetujui;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusControl),
      child: SizedBox(
        height: 48,
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: visual.background,
                  shape: BoxShape.circle,
                  border: isToday
                      ? Border.all(color: scheme.primary, width: 2)
                      : null,
                ),
                child: Text(
                  '${date!.day}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: visual.foreground,
                        fontWeight: isApproved ? FontWeight.w700 : FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ),
              Positioned(
                top: -2,
                right: -2,
                child: _PresenceIcon(status: presence, size: 9),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _openDayDetail(
  BuildContext context, {
  required DateTime date,
  Attendance? attendance,
  DailyLog? log,
  Holiday? holiday,
}) {
  final kind = attendance == null ? null : calc.statusToKind(attendance.status);
  final isWeekend =
      date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
  // Hari ini belum boleh dianggap hari yang sudah lewat, jadi kedua sisi
  // dibandingkan sebagai tanggal saja tanpa jam.
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final presence = calc.CalendarDay.resolvePresence(
    kind: kind,
    approvalStatus: attendance?.approvalStatus,
    logState: log?.state,
    hasLog: log != null,
    isHoliday: holiday != null,
    isWeekend: isWeekend,
    isPast: DateTime(date.year, date.month, date.day).isBefore(today),
  );
  final visual = context.presenceVisual(presence);
  final scheme = Theme.of(context).colorScheme;
  final text = Theme.of(context).textTheme;

  final holidayLabel = holiday != null ? 'Libur: ${holiday.name}' : null;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.cardPadding,
          0,
          AppSpacing.cardPadding,
          AppSpacing.xxl,
        ),
        children: [
          Text(formatFullDate(date), style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              _PresenceIcon(status: presence, size: 18),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  holidayLabel ?? presence.label,
                  style: text.bodyLarge?.copyWith(
                    color: visual.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (presence == calc.PresenceStatus.perluTindakanAnda) ...[
            const SizedBox(height: AppSpacing.md),
            PastelCard(
              background: context.pastel.mango,
              foreground: context.pastel.onMango,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Laporan memerlukan revisi atau tindakan dari Anda di situs MagangHub.',
                      style: text.bodySmall?.copyWith(
                        color: context.pastel.onMango,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (presence == calc.PresenceStatus.menungguMentor) ...[
            const SizedBox(height: AppSpacing.md),
            PastelCard(
              background: context.pastel.lilac,
              foreground: context.pastel.onLilac,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded, size: 20),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Laporan/kehadiran sudah dikirim dan sedang menunggu review mentor.',
                      style: text.bodySmall?.copyWith(
                        color: context.pastel.onLilac,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          if (attendance != null) ...[
            const SectionHeader(
              title: 'Detail Kehadiran',
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
            ),
            GroupCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                GroupRow(
                  label: 'Status Masuk',
                  value: attendance.status,
                  icon: Icons.badge_outlined,
                ),
                GroupRow(
                  label: 'Persetujuan Mentor',
                  value: attendance.approvalStatus ?? 'Belum ada status',
                  icon: Icons.verified_user_outlined,
                  valueColor: visual.accent,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (log != null) ...[
            _DetailBlock('Uraian aktivitas', log.activityLog),
            _DetailBlock('Pembelajaran', log.lessonLearned),
            _DetailBlock('Kendala', log.obstacles),
            if (log.reviewedAt != null)
              Text(
                'Direview ${formatDate(log.reviewedAt)}',
                style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
          ] else if (holiday == null && attendance == null) ...[
            Text(
              'Tidak ada laporan atau kehadiran pada tanggal ini.',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    ),
  );
}

class _PastelRow extends StatelessWidget {
  const _PastelRow({
    required this.label,
    required this.value,
    required this.foreground,
  });

  final String label;
  final String value;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(
                color: foreground.withValues(alpha: 0.85),
              ),
            ),
          ),
          Text(
            value,
            style: text.bodyMedium?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock(this.title, this.content);

  final String title;
  final String? content;

  @override
  Widget build(BuildContext context) {
    if (content == null || content!.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: title, padding: const EdgeInsets.only(bottom: AppSpacing.sm)),
          Text(content!, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- Uang saku

class UangSakuPage extends StatelessWidget {
  const UangSakuPage({super.key, this.state});

  final BerandaState? state;

  @override
  Widget build(BuildContext context) {
    final current = state;
    if (current == null) return const LoadingSkeleton();

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final status = context.status;
    final breakdown = current.stipend;
    final readiness = current.readiness;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      children: [
        Text('Uang saku', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Periode ${current.periodIndex}  ·  '
          '${formatDate(current.periodStart)} - ${formatDate(current.periodEnd)}',
          style: text.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (current.umk == null) ...[
          GroupCard(
            children: [
              EmptyState(
                title: 'UMK belum diatur',
                description: current.profile.regencyName == null
                    ? 'Isi UMK manual di halaman Akun supaya estimasi uang saku muncul.'
                    : 'Wilayah ${current.profile.regencyName} belum punya acuan bawaan. Isi UMK manual di halaman Akun.',
                icon: Icons.calculate_outlined,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ] else ...[
          PastelCard(
            background: context.pastel.mango,
            foreground: context.pastel.onMango,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('REALISASI', style: text.labelSmall),
                const SizedBox(height: AppSpacing.sm),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatRupiah(breakdown.realized),
                    style: text.displaySmall?.copyWith(
                      color: context.pastel.onMango,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'dari ${breakdown.presentDays + breakdown.paidLeaveDays} hari dibayar',
                  style: text.bodySmall?.copyWith(
                    color: context.pastel.onMango.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: context.pastel.onMango.withValues(alpha: 0.15),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Proyeksi masuk penuh',
                        style: text.bodyMedium?.copyWith(
                          color: context.pastel.onMango.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    Text(
                      formatRupiah(breakdown.projection),
                      style: text.titleMedium?.copyWith(
                        color: context.pastel.onMango,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
          const SizedBox(height: AppSpacing.md),
          PastelCard(
            background: context.pastel.mint,
            foreground: context.pastel.onMint,
            child: Row(
              children: [
                ProgressRing(
                  progress: breakdown.workdaysInPeriod == 0
                      ? 0
                      : breakdown.workdaysElapsed / breakdown.workdaysInPeriod,
                  color: context.pastel.onMint,
                  trackColor: context.pastel.onMint.withValues(alpha: 0.16),
                  center: Text(
                    '${breakdown.workdaysInPeriod == 0 ? 0 : ((breakdown.workdaysElapsed / breakdown.workdaysInPeriod) * 100).round()}%',
                    style: text.labelLarge?.copyWith(color: context.pastel.onMint),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hari berjalan',
                        style: text.titleMedium?.copyWith(color: context.pastel.onMint),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${breakdown.workdaysElapsed} dari ${breakdown.workdaysInPeriod} hari kerja periode ini',
                        style: text.bodySmall?.copyWith(
                          color: context.pastel.onMint.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          const SectionHeader(title: 'Rincian periode'),
          GroupCard(
            children: [
              GroupRow(
                label: 'Hari kerja periode',
                value: '${breakdown.workdaysInPeriod} hari',
                showDivider: true,
              ),
              GroupRow(
                label: 'Hari berjalan',
                value: '${breakdown.workdaysElapsed} hari',
                showDivider: true,
              ),
              GroupRow(
                label: 'Hadir',
                value: '${breakdown.presentDays} hari',
                showDivider: true,
              ),
              GroupRow(
                label: 'Izin dibayar',
                value:
                    '${breakdown.paidLeaveDays} dari ${calc.paidLeaveQuotaPerPeriod} hari',
                showDivider:
                    breakdown.unpaidLeaveDays > 0 || breakdown.absentDays > 0,
              ),
              if (breakdown.unpaidLeaveDays > 0)
                GroupRow(
                  label: 'Izin dipotong',
                  value: '${breakdown.unpaidLeaveDays} hari',
                  valueColor: status.danger,
                  showDivider: breakdown.absentDays > 0,
                ),
              if (breakdown.absentDays > 0)
                GroupRow(
                  label: 'Tanpa keterangan',
                  value: '${breakdown.absentDays} hari',
                  valueColor: status.danger,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Acuan perhitungan'),
          GroupCard(
            children: [
              GroupRow(
                label: 'UMK acuan',
                value: current.umk == null ? 'Belum diatur' : formatRupiah(current.umk!),
                showDivider: true,
              ),
              GroupRow(
                label: 'Wilayah',
                value: current.profile.regencyName ?? '-',
                showDivider: current.umk == null,
              ),
              if (current.umk == null)
                const GroupRow(
                  label: 'Cara mengatur',
                  value: 'Akun → Perhitungan uang saku',
                ),
              GroupRow(
                label: 'Tarif harian',
                value: current.umk == null
                    ? 'Belum diatur'
                    : formatRupiah(breakdown.dailyRate),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Perhitungan ini estimasi dari UMK dibagi hari kerja dikali hari dibayar. '
            'Angka resmi ada di pengajuan uang saku pada situs MagangHub.',
            style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
        if (readiness != null) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          const SectionHeader(title: 'Pengajuan uang saku'),
          PastelCard(
            background: context.pastel.lilac,
            foreground: context.pastel.onLilac,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      readiness.ready
                          ? Icons.check_circle_rounded
                          : Icons.schedule_rounded,
                      size: 20,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      readiness.ready ? 'Siap diajukan' : 'Belum siap diajukan',
                      style: text.titleMedium?.copyWith(
                        color: context.pastel.onLilac,
                      ),
                    ),
                  ],
                ),
                if (readiness.windowOpensAt != null || readiness.windowClosesAt != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _PastelRow(
                    label: 'Jendela buka',
                    value: formatDate(readiness.windowOpensAt),
                    foreground: context.pastel.onLilac,
                  ),
                  _PastelRow(
                    label: 'Jendela tutup',
                    value: formatDate(readiness.windowClosesAt),
                    foreground: context.pastel.onLilac,
                  ),
                ],
              ],
            ),
          ),
          if (readiness.blockers.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            for (final blocker in readiness.blockers)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: status.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        blocker,
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }
}

// ------------------------------------------------------------- Pengumuman

class PengumumanPage extends StatelessWidget {
  const PengumumanPage({super.key, this.state, this.onOpen});

  final BerandaState? state;
  final void Function(int id)? onOpen;

  @override
  Widget build(BuildContext context) {
    final current = state;
    if (current == null) return const LoadingSkeleton();

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final status = context.status;
    final items = [...current.announcements]..sort((a, b) => b.id.compareTo(a.id));
    final unread = items.where((item) => !current.readIds.contains(item.id)).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      children: [
        Text('Pengumuman', style: text.headlineSmall),
        const SizedBox(height: AppSpacing.xs),
        Text(
          unread > 0
              ? '$unread belum dibaca dari ${items.length} pengumuman'
              : 'Semua sudah dibaca',
          style: text.bodySmall?.copyWith(
            color: unread > 0 ? status.warning : scheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (items.isEmpty)
          const GroupCard(
            children: [
              EmptyState(title: 'Belum ada pengumuman', icon: Icons.campaign_outlined),
            ],
          )
        else
          GroupCard(
            children: [
              for (var i = 0; i < items.length; i++)
                _AnnouncementRow(
                  item: items[i],
                  unread: !current.readIds.contains(items[i].id),
                  showDivider: i < items.length - 1,
                  onTap: onOpen == null ? null : () => onOpen!(items[i].id),
                ),
            ],
          ),
      ],
    );
  }
}

class _AnnouncementRow extends StatelessWidget {
  const _AnnouncementRow({
    required this.item,
    required this.unread,
    required this.showDivider,
    this.onTap,
  });

  final Announcement item;
  final bool unread;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GroupRow(
      label: item.title,
      labelMaxLines: 2,
      value: formatDate(item.createdAt),
      valueColor: unread ? context.pastel.onPink : null,
      onTap: onTap,
      showDivider: showDivider,
      trailing: unread
          ? Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: StatusChip(
                label: 'baru',
                color: context.pastel.onPink,
                background: context.pastel.pink,
              ),
            )
          : null,
    );
  }
}

class AnnouncementDetailPage extends StatelessWidget {
  const AnnouncementDetailPage({super.key, required this.item});

  final Announcement item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengumuman'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Kembali',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.sm,
          AppSpacing.gutter,
          AppSpacing.xxl,
        ),
        children: [
          Text(item.title, style: text.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text(
            formatDate(item.createdAt),
            style: text.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(item.content, style: text.bodyMedium),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ Akun

/// Pengaturan acuan upah minimum. Dipakai karena sebagian daerah belum punya
/// acuan bawaan, sehingga estimasi uang saku tidak bisa dihitung.
class UmkSettingsCard extends ConsumerStatefulWidget {
  const UmkSettingsCard({
    super.key,
    this.regencyCode,
    this.provinceCode,
    this.regencyName,
  });

  final String? regencyCode;
  final String? provinceCode;
  final String? regencyName;

  @override
  ConsumerState<UmkSettingsCard> createState() => _UmkSettingsCardState();
}

class _UmkSettingsCardState extends ConsumerState<UmkSettingsCard> {
  int? _manual;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final manual = await AppSettings.umkOverride();
    if (!mounted) return;
    setState(() => _manual = manual);
  }

  Future<void> _edit(int? effective) async {
    final controller = TextEditingController(
      text: (effective ?? 0) > 0 ? '$effective' : '',
    );
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final parsed = int.tryParse(controller.text.replaceAll('.', '')) ?? 0;
          return AlertDialog(
            title: const Text('UMK acuan'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Upah minimum kota atau kabupaten tempat magang, dipakai untuk menghitung estimasi uang saku.',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: controller,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nilai UMK (Rp)',
                    hintText: '5437203',
                  ),
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  parsed > 0 ? formatRupiah(parsed) : 'Masukkan angka',
                  style: Theme.of(dialogContext).textTheme.titleMedium,
                ),
              ],
            ),
            actions: [
              if (_manual != null)
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(0),
                  child: const Text('Kembalikan ke bawaan'),
                ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(parsed),
                child: const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
    if (picked == null) return;

    setState(() => _busy = true);
    await AppSettings.setUmkOverride(picked > 0 ? picked : null);
    // Memuat ulang data supaya angka di layar langsung memakai acuan baru.
    await ref.read(berandaProvider.notifier).refresh();
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          picked > 0
              ? 'UMK acuan disetel ke ${formatRupiah(picked)}'
              : 'UMK acuan kembali ke bawaan wilayah',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final effective = ref.watch(berandaProvider).value?.umk;
    final source = calc.UmkDefaults.sourceLabel(
          manual: _manual,
          code: widget.regencyCode,
          provinceCode: widget.provinceCode,
          regencyName: widget.regencyName,
        ) ??
        'Belum ada acuan untuk wilayah ini';

    return GroupCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        AppSpacing.lg,
        AppSpacing.cardPadding,
        AppSpacing.lg,
      ),
      children: [
        GroupRow(
          label: 'UMK acuan',
          value: effective == null ? 'Belum diatur' : formatRupiah(effective),
          onTap: _busy ? null : () => _edit(effective),
          showDivider: true,
        ),
        GroupRow(label: 'Sumber acuan', value: source, showDivider: true),
        GroupRow(
          label: 'Wilayah terdeteksi',
          value: widget.regencyName ?? '-',
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          effective == null
              ? 'Hitungan hari kerja tetap berjalan. Angka uang saku baru muncul setelah UMK diisi manual.'
              : 'Acuan bawaan memakai UMK/UMP $umkDataYear dan hanya tersimpan di perangkat ini. '
                  'Kalau nominalnya berbeda, isi manual di atas.',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (calc.UmkDefaults.isStale(DateTime.now())) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline_rounded, size: 16, color: context.pastel.onMango),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Tabel bawaan masih tahun $umkDataYear, sedangkan sekarang '
                  '${DateTime.now().year}. Upah minimum ditetapkan ulang tiap awal tahun, '
                  'jadi pastikan nominalnya lalu isi manual bila berbeda.',
                  style: text.bodySmall?.copyWith(color: context.pastel.onMango),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class ReminderSettingsCard extends StatefulWidget {
  const ReminderSettingsCard({super.key});

  @override
  State<ReminderSettingsCard> createState() => _ReminderSettingsCardState();
}

class _ReminderSettingsCardState extends State<ReminderSettingsCard> {
  int _hour = 19;
  int _minute = 0;
  bool? _permission;
  bool _busy = false;
  String? _syncError;
  String? _workerError;
  DateTime? _lastBackgroundSync;
  DateTime? _lastReminder;
  DateTime? _lastAutoLogin;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    // Nilai ditulis oleh worker di isolate lain, jadi cache lokal harus disegarkan.
    await prefs.reload();
    final hour = prefs.getInt(reminderHourKey) ?? 19;
    final minute = prefs.getInt(reminderMinuteKey) ?? 0;
    final stored = prefs.getString(backgroundSyncErrorKey) ?? '';
    final lastSync = DateTime.tryParse(prefs.getString(lastBackgroundSyncKey) ?? '');
    final lastReminder =
        DateTime.tryParse(prefs.getString(lastReminderDateKey) ?? '');
    final lastAutoLogin =
        DateTime.tryParse(prefs.getString(autoLoginLastSuccessKey) ?? '');
    final workerError = prefs.getString(backgroundWorkerErrorKey) ?? '';
    bool? granted;
    try {
      granted = await NotificationService.instance.permissionGranted();
    } catch (_) {
      granted = null;
    }
    if (!mounted) return;
    setState(() {
      _hour = hour;
      _minute = minute;
      _permission = granted;
      _syncError = stored.isEmpty ? null : stored;
      _workerError = workerError.isEmpty ? null : workerError;
      _lastBackgroundSync = lastSync?.toLocal();
      _lastReminder = lastReminder;
      _lastAutoLogin = lastAutoLogin?.toLocal();
    });
  }

  Future<void> _pickHour() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _hour, minute: _minute),
      helpText: 'Jam pengingat logbook',
    );
    if (picked == null) return;
    setState(() => _busy = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(reminderHourKey, picked.hour);
    await prefs.setInt(reminderMinuteKey, picked.minute);
    final error = await SyncScheduler.ensureScheduled(
      reminderHour: picked.hour,
      reminderMinute: picked.minute,
    );
    await prefs.setString(backgroundSyncErrorKey, error ?? '');
    if (!mounted) return;
    setState(() {
      _hour = picked.hour;
      _minute = picked.minute;
      _busy = false;
      _syncError = error;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Pengingat disetel ke ${picked.hour.toString().padLeft(2, '0')}:'
          '${picked.minute.toString().padLeft(2, '0')} WIB',
        ),
      ),
    );
  }

  Future<void> _sendTest() async {
    setState(() => _busy = true);
    try {
      await NotificationService.instance.init();
      await NotificationService.instance.requestPermission();
      await NotificationService.instance.sendTestNotifications();
    } catch (_) {
      // kanal notifikasi tidak selalu tersedia
    }
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tiga notifikasi uji dikirim')),
    );  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final granted = _permission;

    return GroupCard(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.cardPadding,
        AppSpacing.lg,
        AppSpacing.cardPadding,
        AppSpacing.lg,
      ),
      children: [
        GroupRow(
          label: 'Jam pengingat',
          value: '${_hour.toString().padLeft(2, '0')}:'
              '${_minute.toString().padLeft(2, '0')} WIB',
          onTap: _busy ? null : _pickHour,
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: Text(
                'Status izin notifikasi',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            if (granted == null)
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              StatusChip(
                label: granted ? 'diizinkan' : 'belum diizinkan',
                color: granted ? context.pastel.onMint : context.pastel.onSoftDanger,
                background: granted ? context.pastel.mint : context.pastel.softDanger,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        GroupRow(
          label: 'Sinkron latar terakhir',
          value: _lastBackgroundSync == null
              ? 'Belum pernah'
              : formatTime(_lastBackgroundSync!),
          showDivider: true,
        ),
        GroupRow(
          label: 'Pengingat terakhir dikirim',
          value: _lastReminder == null ? 'Belum pernah' : formatDate(_lastReminder),
          showDivider: true,
        ),
        GroupRow(
          label: 'Auto login terakhir',
          value: _lastAutoLogin == null ? 'Belum pernah' : formatTime(_lastAutoLogin!),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Pengingat berjalan di latar setiap 30 menit. Notifikasi hanya dikirim '
          'kalau logbook hari ini belum diisi.',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (_syncError != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline_rounded, size: 16, color: context.pastel.onSoftDanger),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Penjadwalan latar gagal: $_syncError',
                  style: text.bodySmall?.copyWith(color: context.pastel.onSoftDanger),
                ),
              ),
            ],
          ),
        ],
        if (_workerError != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.sync_problem_rounded, size: 16, color: context.pastel.onSoftDanger),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Sinkron latar terakhir gagal: $_workerError',
                  style: text.bodySmall?.copyWith(color: context.pastel.onSoftDanger),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _sendTest,
            icon: const Icon(Icons.notifications_active_outlined, size: 18),
            label: const Text('Kirim notifikasi uji'),
          ),
        ),
      ],
    );
  }
}

class AkunPage extends StatelessWidget {
  const AkunPage({
    super.key,
    this.state,
    this.onLogout,
    this.onLogoutKeepCredentials,
  });

  final BerandaState? state;
  final VoidCallback? onLogout;
  final VoidCallback? onLogoutKeepCredentials;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final profile = state?.profile;
    final view = state?.view;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Akun'),
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Kembali',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.sm,
          AppSpacing.gutter,
          AppSpacing.xxl,
        ),
        children: [
          GradientCard(
            from: context.pastel.pink,
            to: context.pastel.lilac,
            foreground: context.pastel.onHero,
            child: Row(
              children: [
                _Avatar(name: profile?.name ?? '-', photoUrl: profile?.photoUrl),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile?.name ?? '-', style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        [profile?.company, profile?.jobRole]
                            .whereType<String>()
                            .join(', '),
                        style: text.bodySmall
                            ?.copyWith(color: context.pastel.onHero.withValues(alpha: 0.85)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile?.email ?? profile?.phoneNumber ?? '-',
                        style: text.bodySmall
                            ?.copyWith(color: context.pastel.onHero.withValues(alpha: 0.7)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Data magang'),
          GroupCard(
            children: [
              GroupRow(label: 'Mentor', value: profile?.mentorName ?? '-', showDivider: true),
              GroupRow(
                label: 'Periode',
                value: view == null ? '-' : 'Periode ${view.periodIndex}',
                showDivider: true,
              ),
              GroupRow(label: 'Batch', value: profile?.batchName ?? '-', showDivider: true),
              GroupRow(label: 'Lokasi', value: profile?.regencyName ?? '-', showDivider: true),
              GroupRow(label: 'Mulai magang', value: formatDate(profile?.startDate)),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Perhitungan uang saku'),
          UmkSettingsCard(
            regencyCode: profile?.regencyCode,
            provinceCode: profile?.provinceCode,
            regencyName: profile?.regencyName,
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Pengingat & notifikasi'),
          const ReminderSettingsCard(),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Keluar'),
          GroupCard(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.cardPadding,
              AppSpacing.lg,
              AppSpacing.cardPadding,
              AppSpacing.lg,
            ),
            children: [
              Text(
                'Keluar biasa menghapus sesi SIAPkerja supaya bisa masuk memakai akun lain, '
                'kredensial tersimpan tetap ada. Hapus kredensial sekaligus membersihkan '
                'kredensial dari perangkat.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryActions(
                primaryLabel: 'Keluar',
                primaryIcon: Icons.logout_rounded,
                onPrimary: onLogoutKeepCredentials ?? () {},
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: onLogout,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: context.pastel.onSoftDanger,
                  ),
                  label: Text(
                    'Hapus kredensial dari perangkat',
                    style: TextStyle(color: context.pastel.onSoftDanger),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          const SectionHeader(title: 'Tentang'),
          GroupCard(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.cardPadding,
              AppSpacing.lg,
              AppSpacing.cardPadding,
              AppSpacing.lg,
            ),
            children: [
              Text(
                'MonevKu adalah aplikasi tidak resmi buatan peserta magang untuk memantau '
                'akun sendiri. Tidak berafiliasi dengan Kemnaker maupun MagangHub. '
                'Aplikasi ini hanya membaca data. Semua pengisian logbook, izin, atau '
                'pengajuan uang saku tetap dilakukan di situs resmi.',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.photoUrl});

  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initials = name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    final fallback = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(color: scheme.onPrimaryContainer),
      ),
    );

    if (photoUrl == null || photoUrl!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        photoUrl!,
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}

// ------------------------------------------------------------------ Utils

String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

List<List<DateTime?>> _buildWeeks(DateTime start, DateTime end) {
  final firstMonday = start.subtract(Duration(days: start.weekday - 1));
  final weeks = <List<DateTime?>>[];
  var cursor = firstMonday;
  while (!cursor.isAfter(end)) {
    weeks.add(List.generate(7, (index) => cursor.add(Duration(days: index))));
    cursor = cursor.add(const Duration(days: 7));
  }
  return weeks;
}
