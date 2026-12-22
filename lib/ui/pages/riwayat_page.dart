import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calc.dart' as calc;
import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../theme/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

class RiwayatPage extends ConsumerStatefulWidget {
  const RiwayatPage({
    super.key,
    this.state,
    this.onRefresh,
    this.onOpenSettings,
  });

  final BerandaState? state;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<RiwayatPage> createState() => _RiwayatPageState();
}

class _RiwayatPageState extends ConsumerState<RiwayatPage> {
  int? _selectedPeriod;

  @override
  Widget build(BuildContext context) {
    final beranda = widget.state;
    if (beranda == null) {
      return ErrorPane(
        message: 'Data riwayat belum dimuat. Tarik atau ketuk untuk mencoba lagi.',
        onRetry: () => widget.onRefresh?.call(),
      );
    }

    final periods = beranda.allPeriods.isEmpty
        ? [
            calc.PeriodInfo(
              index: beranda.periodIndex,
              start: beranda.periodStart,
              end: beranda.periodEnd,
            ),
          ]
        : beranda.allPeriods;
    final selected =
        (_selectedPeriod ?? beranda.periodIndex).clamp(1, periods.length);
    final isCurrentPeriod = selected == beranda.periodIndex;
    final snapshotAsync = isCurrentPeriod
        ? AsyncData(
            PeriodSnapshot(
              period: periods[selected - 1],
              attendance: beranda.attendance,
              logs: beranda.logs,
              stipend: beranda.stipend,
              claim: beranda.claim,
              readiness: beranda.readiness,
              workdayTicks: beranda.workdayTicks,
            ),
          )
        : ref.watch(periodSnapshotProvider(selected));
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: () async {
        await widget.onRefresh?.call();
        ref.invalidate(periodSnapshotProvider(selected));
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.gutter,
          AppSpacing.sm,
          AppSpacing.gutter,
          AppSpacing.xxl,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _ScreenBar(
            title: 'Riwayat',
            subtitle: 'Kalender kehadiran Periode 1–${beranda.allPeriods.length}',
            profile: beranda.profile,
            onOpenSettings: widget.onOpenSettings,
          ),
          const SizedBox(height: AppSpacing.md),
          PeriodSwitcherCard(
            periods: periods,
            selectedIndex: selected,
            currentIndex: beranda.periodIndex,
            onSelect: (index) => setState(() => _selectedPeriod = index),
          ),
          const SizedBox(height: AppSpacing.md),
          snapshotAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => ErrorPane(
              message: 'Gagal memuat riwayat Periode $selected.',
              onRetry: () => ref.invalidate(periodSnapshotProvider(selected)),
            ),
            data: (snapshot) => _RiwayatBody(
              beranda: beranda,
              snapshot: snapshot,
              text: text,
              scheme: scheme,
            ),
          ),
        ],
      ),
    );
  }
}

class _ScreenBar extends StatelessWidget {
  const _ScreenBar({
    required this.title,
    required this.subtitle,
    required this.profile,
    this.onOpenSettings,
  });

  final String title;
  final String subtitle;
  final Profile profile;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.headlineSmall),
                Text(
                  subtitle,
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          UserAvatar(
            name: profile.name,
            photoUrl: profile.photoUrl,
            size: 38,
            onTap: onOpenSettings,
            tooltip: 'Akun & pengaturan',
          ),
        ],
      ),
    );
  }
}

class _RiwayatBody extends StatelessWidget {
  const _RiwayatBody({
    required this.beranda,
    required this.snapshot,
    required this.text,
    required this.scheme,
  });

  final BerandaState beranda;
  final PeriodSnapshot snapshot;
  final TextTheme text;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final attendanceByDate = {
      for (final item in snapshot.attendance) calc.dateKey(item.date): item,
    };
    final logsByDate = {
      for (final item in snapshot.logs) calc.dateKey(item.date): item,
    };
    final holidaysByDate = {
      for (final item in beranda.holidays) calc.dateKey(item.date): item,
    };
    final offWeekdays = calc.WorkdayCalendar.parseOffDays(beranda.profile.offDays);
    final weeks = _buildWeeks(snapshot.period.start, snapshot.period.end);
    final today = beranda.todayWib;
    final breakdown = snapshot.stipend;
    final s = context.status;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(title: 'Kalender kehadiran'),
        SoftCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Row(
                children: [
                  for (final label in const [
                    'Sen',
                    'Sel',
                    'Rab',
                    'Kam',
                    'Jum',
                    'Sab',
                    'Min',
                  ])
                    Expanded(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: text.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final week in weeks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      for (final date in week)
                        Expanded(
                          child: _DayCell(
                            date: date,
                            inPeriod: date != null &&
                                !date.isBefore(snapshot.period.start) &&
                                !date.isAfter(snapshot.period.end),
                            attendance: date == null
                                ? null
                                : attendanceByDate[calc.dateKey(date)],
                            log: date == null
                                ? null
                                : logsByDate[calc.dateKey(date)],
                            holiday: date == null
                                ? null
                                : holidaysByDate[calc.dateKey(date)],
                            offWeekdays: offWeekdays,
                            isToday: date != null && _sameDay(date, today),
                            isPast: date != null && date.isBefore(today),
                            onTap: date == null
                                ? null
                                : () => _openDayDetail(
                                      context,
                                      date: date,
                                      attendance:
                                          attendanceByDate[calc.dateKey(date)],
                                      log: logsByDate[calc.dateKey(date)],
                                      holiday:
                                          holidaysByDate[calc.dateKey(date)],
                                      offWeekdays: offWeekdays,
                                      today: today,
                                    ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const SectionHeader(title: 'Ringkasan periode'),
        GroupCard(
          children: [
            GroupRow(
              label: 'Hadir disetujui',
              value: '${breakdown.presentDays} hari',
              valueColor: s.success,
              showDivider: true,
            ),
            if (breakdown.pendingPresentDays > 0 ||
                breakdown.pendingPaidLeaveDays > 0)
              GroupRow(
                label: 'Menunggu review mentor',
                value:
                    '${breakdown.pendingPresentDays + breakdown.pendingPaidLeaveDays} hari',
                valueColor: s.info,
                showDivider: true,
              ),
            GroupRow(
              label: 'Izin disetujui',
              value:
                  '${breakdown.paidLeaveDays + breakdown.unpaidLeaveDays} hari',
              showDivider: true,
            ),
            if (breakdown.absentDays > 0)
              GroupRow(
                label: 'Tidak hadir (alpa)',
                value: '${breakdown.absentDays} hari',
                valueColor: s.danger,
                showDivider: true,
              ),
            if (breakdown.rejectedDays > 0)
              GroupRow(
                label: 'Kehadiran ditolak',
                value: '${breakdown.rejectedDays} hari',
                valueColor: s.danger,
                showDivider: true,
              ),
            if (breakdown.missingDays > 0)
              GroupRow(
                label: 'Belum diisi (hari lalu)',
                value: '${breakdown.missingDays} hari',
                valueColor: s.warning,
                showDivider: true,
              ),
            GroupRow(
              label: 'Laporan tersimpan periode ini',
              value: '${snapshot.logs.length} laporan',
              showDivider: true,
            ),
            GroupRow(
              label: 'Total hari kerja periode',
              value: '${breakdown.workdaysInPeriod} hari',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        SoftCard(
          padding: EdgeInsets.zero,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              title: Text(
                'Keterangan 8 status kehadiran',
                style: text.titleMedium,
              ),
              children: const [
                _LegendGrid(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LegendGrid extends StatelessWidget {
  const _LegendGrid();

  static const _rows = <(calc.PresenceStatus, calc.PresenceStatus)>[
    (calc.PresenceStatus.hadirDisetujui, calc.PresenceStatus.izinDisetujui),
    (calc.PresenceStatus.menungguMentor, calc.PresenceStatus.perluTindakanAnda),
    (calc.PresenceStatus.belumDiisi, calc.PresenceStatus.hariLibur),
    (calc.PresenceStatus.tidakHadir, calc.PresenceStatus.kehadiranDitolak),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _LegendItem(status: _rows[i].$1)),
              const SizedBox(width: 12),
              Expanded(child: _LegendItem(status: _rows[i].$2)),
            ],
          ),
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.status});

  final calc.PresenceStatus status;

  @override
  Widget build(BuildContext context) {
    final visual = context.presenceVisual(status);
    final text = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: visual.background,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: visual.border),
          ),
          child: Icon(visual.icon, size: 13, color: visual.accent),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            status.label,
            style: text.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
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
    required this.offWeekdays,
    required this.isToday,
    required this.isPast,
    this.onTap,
  });

  final DateTime? date;
  final bool inPeriod;
  final Attendance? attendance;
  final DailyLog? log;
  final Holiday? holiday;
  final Set<int> offWeekdays;
  final bool isToday;
  final bool isPast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    if (date == null || !inPeriod) {
      return const SizedBox(height: 48);
    }

    final kind = attendance == null ? null : calc.statusToKind(attendance!.status);
    final isOffDay = offWeekdays.contains(date!.weekday);
    final presence = calc.CalendarDay.resolvePresence(
      kind: kind,
      approvalStatus: attendance?.approvalStatus,
      logState: log?.state,
      hasLog: log != null,
      isHoliday: holiday != null,
      isWeekend: isOffDay,
      isPast: isPast,
    );

    final visual = context.presenceVisual(presence);
    final semanticLabel = holiday != null
        ? '${formatDate(date)}, Hari libur ${holiday!.name}'
        : '${formatDate(date)}, ${presence.label}${isToday ? ', hari ini' : ''}';

    return Semantics(
      button: true,
      label: semanticLabel,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              width: 38,
              height: 40,
              decoration: BoxDecoration(
                color: visual.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isToday ? scheme.primary : visual.border,
                  width: isToday ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '${date!.day}',
                    style: text.labelMedium?.copyWith(
                      color: isToday
                          ? scheme.onSurface
                          : visual.foreground,
                      fontWeight:
                          isToday || visual.background != null
                              ? FontWeight.w700
                              : FontWeight.w500,
                      height: 1.1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 1),
                  Icon(visual.icon, size: 11, color: visual.accent),
                ],
              ),
            ),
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
  required Set<int> offWeekdays,
  required DateTime today,
}) {
  final kind = attendance == null ? null : calc.statusToKind(attendance.status);
  final isOffDay = offWeekdays.contains(date.weekday);
  final presence = calc.CalendarDay.resolvePresence(
    kind: kind,
    approvalStatus: attendance?.approvalStatus,
    logState: log?.state,
    hasLog: log != null,
    isHoliday: holiday != null,
    isWeekend: isOffDay,
    isPast: DateTime(date.year, date.month, date.day).isBefore(today),
  );
  final visual = context.presenceVisual(presence);
  final scheme = Theme.of(context).colorScheme;
  final text = Theme.of(context).textTheme;

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.56,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text(formatFullDate(date), style: text.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusChip(
              label: presence.label,
              icon: visual.icon,
              color: visual.foreground,
              background: visual.background ?? scheme.surfaceContainer,
              borderColor: visual.border,
            ),
          ),
          if (holiday != null) ...[
            const SizedBox(height: AppSpacing.md),
            const SectionHeader(title: 'Keterangan hari libur'),
            GroupCard(
              children: [
                GroupRow(
                  label: 'Hari libur',
                  value: holiday.name,
                  showDivider: true,
                ),
                GroupRow(
                  label: 'Cakupan',
                  value: holiday.scopeLabel,
                  showDivider:
                      holiday.justification != null &&
                      holiday.justification!.trim().isNotEmpty,
                ),
                if (holiday.justification != null &&
                    holiday.justification!.trim().isNotEmpty)
                  GroupRow(
                    label: 'Dasar',
                    value: holiday.justification!.trim(),
                  ),
              ],
            ),
          ] else if (isOffDay && attendance == null && log == null) ...[
            const SizedBox(height: AppSpacing.md),
            SoftCard(
              color: scheme.surfaceContainerLow,
              padding: const EdgeInsets.all(14),
              child: Text(
                'Jadwal libur posisi (${formatWeekdayName(date)}). Kehadiran dan laporan harian tidak perlu diisi.',
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
          if (attendance != null) ...[
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(title: 'Detail kehadiran'),
            GroupCard(
              children: [
                GroupRow(
                  label: 'Kehadiran',
                  value: formatAttendanceStatusLabel(attendance.status),
                  icon: Icons.badge_outlined,
                  showDivider: true,
                ),
                GroupRow(
                  label: 'Persetujuan mentor',
                  value: formatApprovalStatusLabel(attendance.approvalStatus),
                  icon: Icons.verified_user_outlined,
                  valueColor: visual.accent,
                  showDivider: attendance.leaveReason != null &&
                      attendance.leaveReason!.trim().isNotEmpty,
                ),
                if (attendance.leaveReason != null &&
                    attendance.leaveReason!.trim().isNotEmpty)
                  GroupRow(
                    label: 'Alasan izin',
                    value: attendance.leaveReason!.trim(),
                    icon: Icons.notes_rounded,
                  ),
              ],
            ),
          ],
          if (log != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _DetailBlock('Uraian aktivitas', log.activityLog),
            _DetailBlock('Pembelajaran yang diperoleh', log.lessonLearned),
            _DetailBlock('Kendala yang dialami', log.obstacles),
            if (log.reviewedAt != null)
              Text(
                'Direview mentor ${formatDate(log.reviewedAt)}',
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
          ] else if (holiday == null && attendance == null && !isOffDay) ...[
            const SizedBox(height: AppSpacing.lg),
            Text(
              DateTime(date.year, date.month, date.day).isAfter(today)
                  ? 'Hari kerja mendatang — belum waktunya mengisi logbook.'
                  : _sameDay(date, today)
                      ? 'Belum ada laporan hari ini. Isi melalui situs MagangHub sebelum 23:59 WIB.'
                      : 'Tidak ada catatan kehadiran atau laporan pada tanggal ini.',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    ),
  );
}

class _DetailBlock extends StatelessWidget {
  const _DetailBlock(this.title, this.content);

  final String title;
  final String? content;

  @override
  Widget build(BuildContext context) {
    if (content == null || content!.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: title,
            padding: const EdgeInsets.only(bottom: 6),
          ),
          SelectableText(
            content!.trim(),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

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
