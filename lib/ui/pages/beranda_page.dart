import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../theme/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

enum LogbookStatus { empty, pending, needAction, approved, rejected, offDay }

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
    required this.logbookStatus,
    required this.countdown,
    required this.leaveUsed,
    required this.leaveQuota,
    required this.umk,
    required this.regencyName,
    required this.realized,
    required this.projection,
    required this.presentDays,
    required this.paidDays,
    required this.notReportedDays,
    required this.workdaysElapsed,
    required this.workdaysTotal,
    required this.periodIndex,
    required this.periodStart,
    required this.periodEnd,
    required this.unreadAnnouncements,
    this.recentAnnouncements = const [],
    this.photoUrl,
    this.syncedLabel,
  });

  final String name;
  final String unit;
  final String? photoUrl;
  final LogbookStatus logbookStatus;
  final Duration? countdown;
  final int leaveUsed;
  final int leaveQuota;

  /// Acuan upah minimum yang dipakai. Null berarti belum diatur, sehingga
  /// angka uang saku tidak ditampilkan supaya tidak terbaca sebagai nol.
  final num? umk;
  final String? regencyName;
  final num realized;
  final num projection;
  final int presentDays;
  final int paidDays;
  final int notReportedDays;
  final int workdaysElapsed;
  final int workdaysTotal;
  final int periodIndex;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int unreadAnnouncements;
  final List<AnnouncementPreview> recentAnnouncements;
  final String? syncedLabel;
}

class BerandaPage extends StatelessWidget {
  const BerandaPage({
    super.key,
    required this.data,
    this.onOpenSettings,
    this.onOpenStipend,
    this.onOpenAnnouncements,
    this.onOpenAnnouncement,
    this.onSync,
    this.onOpenWebsite,
  });

  final BerandaViewData data;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenStipend;
  final VoidCallback? onOpenAnnouncements;
  final void Function(int id)? onOpenAnnouncement;
  final VoidCallback? onSync;
  final VoidCallback? onOpenWebsite;

  @override
  Widget build(BuildContext context) {
    final pastel = context.pastel;
    final status = context.status;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.gutter,
        AppSpacing.md,
        AppSpacing.gutter,
        AppSpacing.xxl,
      ),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        _Header(
          data: data,
          onOpenSettings: onOpenSettings,
          onOpenAnnouncements: onOpenAnnouncements,
        ),
        const SizedBox(height: AppSpacing.xl),
        _TodayHero(data: data, onOpenWebsite: onOpenWebsite, onSync: onSync),
        const SizedBox(height: AppSpacing.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: StatCard(
                  label: 'Kehadiran',
                  value: '${data.presentDays} hari',
                  caption: 'hadir periode ini',
                  icon: Icons.event_available_rounded,
                  background: pastel.mint,
                  foreground: pastel.onMint,
                  onTap: onOpenStipend,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Uang saku',
                  value: data.umk == null
                      ? 'Belum diatur'
                      : formatRupiahCompact(data.realized),
                  caption: data.umk == null ? 'atur UMK di Akun' : 'realisasi',
                  icon: Icons.account_balance_wallet_rounded,
                  background: pastel.mango,
                  foreground: pastel.onMango,
                  onTap: onOpenStipend,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: StatCard(
                  label: 'Izin',
                  value: '${data.leaveUsed} dari ${data.leaveQuota}',
                  caption: 'terpakai periode ini',
                  icon: Icons.event_busy_rounded,
                  background: pastel.pink,
                  foreground: pastel.onPink,
                  onTap: onOpenStipend,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: StatCard(
                  label: 'Pengumuman',
                  value: data.unreadAnnouncements > 0
                      ? '${data.unreadAnnouncements} baru'
                      : 'Terbaca',
                  caption: 'dari MagangHub',
                  icon: Icons.campaign_rounded,
                  background: pastel.lilac,
                  foreground: pastel.onLilac,
                  onTap: onOpenAnnouncements,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        _PeriodSection(data: data, statusDanger: status.danger),
        const SizedBox(height: AppSpacing.sectionGap),
        _AnnouncementSection(
          data: data,
          onOpenAll: onOpenAnnouncements,
          onOpenItem: onOpenAnnouncement,
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          data.syncedLabel ?? 'Belum pernah sinkron',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.data,
    this.onOpenSettings,
    this.onOpenAnnouncements,
  });

  final BerandaViewData data;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenAnnouncements;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final initials = data.name
        .split(' ')
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    final fallback = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: text.labelLarge?.copyWith(color: scheme.onPrimaryContainer),
      ),
    );

    final url = data.photoUrl;
    final avatar = (url == null || url.isEmpty)
        ? fallback
        : ClipOval(
            child: Image.network(
              url,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => fallback,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : fallback,
            ),
          );

    return Row(
      children: [
        avatar,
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
              const SizedBox(height: 2),
              Text(
                data.unit,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onOpenAnnouncements,
          tooltip: 'Pengumuman',
          icon: Badge(
            isLabelVisible: data.unreadAnnouncements > 0,
            label: Text('${data.unreadAnnouncements}'),
            child: const Icon(Icons.notifications_none_rounded),
          ),
        ),
        IconButton(
          onPressed: onOpenSettings,
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }
}

class _TodayHero extends StatelessWidget {
  const _TodayHero({required this.data, this.onOpenWebsite, this.onSync});

  final BerandaViewData data;
  final VoidCallback? onOpenWebsite;
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) {
    final pastel = context.pastel;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final status = context.status;

    final (label, icon) = switch (data.logbookStatus) {
      LogbookStatus.empty => ('Belum diisi', Icons.edit_note_rounded),
      LogbookStatus.pending => ('Menunggu review mentor', Icons.hourglass_top_rounded),
      LogbookStatus.needAction => ('Perlu tindakan Anda', Icons.warning_amber_rounded),
      LogbookStatus.approved => ('Hadir disetujui', Icons.verified_rounded),
      LogbookStatus.rejected => ('Kehadiran ditolak', Icons.report_gmailerrorred_rounded),
      LogbookStatus.offDay => ('Hari libur', Icons.beach_access_rounded),
    };

    return GradientCard(
      from: pastel.heroFrom,
      to: pastel.heroTo,
      foreground: pastel.onHero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatFullDate(DateTime.now()).toUpperCase(),
            style: text.labelSmall?.copyWith(color: pastel.onHero.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(icon, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: text.headlineSmall?.copyWith(color: pastel.onHero),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (data.logbookStatus == LogbookStatus.needAction)
                Icon(Icons.warning_amber_rounded, size: 20, color: status.warning),
              if (data.logbookStatus == LogbookStatus.rejected)
                Icon(Icons.priority_high_rounded, size: 20, color: status.danger),
            ],
          ),
          if (data.countdown != null) ...[
            const SizedBox(height: AppSpacing.xs),
            _CountdownText(initial: data.countdown!, color: pastel.onHero),
          ] else
            const SizedBox(height: AppSpacing.xs),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onOpenWebsite,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Buka situs resmi'),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.center,
            child: TextButton.icon(
              onPressed: onSync,
              icon: Icon(Icons.sync_rounded, size: 16, color: scheme.primary),
              label: const Text('Sinkron sekarang'),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodSection extends StatelessWidget {
  const _PeriodSection({required this.data, required this.statusDanger});

  final BerandaViewData data;
  final Color statusDanger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final progress = data.workdaysTotal == 0
        ? 0.0
        : (data.workdaysElapsed / data.workdaysTotal).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Periode ${data.periodIndex}  ·  '
              '${formatDate(data.periodStart)} - ${formatDate(data.periodEnd)}',
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: scheme.surfaceContainer,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${data.workdaysElapsed} dari ${data.workdaysTotal} hari kerja · '
          '${(progress * 100).round()}%',
          style: text.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GroupCard(
          children: [
            GroupRow(
              label: 'Hadir',
              value: '${data.presentDays} hari',
              showDivider: true,
            ),
            GroupRow(
              label: 'Belum ada laporan',
              value: '${data.notReportedDays} hari',
              valueColor: data.notReportedDays > 0 ? statusDanger : null,
              showDivider: true,
            ),
            GroupRow(
              label: 'Estimasi uang saku',
              value: formatRupiah(data.realized),
              valueColor: context.pastel.onMango,
            ),
          ],
        ),
      ],
    );
  }
}

class _AnnouncementSection extends StatelessWidget {
  const _AnnouncementSection({
    required this.data,
    this.onOpenAll,
    this.onOpenItem,
  });

  final BerandaViewData data;
  final VoidCallback? onOpenAll;
  final void Function(int id)? onOpenItem;

  @override
  Widget build(BuildContext context) {
    final items = data.recentAnnouncements.take(2).toList();
    final pastel = context.pastel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Pengumuman',
          trailing: data.unreadAnnouncements > 0
              ? StatusChip(
                  label: '${data.unreadAnnouncements} baru',
                  color: pastel.onLilac,
                  background: pastel.lilac,
                )
              : null,
        ),
        GroupCard(
          children: items.isEmpty
              ? const [
                  EmptyState(
                    title: 'Belum ada pengumuman',
                    icon: Icons.campaign_outlined,
                  ),
                ]
              : [
                  for (var i = 0; i < items.length; i++)
                    GroupRow(
                      label: items[i].title,
                      value: formatDate(items[i].date),
                      onTap: onOpenItem == null
                          ? onOpenAll
                          : () => onOpenItem!(items[i].id),
                      showDivider: i < items.length - 1,
                    ),
                ],
        ),
        if (onOpenAll != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onOpenAll,
              child: const Text('Lihat semua'),
            ),
          ),
        ],
      ],
    );
  }
}

class _CountdownText extends StatefulWidget {
  const _CountdownText({required this.initial, required this.color});

  final Duration initial;
  final Color color;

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
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _deadline.difference(DateTime.now());
    return Text(
      'Sisa ${formatCountdown(remaining)} sampai 23:59 WIB',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: widget.color.withValues(alpha: 0.85),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
    );
  }
}
