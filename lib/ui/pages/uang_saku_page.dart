import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/calc.dart' as calc;
import '../../core/formatters.dart';
import '../../data/local/app_settings.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../theme/app_colors.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

class UangSakuPage extends ConsumerStatefulWidget {
  const UangSakuPage({
    super.key,
    this.state,
    this.onRefresh,
    this.onOpenSettings,
  });

  final BerandaState? state;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onOpenSettings;

  @override
  ConsumerState<UangSakuPage> createState() => _UangSakuPageState();
}

class _UangSakuPageState extends ConsumerState<UangSakuPage> {
  int? _selectedPeriod;

  Future<void> _editUmkInline(int? effective) async {
    final manual = await AppSettings.umkOverride();
    if (!mounted) return;
    final picked = await showUmkEditDialog(
      context,
      effectiveUmk: effective,
      hasManualOverride: manual != null,
    );
    if (picked == null) return;
    await AppSettings.setUmkOverride(picked > 0 ? picked : null);
    await ref.read(berandaProvider.notifier).refresh();
    if (!mounted) return;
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
    final beranda = widget.state;
    if (beranda == null) {
      return ErrorPane(
        message: 'Data uang saku belum dimuat. Coba lagi sebentar.',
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
    final selected = (_selectedPeriod ?? beranda.periodIndex)
        .clamp(1, periods.length);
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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Uang saku', style: text.headlineSmall),
                      Text(
                        'Estimasi per periode (pembulatan ke bawah resmi)',
                        style: text.bodySmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                UserAvatar(
                  name: beranda.profile.name,
                  photoUrl: beranda.profile.photoUrl,
                  size: 38,
                  onTap: widget.onOpenSettings,
                  tooltip: 'Akun & pengaturan',
                ),
              ],
            ),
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
              message: 'Gagal memuat perhitungan Periode $selected.',
              onRetry: () => ref.invalidate(periodSnapshotProvider(selected)),
            ),
            data: (snapshot) => _UangSakuBody(
              beranda: beranda,
              snapshot: snapshot,
              onEditUmk: () => _editUmkInline(beranda.umk),
            ),
          ),
        ],
      ),
    );
  }
}

class _UangSakuBody extends StatelessWidget {
  const _UangSakuBody({
    required this.beranda,
    required this.snapshot,
    required this.onEditUmk,
  });

  final BerandaState beranda;
  final PeriodSnapshot snapshot;
  final VoidCallback onEditUmk;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;
    final breakdown = snapshot.stipend;
    final claim = snapshot.claim;
    final readiness = snapshot.readiness;
    final umk = beranda.umk;

    // Jika periode sudah diajukan secara resmi (mis. Periode 1–3), angka
    // resmi dari endpoint `/payment/claims` menjadi acuan utama.
    final effectiveWorkdays =
        claim != null && claim.totalWorkingDays > 0
            ? claim.totalWorkingDays
            : breakdown.workdaysInPeriod;
    final effectivePayable =
        claim != null ? claim.payableDays : breakdown.approvedPayableDays;
    final effectivePercent =
        claim != null ? claim.paidPercent : breakdown.approvedPercent;
    final effectiveRealized = umk == null || effectiveWorkdays <= 0
        ? 0
        : (umk * effectivePayable) ~/ effectiveWorkdays;

    final totalWork = effectiveWorkdays <= 0 ? 1 : effectiveWorkdays;
    final approvedFrac = (effectivePayable / totalWork).clamp(0.0, 1.0);
    final pendingFrac = claim != null
        ? 0.0
        : (breakdown.pendingPayableDays / totalWork)
            .clamp(0.0, 1.0 - approvedFrac);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (claim != null) ...[
          SoftCard(
            color: s.successTint,
            borderColor: s.successBorder,
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.verified_rounded, size: 20, color: s.success),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pengajuan uang saku sudah dikirim',
                        style: text.titleMedium?.copyWith(color: s.success),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${claim.payableDays} dari ${claim.totalWorkingDays} hari dibayar (${claim.paidPercent}%)'
                        '${claim.submittedAt != null ? ' · Diajukan ${formatDateTimeWib(claim.submittedAt)}' : ''}',
                        style: text.bodySmall?.copyWith(
                          color: s.success,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (umk == null)
          SoftCard(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: EmptyState(
              title: 'UMK belum diatur',
              description: beranda.profile.regencyName == null
                  ? 'Isi UMK manual agar estimasi uang saku periode ini muncul.'
                  : 'Wilayah ${beranda.profile.regencyName} belum punya acuan bawaan. Isi nominal UMK secara manual.',
              icon: Icons.calculate_outlined,
              action: FilledButton.icon(
                onPressed: onEditUmk,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Atur UMK sekarang'),
              ),
            ),
          )
        else
          SoftCard(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        claim != null
                            ? 'ESTIMASI PENGAJUAN RESMI'
                            : 'REALISASI DISETUJUI',
                        style: text.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    StatusChip(
                      label: '$effectivePercent% dibayar',
                      color: s.success,
                      background: s.successTint,
                      borderColor: s.successBorder,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatRupiah(effectiveRealized),
                    style: text.displaySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$effectivePayable dari $effectiveWorkdays hari kerja dibayar',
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
                                  Container(
                                    width: w * approvedFrac,
                                    color: s.success,
                                  ),
                                if (pendingFrac > 0)
                                  Container(
                                    width: w * pendingFrac,
                                    color: s.warning,
                                  ),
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
                if (claim == null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Menunggu review mentor (${breakdown.pendingPayableDays} hr)',
                          style: text.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        formatRupiah(breakdown.pendingRealized),
                        style: text.titleMedium?.copyWith(
                          color: breakdown.pendingRealized > 0
                              ? s.warning
                              : scheme.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        claim != null
                            ? 'Potongan hari tidak dibayar'
                            : 'Proyeksi maksimal periode ini',
                        style: text.bodyMedium
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      claim != null
                          ? formatRupiah((umk - effectiveRealized).clamp(0, umk))
                          : formatRupiah(breakdown.projection),
                      style: text.titleMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.sectionGap),
        const SectionHeader(title: 'Rincian hari kerja'),
        GroupCard(
          children: [
            GroupRow(
              label: 'Hari kerja periode',
              value: '$effectiveWorkdays hari',
              showDivider: true,
            ),
            if (claim == null)
              GroupRow(
                label: 'Hari kerja berjalan',
                value: '${breakdown.workdaysElapsed} dari ${breakdown.workdaysInPeriod} hari',
                showDivider: true,
              ),
            GroupRow(
              label: 'Hadir disetujui',
              value: '${claim?.presentDays ?? breakdown.presentDays} hari',
              valueColor: s.success,
              showDivider: true,
            ),
            if (claim == null && breakdown.pendingPresentDays > 0)
              GroupRow(
                label: 'Hadir menunggu review',
                value: '${breakdown.pendingPresentDays} hari',
                valueColor: s.info,
                showDivider: true,
              ),
            GroupRow(
              label: 'Izin dibayar',
              value:
                  '${claim?.paidLeaveDays ?? breakdown.paidLeaveDays} dari ${calc.paidLeaveQuotaPerPeriod} hari',
              showDivider: _hasUnpaidRows(claim, breakdown),
            ),
            if ((claim?.unpaidLeaveDays ?? breakdown.unpaidLeaveDays) > 0)
              GroupRow(
                label: 'Izin di luar kuota (tidak dibayar)',
                value:
                    '${claim?.unpaidLeaveDays ?? breakdown.unpaidLeaveDays} hari',
                valueColor: s.danger,
                showDivider:
                    (claim?.missingDays ?? breakdown.missingDays) > 0 ||
                    (claim?.absentDays ?? breakdown.absentDays) > 0 ||
                    (claim?.rejectedDays ?? breakdown.rejectedDays) > 0,
              ),
            if ((claim?.missingDays ?? breakdown.missingDays) > 0)
              GroupRow(
                label: 'Tanpa catatan kehadiran',
                value: '${claim?.missingDays ?? breakdown.missingDays} hari',
                valueColor: s.warning,
                showDivider:
                    (claim?.absentDays ?? breakdown.absentDays) > 0 ||
                    (claim?.rejectedDays ?? breakdown.rejectedDays) > 0,
              ),
            if ((claim?.absentDays ?? breakdown.absentDays) > 0)
              GroupRow(
                label: 'Tidak hadir (alpa)',
                value: '${claim?.absentDays ?? breakdown.absentDays} hari',
                valueColor: s.danger,
                showDivider:
                    (claim?.rejectedDays ?? breakdown.rejectedDays) > 0,
              ),
            if ((claim?.rejectedDays ?? breakdown.rejectedDays) > 0)
              GroupRow(
                label: 'Kehadiran ditolak mentor',
                value: '${claim?.rejectedDays ?? breakdown.rejectedDays} hari',
                valueColor: s.danger,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        const SectionHeader(title: 'Acuan perhitungan'),
        GroupCard(
          children: [
            GroupRow(
              label: 'UMK acuan',
              value: umk == null ? 'Belum diatur' : formatRupiah(umk),
              onTap: onEditUmk,
              showDivider: true,
            ),
            GroupRow(
              label: 'Wilayah',
              value: beranda.profile.regencyName ?? '-',
              showDivider: true,
            ),
            GroupRow(
              label: 'Tarif per hari kerja',
              value: umk == null || effectiveWorkdays <= 0
                  ? 'Belum diatur'
                  : formatRupiah(umk ~/ effectiveWorkdays),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Estimasi memakai rumus resmi MagangHub (pembulatan ke bawah ke Rupiah): '
          'UMK × hari dibayar ÷ hari kerja periode. Izin hingga 3 hari per periode dibayar; '
          'hari libur nasional dan jadwal libur posisi tidak mengurangi pembayaran.',
          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        if (claim == null && readiness != null) ...[
          const SizedBox(height: AppSpacing.sectionGap),
          const SectionHeader(title: 'Pengajuan uang saku'),
          SoftCard(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusChip(
                  label: readiness.ready
                      ? 'Siap diajukan di situs resmi'
                      : 'Belum siap diajukan',
                  icon: readiness.ready
                      ? Icons.check_circle_outline_rounded
                      : Icons.schedule_rounded,
                  color: readiness.ready ? s.success : s.info,
                  background: readiness.ready ? s.successTint : s.infoTint,
                  borderColor: readiness.ready ? s.successBorder : s.infoBorder,
                ),
                if (readiness.windowOpensAt != null ||
                    readiness.windowClosesAt != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  GroupRow(
                    label: 'Jendela buka',
                    value: formatDateTimeWib(readiness.windowOpensAt),
                    showDivider: true,
                  ),
                  GroupRow(
                    label: 'Jendela tutup',
                    value: formatDateTimeWib(readiness.windowClosesAt),
                  ),
                ],
                if (readiness.finalSurveyRequired) ...[
                  Divider(height: 1, color: scheme.outlineVariant),
                  GroupRow(
                    label: 'Survei akhir peserta',
                    value: readiness.finalSurveyAnswered
                        ? 'Selesai'
                        : 'Belum diisi',
                    valueColor:
                        readiness.finalSurveyAnswered ? s.success : s.warning,
                  ),
                ],
                if (readiness.blockers.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Divider(height: 1, color: scheme.outlineVariant),
                  const SizedBox(height: AppSpacing.md),
                  for (final blocker in readiness.blockers)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: s.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              blocker,
                              style: text.bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  static bool _hasUnpaidRows(
    ClaimSummary? claim,
    calc.StipendBreakdown breakdown,
  ) =>
      (claim?.unpaidLeaveDays ?? breakdown.unpaidLeaveDays) > 0 ||
      (claim?.missingDays ?? breakdown.missingDays) > 0 ||
      (claim?.absentDays ?? breakdown.absentDays) > 0 ||
      (claim?.rejectedDays ?? breakdown.rejectedDays) > 0;
}

/// Dialog pengeditan UMK manual yang dipakai bersama oleh halaman Uang saku dan
/// halaman Akun. Controller dikelola dalam [State] sehingga baru dibuang setelah
/// animasi penutupan dialog selesai.
Future<int?> showUmkEditDialog(
  BuildContext context, {
  required int? effectiveUmk,
  required bool hasManualOverride,
}) {
  return showDialog<int>(
    context: context,
    builder: (_) => _UmkEditDialog(
      effectiveUmk: effectiveUmk,
      hasManualOverride: hasManualOverride,
    ),
  );
}

class _UmkEditDialog extends StatefulWidget {
  const _UmkEditDialog({
    required this.effectiveUmk,
    required this.hasManualOverride,
  });

  final int? effectiveUmk;
  final bool hasManualOverride;

  @override
  State<_UmkEditDialog> createState() => _UmkEditDialogState();
}

class _UmkEditDialogState extends State<_UmkEditDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final initial = widget.effectiveUmk ?? 0;
    _controller = TextEditingController(text: initial > 0 ? '$initial' : '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final digitsOnly = _controller.text.replaceAll(RegExp(r'[^0-9]'), '');
    final parsed = int.tryParse(digitsOnly) ?? 0;

    return AlertDialog(
      title: const Text('UMK acuan'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Upah minimum kota/kabupaten tempat magang, dipakai untuk menghitung estimasi uang saku.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Nilai UMK (Rp)',
              hintText: '5437203',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            parsed > 0 ? formatRupiah(parsed) : 'Masukkan nominal angka',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
          ),
        ],
      ),
      actions: [
        if (widget.hasManualOverride)
          TextButton(
            onPressed: () => Navigator.of(context).pop(0),
            child: const Text('Pakai bawaan'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: parsed > 0 ? () => Navigator.of(context).pop(parsed) : null,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
