import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' show MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/tokens.dart';
import '../../data/repositories.dart';
import '../../l10n_ext.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';

/// The store's media library, a page at a time.
///
/// Same `Image/assets` endpoint the web admin's Media page reads, and the
/// same upload every product photo already goes through — so a picture taken
/// in a shop lands in the library the designer picks from at a desk.
class MediaController extends AsyncNotifier<List<MediaAsset>> {
  int _page = 1;
  bool _hasMore = false;
  bool _loadingMore = false;

  MediaPage? _lastPage;

  bool get hasMore => _hasMore;

  /// The quota line, from whichever page came back last.
  MediaPage? get quota => _lastPage;

  @override
  Future<List<MediaAsset>> build() async {
    _page = 1;

    final page = await ref.watch(mediaRepositoryProvider).assets();

    _lastPage = page;
    _hasMore = page.hasMore;

    return page.items;
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;

    _loadingMore = true;

    try {
      final page = await ref
          .read(mediaRepositoryProvider)
          .assets(page: _page + 1);

      _page++;
      _lastPage = page;
      _hasMore = page.hasMore;

      final shown = state.value ?? const <MediaAsset>[];
      final seen = {for (final a in shown) a.id};

      state = AsyncData([
        ...shown,
        for (final a in page.items)
          if (seen.add(a.id)) a,
      ]);
    } catch (_) {
      // Keep what is on screen; pull to refresh is the retry.
    } finally {
      _loadingMore = false;
    }
  }

  /// Drops the row locally so the grid closes the gap at once; the next
  /// refresh is what confirms it.
  void forget(String id) {
    final shown = state.value;

    if (shown == null) return;

    state = AsyncData([
      for (final a in shown)
        if (a.id != id) a,
    ]);
  }
}

final mediaProvider = AsyncNotifierProvider<MediaController, List<MediaAsset>>(
  MediaController.new,
);

class MediaScreen extends ConsumerStatefulWidget {
  const MediaScreen({super.key});

  @override
  ConsumerState<MediaScreen> createState() => _MediaScreenState();
}

class _MediaScreenState extends ConsumerState<MediaScreen> {
  bool _uploading = false;

  Future<void> _upload({required bool fromCamera}) async {
    final picker = ImagePicker();

    final picked = fromCamera
        ? [
            ?await picker.pickImage(
              source: ImageSource.camera,
              maxWidth: 2000,
              imageQuality: 85,
            ),
          ]
        // Same ceiling as a product photo: the storefront never shows one
        // larger, and the upload is usually on mobile data.
        : await picker.pickMultiImage(maxWidth: 2000, imageQuality: 85);

    if (picked.isEmpty || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final l = context.l;
    final media = ref.read(mediaRepositoryProvider);

    setState(() => _uploading = true);

    try {
      for (final file in picked) {
        await media.upload(
          await MultipartFile.fromFile(file.path, filename: file.name),
        );
      }

      ref.invalidate(mediaProvider);
      messenger.showSnackBar(
        SnackBar(content: Text(l.uploaded(picked.length))),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _open(MediaAsset asset) async {
    final l = context.l;
    final messenger = ScaffoldMessenger.of(context);

    final action = await showKomeroSheet<String>(
      context,
      title: asset.fileName.isEmpty ? l.media : asset.fileName,
      subtitle:
          '${formatBytes(asset.sizeBytes)}'
          '${asset.folder.isEmpty ? '' : ' · ${asset.folder}'}',
      builder: (context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 1,
          child: _Thumb(asset: asset, fit: BoxFit.contain),
        ),
      ),
      actions: [
        Builder(
          builder: (context) => FilledButton.icon(
            onPressed: () => Navigator.of(context).pop('copy'),
            icon: const Icon(LucideIcons.link, size: 18),
            label: Text(l.copyLink),
          ),
        ),
        if (ref.allowedNow(Perm.mediaDelete))
        Builder(
          builder: (context) => OutlinedButton.icon(
            onPressed: () => Navigator.of(context).pop('delete'),
            icon: const Icon(LucideIcons.trash, size: 18),
            label: Text(l.delete),
          ),
        ),
      ],
    );

    if (action == null || !mounted) return;

    if (action == 'copy') {
      await Clipboard.setData(
        ClipboardData(text: absoluteImageUrl(asset.url) ?? asset.url),
      );
      messenger.showSnackBar(SnackBar(content: Text(l.copied)));

      return;
    }

    if (!mounted) return;

    final confirmed = await confirmSheet(
      context,
      title: l.deleteItem(asset.fileName),
      message: l.deleteMediaWarning,
      confirmLabel: l.delete,
      destructive: true,
    );

    if (!confirmed) return;

    try {
      await ref.read(mediaRepositoryProvider).deleteAsset(asset.id);
      ref.read(mediaProvider.notifier).forget(asset.id);
      messenger.showSnackBar(SnackBar(content: Text(l.deleted)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final c = context.c;
    final assets = ref.watch(mediaProvider);
    final quota = ref.read(mediaProvider.notifier).quota;

    return AppScaffold(
      title: l.media,
      actions: [
        if (ref.allowed(Perm.mediaUpload)) ...[
        IconButton(
          tooltip: l.takePhoto,
          onPressed: _uploading ? null : () => _upload(fromCamera: true),
          icon: const Icon(LucideIcons.camera),
        ),
        IconButton(
          tooltip: l.upload,
          onPressed: _uploading ? null : () => _upload(fromCamera: false),
          icon: _uploading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(LucideIcons.image_plus),
        ),
        ],
        const SizedBox(width: 4),
      ],
      body: Column(
        children: [
          if (quota != null) _QuotaBar(page: quota),
          Expanded(
            child: PullRefresh(
              onRefresh: () async {
                ref.invalidate(mediaProvider);
                await ref.read(mediaProvider.future);
              },
              child: AsyncView(
                value: assets,
                onRetry: () => ref.invalidate(mediaProvider),
                data: (list) {
                  if (list.isEmpty) {
                    return EmptyState(
                      message: l.noResults,
                      icon: LucideIcons.images,
                      action: !ref.allowed(Perm.mediaUpload)
                          ? null
                          : FilledButton.icon(
                        onPressed: () => _upload(fromCamera: false),
                        icon: const Icon(LucideIcons.plus, size: 18),
                        label: Text(l.upload),
                      ),
                    );
                  }

                  final more = ref.read(mediaProvider.notifier).hasMore;

                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                        ),
                    itemCount: list.length + (more ? 3 : 0),
                    itemBuilder: (_, i) {
                      if (i >= list.length) {
                        // Building a tail tile is the signal to fetch, the
                        // same rule the product and order lists page by.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) {
                            ref.read(mediaProvider.notifier).loadMore();
                          }
                        });

                        return DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.surfaceHover,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        );
                      }

                      final asset = list[i];

                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => _open(asset),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: _Thumb(asset: asset),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.asset, this.fit = BoxFit.cover});

  final MediaAsset asset;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final url = absoluteImageUrl(asset.url);

    // A library can hold a PDF or a font as easily as a photo; those get the
    // glyph rather than a broken image box.
    if (!asset.isImage || url == null) {
      return Container(
        color: c.surfaceHover,
        alignment: Alignment.center,
        child: Icon(LucideIcons.file, color: c.textMuted),
      );
    }

    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: Duration.zero,
      // Decoded at the size it is drawn, like every other thumbnail in the
      // app: a library of 2000px photos in a grid of 120dp tiles was holding
      // the full bitmap of each one.
      memCacheWidth:
          (MediaQuery.sizeOf(context).width *
                  MediaQuery.devicePixelRatioOf(context) /
                  2)
              .round(),
      placeholder: (_, _) => Container(color: c.surfaceHover),
      errorWidget: (_, _, _) => Container(
        color: c.surfaceHover,
        alignment: Alignment.center,
        child: Icon(LucideIcons.image_off, color: c.textMuted),
      ),
    );
  }
}

/// How full the library is. The store has a hard ceiling on both the number
/// of files and their total size, and running into one mid-upload with no
/// warning is how an operator learns it exists.
class _QuotaBar extends StatelessWidget {
  const _QuotaBar({required this.page});

  final MediaPage page;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final bySize = page.maxTotalSizeBytes > 0
        ? page.totalSizeBytes / page.maxTotalSizeBytes
        : 0.0;
    final byCount = page.maxCount > 0 ? page.totalCount / page.maxCount : 0.0;
    final used = (bySize > byCount ? bySize : byCount).clamp(0.0, 1.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l.mediaFilesCount(page.totalCount),
                  style: TextStyle(fontSize: 13, color: c.textSecondary),
                ),
              ),
              Text(
                page.maxTotalSizeBytes > 0
                    ? '${formatBytes(page.totalSizeBytes)} / '
                          '${formatBytes(page.maxTotalSizeBytes)}'
                    : formatBytes(page.totalSizeBytes),
                style: TextStyle(fontSize: 13, color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: used,
              minHeight: 4,
              backgroundColor: c.surfaceHover,
              color: used > 0.9 ? c.error : c.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bytes as a person reads them — same steps as the web admin's media page.
String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';

  const units = ['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var unit = 0;

  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }

  return '${value < 10 && unit > 0 ? value.toStringAsFixed(1) : value.round()}'
      ' ${units[unit]}';
}
