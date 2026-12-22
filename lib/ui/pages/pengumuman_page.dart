import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../data/models.dart';
import '../../providers.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/soft_card.dart';

class PengumumanPage extends StatelessWidget {
  const PengumumanPage({
    super.key,
    this.state,
    this.onOpen,
    this.onMarkAllRead,
    this.onRefresh,
    this.onOpenSettings,
  });

  final BerandaState? state;
  final void Function(int id)? onOpen;
  final VoidCallback? onMarkAllRead;
  final Future<void> Function()? onRefresh;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final current = state;
    if (current == null) {
      return ErrorPane(
        message: 'Pengumuman belum dimuat. Coba lagi sebentar.',
        onRetry: () => onRefresh?.call(),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;
    final items = [...current.announcements]
      ..sort((a, b) => b.id.compareTo(a.id));
    final unread =
        items.where((item) => !current.readIds.contains(item.id)).length;

    return RefreshIndicator(
      onRefresh: () async => await onRefresh?.call(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.sm,
              AppSpacing.gutter,
              AppSpacing.md,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Pengumuman', style: text.headlineSmall),
                              Text(
                                unread > 0
                                    ? '$unread belum dibaca dari ${items.length} pengumuman'
                                    : items.isEmpty
                                        ? 'Belum ada pengumuman'
                                        : 'Semua sudah dibaca (${items.length})',
                                style: text.bodySmall?.copyWith(
                                  color: unread > 0
                                      ? s.warning
                                      : scheme.onSurfaceVariant,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (unread > 0 && onMarkAllRead != null)
                          IconButton(
                            onPressed: onMarkAllRead,
                            tooltip: 'Tandai semua sudah dibaca',
                            icon: const Icon(Icons.done_all_rounded),
                          ),
                        UserAvatar(
                          name: current.profile.name,
                          photoUrl: current.profile.photoUrl,
                          size: 38,
                          onTap: onOpenSettings,
                          tooltip: 'Akun & pengaturan',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (items.isEmpty)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.gutter),
              sliver: SliverToBoxAdapter(
                child: SoftCard(
                  child: EmptyState(
                    title: 'Belum ada pengumuman',
                    description:
                        'Pengumuman resmi dari MagangHub akan muncul di sini.',
                    icon: Icons.campaign_outlined,
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gutter,
                0,
                AppSpacing.gutter,
                AppSpacing.xxl,
              ),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isUnread = !current.readIds.contains(item.id);
                  return _AnnouncementCard(
                    item: item,
                    unread: isUnread,
                    onTap: onOpen == null ? null : () => onOpen!(item.id),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.item,
    required this.unread,
    this.onTap,
  });

  final Announcement item;
  final bool unread;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;

    return SoftCard(
      onTap: onTap,
      borderColor: unread ? scheme.primary.withValues(alpha: 0.45) : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: unread ? scheme.primary : scheme.outline,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleMedium?.copyWith(
                    fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      formatDate(item.createdAt),
                      style: text.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (unread) ...[
                      const SizedBox(width: 8),
                      StatusChip(
                        label: 'Baru',
                        color: s.info,
                        background: s.infoTint,
                        borderColor: s.infoBorder,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: scheme.onSurfaceVariant,
          ),
        ],
      ),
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
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.gutter,
              AppSpacing.sm,
              AppSpacing.gutter,
              AppSpacing.xxl,
            ),
            children: [
              Text(item.title, style: text.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                formatDate(item.createdAt),
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SoftCard(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                radius: AppTheme.radiusCard,
                child: SelectableText(
                  item.content.trim().isEmpty
                      ? 'Tidak ada isi tambahan pada pengumuman ini.'
                      : item.content.trim(),
                  style: text.bodyLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
