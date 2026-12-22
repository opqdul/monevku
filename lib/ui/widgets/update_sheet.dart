import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../sync/native_bridge.dart';
import '../../update/app_updater.dart';
import '../theme/app_colors.dart';
import 'app_widgets.dart';
import 'soft_card.dart';

/// Menampilkan lembaran pembaruan dalam aplikasi bergaya Morphe: catatan rilis,
/// unduh APK sesuai arsitektur perangkat dengan progres, dan pasang langsung.
Future<void> showAppUpdateSheet(
  BuildContext context, {
  required AppRelease release,
  required String currentVersion,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => _AppUpdateSheetBody(
      release: release,
      currentVersion: currentVersion,
    ),
  );
}

class _AppUpdateSheetBody extends StatefulWidget {
  const _AppUpdateSheetBody({
    required this.release,
    required this.currentVersion,
  });

  final AppRelease release;
  final String currentVersion;

  @override
  State<_AppUpdateSheetBody> createState() => _AppUpdateSheetBodyState();
}

class _AppUpdateSheetBodyState extends State<_AppUpdateSheetBody> {
  bool _downloading = false;
  double? _progress;
  String? _statusLine;
  String? _error;
  CancelToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<void> _downloadAndInstall() async {
    final canInstall = await NativeBridge.canRequestPackageInstalls();
    if (!mounted) return;
    if (!canInstall) {
      setState(() {
        _error =
            'Izinkan "Pasang aplikasi yang tidak dikenal" untuk MonevKu di Pengaturan Android, lalu ketuk Unduh & Pasang lagi.';
      });
      await NativeBridge.openUnknownSourcesSettings();
      return;
    }

    final token = CancelToken();
    setState(() {
      _cancelToken = token;
      _downloading = true;
      _progress = 0;
      _error = null;
      _statusLine = 'Mengunduh ${widget.release.assetName}...';
    });

    try {
      final path = await AppUpdater.instance.downloadApk(
        widget.release,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            if (total > 0) {
              _progress = (received / total).clamp(0.0, 1.0);
              final pct = (_progress! * 100).round();
              _statusLine = 'Mengunduh $pct%';
            } else {
              _progress = null;
              _statusLine = 'Mengunduh...';
            }
          });
        },
      );
      if (!mounted) return;
      setState(() => _statusLine = 'Membuka pemasang Android...');
      final launched = await NativeBridge.installApk(path);
      if (!mounted) return;
      if (launched) {
        Navigator.of(context).pop();
      } else {
        setState(() {
          _downloading = false;
          _error = 'Tidak bisa membuka pemasang APK. Coba unduh dari halaman rilis GitHub.';
        });
      }
    } on DioException catch (err) {
      if (CancelToken.isCancel(err)) return;
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Unduhan terputus. Periksa koneksi lalu coba lagi.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = 'Gagal menyiapkan berkas pembaruan.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = context.status;
    final release = widget.release;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: StatusChip(
                    label: 'Pembaruan tersedia',
                    icon: Icons.system_update_rounded,
                    color: scheme.onPrimaryContainer,
                    background: scheme.primaryContainer,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'v${widget.currentVersion} → v${release.version}',
                  style: text.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(release.title, style: text.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${release.assetName}${release.sizeLabel.isEmpty ? '' : ' · ${release.sizeLabel}'}',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
            if (release.notes.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: SoftCard(
                  color: scheme.surfaceContainerLow,
                  padding: const EdgeInsets.all(12),
                  child: SingleChildScrollView(
                    child: Text(release.notes, style: text.bodySmall),
                  ),
                ),
              ),
            ],
            if (_downloading) ...[
              const SizedBox(height: AppSpacing.lg),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(value: _progress),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _statusLine ?? 'Mengunduh...',
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.md),
              SoftCard(
                color: s.dangerTint,
                borderColor: s.dangerBorder,
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline_rounded, size: 18, color: s.danger),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _error!,
                        style: text.bodySmall?.copyWith(color: s.danger),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _downloading ? null : _downloadAndInstall,
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(_downloading ? 'Mengunduh...' : 'Unduh & Pasang'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _downloading
                        ? null
                        : () async {
                            await AppUpdater.instance.skipVersion(release.version);
                            if (context.mounted) Navigator.of(context).pop();
                          },
                    child: const Text('Lewati versi'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      _cancelToken?.cancel();
                      Navigator.of(context).pop();
                    },
                    child: Text(_downloading ? 'Batal' : 'Nanti'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: TextButton(
                onPressed: () => launchUrl(
                  Uri.parse(release.htmlUrl),
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text('Lihat catatan rilis di GitHub'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
