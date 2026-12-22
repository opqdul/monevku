import 'package:flutter/material.dart';

import '../../core/calc.dart';
import '../../core/formatters.dart';
import '../theme/app_theme.dart';
import 'soft_card.dart';

/// Jarak standar untuk seluruh layar.
class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  static const gutter = 16.0;
  static const sectionGap = 24.0;
  static const cardPadding = 16.0;
  static const rowHeight = 48.0;
}

/// Tanda merek MonevKu (ikon grafik naik selaras dengan ikon peluncur & splash).
class AppBrandMark extends StatelessWidget {
  const AppBrandMark({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: scheme.primary,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: CustomPaint(
        painter: _BrandGlyphPainter(color: scheme.onPrimary),
      ),
    );
  }
}

class _BrandGlyphPainter extends CustomPainter {
  const _BrandGlyphPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pad = size.width * 0.20;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    Offset pt(double x, double y) => Offset(pad + x * w, pad + y * h);

    final points = [
      pt(0.06, 0.78),
      pt(0.38, 0.44),
      pt(0.56, 0.62),
      pt(0.90, 0.24),
    ];

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.085).clamp(2.2, 5.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke);

    final dot = Paint()..color = color;
    canvas.drawCircle(
      points.last,
      (size.width * 0.078).clamp(2.2, 4.6),
      dot,
    );
  }

  @override
  bool shouldRepaint(_BrandGlyphPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Avatar peserta yang selalu menampilkan inisial saat foto belum dimuat atau gagal.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photoUrl,
    this.size = 40,
    this.onTap,
    this.tooltip,
  });

  final String name;
  final String? photoUrl;
  final double size;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    final safeInitials = initials.isEmpty ? 'M' : initials;

    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
        border: Border.all(color: scheme.outline),
      ),
      child: Text(
        safeInitials,
        style: text.labelLarge?.copyWith(
          color: scheme.onPrimaryContainer,
          fontSize: size * 0.34,
        ),
      ),
    );

    final url = photoUrl?.trim();
    final Widget imageWidget = (url == null || url.isEmpty)
        ? fallback
        : ClipOval(
            child: SizedBox(
              width: size,
              height: size,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  fallback,
                  Image.network(
                    url,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    frameBuilder: (_, child, frame, _) =>
                        frame == null ? const SizedBox.shrink() : child,
                  ),
                ],
              ),
            ),
          );

    if (onTap == null) return imageWidget;

    final hitSize = size < 48 ? 48.0 : size;
    final tappable = Material(
      color: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: hitSize,
          height: hitSize,
          child: Align(
            alignment: Alignment.centerRight,
            child: imageWidget,
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      label: tooltip ?? 'Buka akun dan pengaturan',
      child: tooltip == null
          ? tappable
          : Tooltip(message: tooltip!, child: tappable),
    );
  }
}

/// Pemilih periode `< Periode 1 .. 6 >` untuk Riwayat dan Uang saku.
class PeriodSwitcherCard extends StatelessWidget {
  const PeriodSwitcherCard({
    super.key,
    required this.periods,
    required this.selectedIndex,
    required this.currentIndex,
    required this.onSelect,
  });

  final List<PeriodInfo> periods;
  final int selectedIndex;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final clamped = selectedIndex.clamp(1, periods.length);
    final period = periods[clamped - 1];
    final canPrev = clamped > 1;
    final canNext = clamped < periods.length;
    final isCurrent = clamped == currentIndex;

    return SoftCard(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Row(
        children: [
          IconButton(
            onPressed: canPrev ? () => onSelect(clamped - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            tooltip: 'Periode sebelumnya',
          ),
          Expanded(
            child: InkWell(
              onTap: () => _pickPeriodSheet(context),
              borderRadius: BorderRadius.circular(AppTheme.radiusControl),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        Text(
                          'Periode ${period.index} dari ${periods.length}',
                          textAlign: TextAlign.center,
                          style: text.titleMedium?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (isCurrent)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'aktif',
                              style: text.labelSmall?.copyWith(
                                color: scheme.onPrimaryContainer,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDate(period.start)} – ${formatDate(period.end)}',
                      textAlign: TextAlign.center,
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: canNext ? () => onSelect(clamped + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: 'Periode berikutnya',
          ),
        ],
      ),
    );
  }

  Future<void> _pickPeriodSheet(BuildContext context) async {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Pilih periode magang', style: text.titleLarge),
            ),
            for (final item in periods)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusControl),
                ),
                selected: item.index == selectedIndex,
                selectedTileColor: scheme.primaryContainer.withValues(alpha: 0.55),
                leading: CircleAvatar(
                  radius: 16,
                  backgroundColor: item.index == selectedIndex
                      ? scheme.primary
                      : scheme.surfaceContainer,
                  child: Text(
                    '${item.index}',
                    style: text.labelMedium?.copyWith(
                      color: item.index == selectedIndex
                          ? scheme.onPrimary
                          : scheme.onSurface,
                    ),
                  ),
                ),
                title: Text('Periode ${item.index}'),
                subtitle: Text(
                  '${formatDate(item.start)} – ${formatDate(item.end)}',
                  style: text.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                trailing: item.index == currentIndex
                    ? Text(
                        'Aktif',
                        style: text.labelMedium?.copyWith(color: scheme.primary),
                      )
                    : null,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onSelect(item.index);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Judul bagian di luar kartu.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: 8),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Satu kartu berisi beberapa baris terkait.
class GroupCard extends StatelessWidget {
  const GroupCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.cardPadding,
      vertical: AppSpacing.xs,
    ),
    this.onTap,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      onTap: onTap,
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// Baris di dalam kartu: label kiri, nilai kanan.
///
/// Nilai dibungkus [Flexible] agar teks panjang (nama kabupaten/provinsi atau
/// font 1.3x) membungkus/memendek rapi tanpa pernah memicu RenderFlex overflow.
class GroupRow extends StatelessWidget {
  const GroupRow({
    super.key,
    required this.label,
    this.subtitle,
    this.value,
    this.icon,
    this.iconColor,
    this.valueColor,
    this.onTap,
    this.showDivider = false,
    this.trailing,
    this.labelMaxLines = 2,
  });

  final String label;
  final String? subtitle;
  final String? value;
  final IconData? icon;
  final Color? iconColor;
  final Color? valueColor;
  final VoidCallback? onTap;
  final bool showDivider;
  final Widget? trailing;
  final int labelMaxLines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final labelColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: text.bodyMedium,
          maxLines: labelMaxLines,
          overflow: TextOverflow.ellipsis,
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );

    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.rowHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxValueWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth * (icon != null ? 0.48 : 0.58)
                : 220.0;
            return Row(
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 20,
                    color: iconColor ?? scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(child: labelColumn),
                if (value != null) ...[
                  const SizedBox(width: AppSpacing.md),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxValueWidth),
                    child: Text(
                      value!,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(
                        color: valueColor ?? scheme.onSurface,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                if (trailing != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  trailing!,
                ],
                if (onTap != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );

    final content = onTap == null
        ? row
        : InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppTheme.radiusControl),
            child: row,
          );

    if (!showDivider) return content;
    return Column(
      children: [
        content,
        Divider(height: 1, thickness: 1, color: scheme.outlineVariant),
      ],
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.description,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String? description;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.xl,
        horizontal: AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32, color: scheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: text.titleMedium, textAlign: TextAlign.center),
          if (description != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              description!,
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppSpacing.lg),
            action!,
          ],
        ],
      ),
    );
  }
}

class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    this.height = 16,
    this.width,
    this.radius = 8,
  });

  final double height;
  final double? width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.gutter),
      children: const [
        SkeletonBlock(height: 22, width: 150),
        SizedBox(height: AppSpacing.md),
        SkeletonBlock(height: 112, radius: AppTheme.radiusCard),
        SizedBox(height: AppSpacing.md),
        SkeletonBlock(height: 92, radius: AppTheme.radiusCard),
        SizedBox(height: AppSpacing.md),
        SkeletonBlock(height: 148, radius: AppTheme.radiusCard),
      ],
    );
  }
}

class ErrorPane extends StatelessWidget {
  const ErrorPane({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = 'Gagal memuat data',
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SoftCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_rounded,
                  size: 36,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(title, style: text.titleMedium, textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onRetry,
                    child: const Text('Coba lagi'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
