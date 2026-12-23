import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/calc.dart';
import '../../core/formatters.dart';
import '../../providers.dart' show WorkdayTick;
import '../../sync/change_tracker.dart' show ClaimWindowNotice;
import '../../update/app_updater.dart';
import '../theme/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

enum LogbookStatus {
  empty,
  pending,
  needAction,
  approved,
  leave,
  rejected,
  absent,
  offDay,
}

class AnnouncementPreview {
  const AnnouncementPreview({
    required this.id,
    required this.title,
    required this.date,
    required this.unread,
  });

  final int id;
  final String title;
  final DateTime? date;
  final bool unread;
}

class BerandaViewData {
  const BerandaViewData({
    required this.name,
    required this.unit,
    required this.todayWib,
    required this.logbookStatus,
    required this.countdown,
    required this.leaveUsed,
    required this.leaveQuota,
    required this.umk,
    required this.regencyName,
    required this.realized,
    this.pendingRealized = 0,
    required this.projection,
    required this.presentDays,
    this.pendingDays = 0,
    required this.paidDays,
    this.approvedPercent = 0,
    required this.notReportedDays,
    required this.workdaysElapsed,
    required this.workdaysTotal,
    required this.periodIndex,
    this.totalPeriods = 6,
    required this.periodStart,
    required this.periodEnd,
    required this.unreadAnnouncements,
    this.recentAnnouncements = const [],
    this.workdayTicks = const [],
    this.claimNotice,
    this.photoUrl,
    this.syncedLabel,
  });

  final String name;
  final String unit;
  final String? photoUrl;
  final DateTime todayWib;
  final LogbookStatus logbookStatus;
  final Duration? countdown;
  final int leaveUsed;
  final int leaveQuota;
  final num? umk;
  final String? regencyName;
  final num realized;
  final num pendingRealized;
  final num projection;
  final int presentDays;
  final int pendingDays;
  final int paidDays;
  final int approvedPercent;
  final int notReportedDays;
  final int workdaysElapsed;
  final int workdaysTotal;
  final int periodIndex;
  final int totalPeriods;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int unreadAnnouncements;
  final List<AnnouncementPreview> recentAnnouncements;
  final List<WorkdayTick> workdayTicks;
  final ClaimWindowNotice? claimNotice;
  final String? syncedLabel;

  BerandaViewData copyWith({
    int? unreadAnnouncements,
    List<AnnouncementPreview>? recentAnnouncements,
  }) =>
      BerandaViewData(
        name: name,
        unit: unit,
        photoUrl: photoUrl,
        todayWib: todayWib,
        logbookStatus: logbookStatus,
        countdown: countdown,
        leaveUsed: leaveUsed,
        leaveQuota: leaveQuota,
        umk: umk,
        regencyName: regencyName,
        realized: realized,
        pendingRealized: pendingRealized,
        projection: projection,
        presentDays: presentDays,
        pendingDays: pendingDays,
        paidDays: paidDays,
        approvedPercent: approvedPercent,
        notReportedDays: notReportedDays,
        workdaysElapsed: workdaysElapsed,
        workdaysTotal: workdaysTotal,
        periodIndex: periodIndex,
        totalPeriods: totalPeriods,
        periodStart: periodStart,
        periodEnd: periodEnd,
        unreadAnnouncements: unreadAnnouncements ?? this.unreadAnnouncements,
        recentAnnouncements: recentAnnouncements ?? this.recentAnnouncements,
        workdayTicks: workdayTicks,
        claimNotice: claimNotice,
        syncedLabel: syncedLabel,
      );
}

/// Layar Beranda **Harbor Metric Slate**:
/// 1. Kartu status & tenggat 23:59 WIB hari ini (CTA adaptif terhadap status)
/// 2. Denyut Periode (Period Pulse Strip) 21 → 20
/// 3. Realisasi Uang Saku (Disetujui vs Menunggu + proyeksi maksimal)
/// 4. Ringkasan singkat Jatah Izin & Pengumuman (tanpa duplikasi)
class BerandaPage extends StatelessWidget {
  const BerandaPage({
    super.key,
    required this.data,
    this.isRefreshing = false,
    this.availableUpdate,
    this.onOpenUpdate,
    this.onOpenSettings,
    this.onOpenHistory,
    this.onOpenStipend,
    this.onOpenAnnouncements,
    this.onOpenAnnouncement,
    this.onSync,
    this.onOpenWebsite,
  });

  final BerandaViewData data;
  final bool isRefreshing;
  final AppRelease? availableUpdate;
  final VoidCallback? onOpenUpdate;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenStipend;
  final VoidCallback? onOpenAnnouncements;
  final void Function(int id)? onOpenAnnouncement;
  final VoidCallback? onSync;
  final VoidCallback? onOpenWebsite;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.sm,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        _TopBar(data: data, onOpenSettings: onOpenSettings),
        if (availableUpdate != null && onOpenUpdate != null) ...[
          const SizedBox(height: AppSpacing.md),
          _UpdateNoticeRow(
            release: availableUpdate!,
            onTap: onOpenUpdate!,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        _TodayDossierCard(
          data: data,
          isRefreshing: isRefreshing,
          onOpenWebsite: onOpenWebsite,
          onSync: onSync,
        ),
        if (data.claimNotice != null) ...[
          const SizedBox(height: AppSpacing.md),
          _ClaimWindowBanner(
            notice: data.claimNotice!,
            onTap: onOpenStipend,
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        _PeriodPulseCard(
          data: data,
          onTap: onOpenHistory,
        ),
        const SizedBox(height: AppSpacing.md),
        _StipendSplitCard(
          data: data,
          onOpenStipend: onOpenStipend,
          onOpenSettings: onOpenSettings,
        ),
        const SizedBox(height: AppSpacing.md),
        GroupCard(
          children: [
            GroupRow(
              label: 'Jatah izin dibayar',
              value: '${data.leaveUsed} dari ${data.leaveQuota} hari',
              icon: Icons.event_available_outlined,
              onTap: onOpenHistory,
              showDivider: true,
            ),
            GroupRow(
              label: 'Pengumuman MagangHub',
              subtitle: data.recentAnnouncements.isNotEmpty
                  ? data.recentAnnouncements.first.title
                  : null,
              value: data.unreadAnnouncements > 0
                  ? '${data.unreadAnnouncements} baru'
                  : 'Terbaca',
              valueColor: data.unreadAnnouncements > 0 ? scheme.primary : null,
              icon: Icons.campaign_outlined,
              onTap: onOpenAnnouncements,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Text(
                '${data.syncedLabel ?? 'Belum pernah sinkron'} · Tarik untuk perbarui',
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.data, this.onOpenSettings});

  final BerandaViewData data;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          const AppBrandMark(size: 36),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.name,
                  style: text.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (data.unit.isNotEmpty)
                  Text(
                    data.unit,
                    style:
                        text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          UserAvatar(
            name: data.name,
            photoUrl: data.photoUrl,
            size: 38,
            onTap: onOpenSettings,
            tooltip: 'Akun & pengaturan',
          ),
        ],
      ),
    );
  }
}

class _ClaimWindowBanner extends StatelessWidget {
  const _ClaimWindowBanner({required this.notice, this.onTap});

  final ClaimWindowNotice notice;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final s = context.status;

    final (Color fg, Color bg, Color border, IconData icon) = notice.isWindowOpen
        ? (notice.isReady
            ? (
                s.success,
                s.successTint,
                s.successBorder,
                Icons.verified_rounded,
              )
            : (
                s.warning,
                s.warningTint,
                s.warningBorder,
                Icons.assignment_late_outlined,
              ))
        : (
            s.info,
            s.infoTint,
            s.infoBorder,
            Icons.event_note_rounded,
          );

    return SoftCard(
      onTap: onTap,
      color: bg,
      borderColor: border,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notice.title,
                  style: text.labelLarge?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notice.subtitle,
                  style: text.bodySmall?.copyWith(color: fg),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 20, color: fg),
        ],
      ),
    );
  }
}

class _UpdateNoticeRow extends StatelessWidget {
  const _UpdateNoticeRow({required this.release, required this.onTap});

  final AppRelease release;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return SoftCard(
      color: scheme.primaryContainer,
      borderColor: scheme.primary.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            Icons.system_update_rounded,
            size: 20,
            color: scheme.onPrimaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pembaruan v${release.version} tersedia — ketuk untuk lihat & pasang',
              style: text.labelMedium?.copyWith(
                color: scheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: scheme.onPrimaryContainer,
          ),
        ],
      ),
    );
  }
}

class _TodayDossierCard extends StatelessWidget {
  const _TodayDossierCard({
    required this.data,
    required this.isRefreshing,
    this.onOpenWebsite,
    this.onSync,
  });

  final BerandaViewData data;
  final bool isRefreshing;
  final VoidCallback? onOpenWebsite;
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;

    final (
      String badgeLabel,
      String headline,
      String subline,
      IconData icon,
      Color fg,
      Color bg,
      Color bd,
      bool urgentAction,
    ) = switch (data.logbookStatus) {
      LogbookStatus.empty => (
          'Belum diisi',
          'Logbook hari ini',
          'Isi laporan harian sebelum 23:59 WIB',
          Icons.edit_note_rounded,
          s.warning,
          s.warningTint,
          s.warningBorder,
          true,
        ),
      LogbookStatus.needAction => (
          'Perlu tindakan Anda',
          'Logbook perlu revisi',
          'Mentor mengembalikan laporan untuk diperbaiki',
          Icons.warning_amber_rounded,
          s.warning,
          s.warningTint,
          s.warningBorder,
          true,
        ),
      LogbookStatus.rejected => (
          'Kehadiran ditolak',
          'Kehadiran ditolak mentor',
          'Periksa detail di situs resmi MagangHub',
          Icons.close_rounded,
          s.danger,
          s.dangerTint,
          s.dangerBorder,
          true,
        ),
      LogbookStatus.absent => (
          'Tidak hadir',
          'Tidak hadir tanpa keterangan',
          'Tercatat sebagai absen pada hari ini',
          Icons.circle,
          s.danger,
          s.dangerTint,
          s.dangerBorder,
          false,
        ),
      LogbookStatus.pending => (
          'Menunggu mentor',
          'Laporan sudah terkirim',
          'Menunggu persetujuan mentor untuk masuk realisasi',
          Icons.schedule_rounded,
          s.info,
          s.infoTint,
          s.infoBorder,
          false,
        ),
      LogbookStatus.approved => (
          'Hadir disetujui',
          'Kehadiran hari ini selesai',
          'Logbook dan kehadiran sudah disetujui mentor',
          Icons.check_rounded,
          s.success,
          s.successTint,
          s.successBorder,
          false,
        ),
      LogbookStatus.leave => (
          'Izin disetujui',
          'Izin hari ini disetujui',
          'Masuk hitungan izin berbayar selama dalam kuota 3 hari',
          Icons.remove_rounded,
          s.success,
          s.successTint,
          s.successBorder,
          false,
        ),
      LogbookStatus.offDay => (
          'Hari libur',
          'Tidak perlu isi logbook',
          'Hari libur nasional atau jadwal libur posisi',
          Icons.event_busy_rounded,
          s.neutral,
          s.neutralTint,
          s.neutralBorder,
          false,
        ),
    };

    return SoftCard(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatFullDate(data.todayWib),
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusChip(
                label: badgeLabel,
                icon: icon,
                color: fg,
                background: bg,
                borderColor: bd,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(headline, style: text.headlineSmall),
          const SizedBox(height: 4),
          if (data.countdown != null)
            _CountdownText(initial: data.countdown!, accentColor: fg)
          else
            Text(
              subline,
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Expanded(
                child: urgentAction
                    ? FilledButton.icon(
                        onPressed: onOpenWebsite,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Buka situs MagangHub'),
                      )
                    : OutlinedButton.icon(
                        onPressed: onOpenWebsite,
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Buka situs MagangHub'),
                      ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton.outlined(
                  onPressed: isRefreshing ? null : onSync,
                  tooltip: 'Sinkron sekarang',
                  style: IconButton.styleFrom(
                    side: BorderSide(color: scheme.outline),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: isRefreshing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.sync_rounded, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Signature move Harbor Metric Slate: satu batang denyut per hari kerja dalam
/// periode aktif (21 → 20) agar kepatuhan satu periode terbaca dalam sekejap.
class _PeriodPulseCard extends StatelessWidget {
  const _PeriodPulseCard({required this.data, this.onTap});

  final BerandaViewData data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;
    final ticks = data.workdayTicks;
    final remaining =
        (data.workdaysTotal - data.workdaysElapsed).clamp(0, data.workdaysTotal);

    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'DENYUT PERIODE ${data.periodIndex} (${data.workdaysTotal} HARI KERJA)',
                  style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${formatShortDate(data.periodStart)} – ${formatShortDate(data.periodEnd)}',
                style: text.labelMedium?.copyWith(
                  color: scheme.primary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            label:
                'Progres periode ${data.periodIndex}: ${data.paidDays} dari ${data.workdaysTotal} hari dibayar (${data.approvedPercent}%)',
            child: SizedBox(
              height: 28,
              child: ticks.isEmpty
                  ? Center(
                      child: Text(
                        'Belum ada hari kerja di periode ini',
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < ticks.length; i++) ...[
                          if (i > 0) const SizedBox(width: 3),
                          Expanded(
                            child: _PulseTickBar(
                              tick: ticks[i],
                              scheme: scheme,
                              status: s,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${data.paidDays} disetujui'
                  '${data.pendingDays > 0 ? ' · ${data.pendingDays} menunggu' : ''}'
                  ' · $remaining hari kerja tersisa',
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                '${data.approvedPercent}%',
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PulseTickBar extends StatelessWidget {
  const _PulseTickBar({
    required this.tick,
    required this.scheme,
    required this.status,
  });

  final WorkdayTick tick;
  final ColorScheme scheme;
  final StatusPalette status;

  @override
  Widget build(BuildContext context) {
    final (double height, Color fill, Color? border) = switch (tick.status) {
      PresenceStatus.hadirDisetujui || PresenceStatus.izinDisetujui => (
          24.0,
          status.success,
          null,
        ),
      PresenceStatus.menungguMentor => (20.0, status.info, null),
      PresenceStatus.perluTindakanAnda => (22.0, status.warning, null),
      PresenceStatus.kehadiranDitolak || PresenceStatus.tidakHadir => (
          18.0,
          status.danger,
          null,
        ),
      PresenceStatus.belumDiisi when tick.isToday => (
          28.0,
          scheme.primary,
          scheme.onSurface,
        ),
      PresenceStatus.belumDiisi when !tick.isFuture => (
          14.0,
          Colors.transparent,
          status.danger,
        ),
      _ => (10.0, scheme.surfaceContainerHigh, null),
    };

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(3),
        border: border == null ? null : Border.all(color: border, width: 1.2),
      ),
    );
  }
}

class _StipendSplitCard extends StatelessWidget {
  const _StipendSplitCard({
    required this.data,
    this.onOpenStipend,
    this.onOpenSettings,
  });

  final BerandaViewData data;
  final VoidCallback? onOpenStipend;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;

    if (data.umk == null) {
      return SoftCard(
        onTap: onOpenSettings ?? onOpenStipend,
        padding: const EdgeInsets.all(AppSpacing.cardPadding),
        child: Row(
          children: [
            TintedIcon(
              icon: Icons.calculate_outlined,
              color: scheme.primary,
              background: scheme.primaryContainer,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Acuan UMK belum diatur', style: text.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Atur UMK di halaman Akun agar estimasi uang saku muncul.',
                    style:
                        text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      );
    }

    final totalDays = data.workdaysTotal <= 0 ? 1 : data.workdaysTotal;
    final approvedFrac = (data.paidDays / totalDays).clamp(0.0, 1.0);
    final pendingFrac = (data.pendingDays / totalDays).clamp(0.0, 1.0 - approvedFrac);

    return SoftCard(
      onTap: onOpenStipend,
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final maxRegencyWidth = constraints.maxWidth.isFinite
                  ? constraints.maxWidth * 0.48
                  : 160.0;
              return Row(
                children: [
                  Expanded(
                    child: Text(
                      'REALISASI UANG SAKU',
                      style: text.labelSmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  if (data.regencyName != null &&
                      data.regencyName!.isNotEmpty) ...[
                    const SizedBox(width: AppSpacing.sm),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxRegencyWidth),
                      child: Text(
                        data.regencyName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: text.labelMedium?.copyWith(color: scheme.primary),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatRupiah(data.realized),
              style: text.headlineMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Proyeksi maks ${formatRupiah(data.projection)} · ${data.paidDays} dari ${data.workdaysTotal} hari dibayar',
            style: text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 8,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  return Stack(
                    children: [
                      Container(color: scheme.surfaceContainer),
                      Row(
                        children: [
                          if (approvedFrac > 0)
                            Container(width: w * approvedFrac, color: s.success),
                          if (pendingFrac > 0)
                            Container(width: w * pendingFrac, color: s.info),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: scheme.outlineVariant),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: _SplitFigure(
                  dotColor: s.success,
                  label: 'Disetujui (${data.paidDays} hr)',
                  value: formatRupiah(data.realized),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _SplitFigure(
                  dotColor: s.info,
                  label: 'Menunggu (${data.pendingDays} hr)',
                  value: formatRupiah(data.pendingRealized),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SplitFigure extends StatelessWidget {
  const _SplitFigure({
    required this.dotColor,
    required this.label,
    required this.value,
  });

  final Color dotColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.titleMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CountdownText extends StatefulWidget {
  const _CountdownText({required this.initial, required this.accentColor});

  final Duration initial;
  final Color accentColor;

  @override
  State<_CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<_CountdownText> {
  late DateTime _deadline;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _deadline = DateTime.now().add(widget.initial);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant _CountdownText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initial != widget.initial) {
      _deadline = DateTime.now().add(widget.initial);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _deadline.difference(DateTime.now());
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Sisa ${formatCountdown(remaining)}',
            style: text.bodyMedium?.copyWith(
              color: widget.accentColor,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          TextSpan(
            text: ' sampai batas 23:59 WIB',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
