import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/net/api_client.dart';
import '../../../core/theme/tokens.dart';
import '../../../data/repositories.dart';
import '../../../l10n_ext.dart';
import '../../../models/inventory.dart';
import '../../../models/perm.dart';
import '../../../widgets/common.dart';
import '../../../widgets/sheet.dart';
import '../../auth/access.dart';
import 'camera_search_pane.dart';
import 'find_product_sheet.dart';

/// How the camera was left: with a product, or for the barcode — and then
/// maybe with a picture it could not name, for [offerView] once the barcode
/// has.
typedef CameraExit = ({BarcodeLookup? product, Uint8List? unnamed});

/// The Barcode | Camera switch of every barcode scanner that looks for a
/// product. Nothing at all where the store does not have camera search.
class CameraModeSwitch extends ConsumerWidget {
  const CameraModeSwitch({
    super.key,
    required this.onCamera,
    this.padding = EdgeInsets.zero,
  });

  final VoidCallback onCamera;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(cameraSearchReadyProvider).value != true) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: padding,
      child: SegmentedSwitch(
        labels: [context.l.scanModeBarcode, context.l.scanModeCamera],
        selected: 0,
        onSelect: (i) {
          if (i == 1) onCamera();
        },
      ),
    );
  }
}

/// Switches a barcode scanner over to the camera, and back when it is left.
///
/// The phone has one camera and two packages that want it, so [scanner] stops
/// before this opens and starts again only once it has been let go.
///
/// With [onProduct] the camera stays open for the next product, and says what
/// that answered. Without, the first product closes it and is the answer; the
/// scanner then stays off, as its screen has what it was opened for.
///
/// [live] shows what the camera names on a sheet over it — photos, price,
/// discount, stock by branch — and goes on looking once it is pulled down. The
/// product goes to [onProduct], or closes the camera, only with the sheet's
/// button, [actionLabel].
Future<CameraExit?> openCameraSearch(
  BuildContext context,
  MobileScannerController scanner, {
  Future<String?> Function(BarcodeLookup product)? onProduct,
  bool live = true,
  String? actionLabel,
}) async {
  // A scanner still starting ignores a stop, and would start after it.
  while (context.mounted && scanner.value.isStarting) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  // Not running: a second tap on the switch got here first.
  if (!context.mounted ||
      (!scanner.value.isRunning && scanner.value.error == null)) {
    return null;
  }

  await scanner.stop();

  if (context.mounted) await _showTipsOnce(context);
  if (!context.mounted) return null;

  final exit = await Navigator.of(context).push<CameraExit>(
    // No slide: it reads as the same screen in its other mode.
    PageRouteBuilder(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => CameraSearchScreen(
        onProduct: onProduct,
        live: live,
        actionLabel: actionLabel,
      ),
    ),
  );

  if (context.mounted && exit?.product == null) await scanner.start();

  return exit;
}

const _kTipsSeen = 'komero_camera_tips_seen';

Future<void> _showTipsOnce(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();

  if (!context.mounted || prefs.getBool(_kTipsSeen) == true) return;

  await showKomeroSheet<void>(
    context,
    title: context.l.cameraTipsTitle,
    builder: (context) => Text(
      context.l.cameraTips,
      style: TextStyle(
        fontSize: 16,
        height: 1.5,
        color: context.c.textSecondary,
      ),
    ),
    actions: [
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l.continueLabel),
        ),
      ),
    ],
  );
  await prefs.setBool(_kTipsSeen, true);
}

/// Offers to teach the camera the side of [found] it did not know: the picture
/// becomes a stock photo, after the operator has seen it and agreed.
Future<void> offerView(
  BuildContext context,
  WidgetRef ref,
  BarcodeLookup found,
  Uint8List picture,
) async {
  if (!ref.allowedNow(Perm.productsPhotos)) return;

  final l = context.l;
  final messenger = ScaffoldMessenger.of(context);
  final photos = ref.read(stockPhotoRepositoryProvider);

  final agreed = await showKomeroSheet<bool>(
    context,
    title: l.saveView,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(picture, width: 200, height: 200),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l.saveViewHint(found.name),
          style: TextStyle(
            fontSize: 15,
            height: 1.45,
            color: context.c.textSecondary,
          ),
        ),
      ],
    ),
    actions: [
      Builder(
        builder: (context) => FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(l.saveView),
        ),
      ),
      Builder(
        builder: (context) => OutlinedButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.cancel),
        ),
      ),
    ],
  );

  if (agreed != true) return;

  try {
    await photos.upload(
      productId: found.productId,
      files: [RecognitionRepository.cameraJpeg(picture)],
    );
    messenger.showSnackBar(SnackBar(content: Text(l.photoAdded)));
  } on ApiException catch (e) {
    // "It already has 10" and "not your category" are worth reading.
    messenger.showSnackBar(
      SnackBar(content: Text(e.status == 0 ? l.noConnection : e.message)),
    );
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l.somethingWentWrong)));
  }
}

/// Every scanner's Camera mode. Open it with [openCameraSearch].
///
/// Theme exception, as in the scanner: the bar over the camera is fixed black
/// and white; the controls under it are themed.
class CameraSearchScreen extends ConsumerStatefulWidget {
  const CameraSearchScreen({
    super.key,
    this.onProduct,
    this.live = false,
    this.actionLabel,
  });

  final Future<String?> Function(BarcodeLookup product)? onProduct;
  final bool live;
  final String? actionLabel;

  @override
  ConsumerState<CameraSearchScreen> createState() => _CameraSearchScreenState();
}

class _CameraSearchScreenState extends ConsumerState<CameraSearchScreen> {
  final _pane = GlobalKey<CameraSearchPaneState>();
  bool _several = false;
  bool _leaving = false;

  /// Closes only once the camera is free for whoever is behind this.
  Future<void> _leave({BarcodeLookup? product, Uint8List? unnamed}) async {
    if (_leaving) return;

    _leaving = true;
    await _pane.currentState?.release();

    if (mounted) {
      Navigator.of(context).pop((product: product, unnamed: unnamed));
    }
  }

  /// The pane has let go of the camera before it calls this.
  Future<void> _open(BarcodeLookup product, {Uint8List? unnamed}) async {
    final said = await widget.onProduct?.call(product);

    if (!mounted) return;

    if (said != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(said)));
    }

    if (unnamed != null) await offerView(context, ref, product, unnamed);
    if (widget.onProduct == null && mounted) await _leave(product: product);
  }

  Future<void> _searchByName(Uint8List? unnamed) async {
    final found = await findProductSheet(context);

    if (found != null && mounted) await _open(found, unnamed: unnamed);
  }

  void _refused(ApiException reason) {
    // A store that has it off needs no explaining, and a lost session has the
    // sign-in screen.
    if (reason.status == 403 && reason.errorCode != 'visual_search_off') {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(reason.message)));
    }

    // Asked again, so the switch behind this goes away.
    ref.invalidate(cameraSearchReadyProvider);
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // The keyboard belongs to the sheets on top.
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          shape: const Border(),
          title: Text(l.scanModeCamera),
          actions: [
            IconButton(
              onPressed: () => _pane.currentState?.toggleTorch(),
              icon: const Icon(LucideIcons.flashlight),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: CameraSearchPane(
                key: _pane,
                several: _several,
                live: widget.live,
                actionLabel: widget.actionLabel,
                onOpen: _open,
                onBarcode: (unnamed) => _leave(unnamed: unnamed),
                onSearch: _searchByName,
                onClosed: _refused,
              ),
            ),
            Container(
              color: context.c.card,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: SafeArea(
                top: false,
                child: Column(
                  children: [
                    SegmentedSwitch(
                      labels: [l.scanModeBarcode, l.scanModeCamera],
                      selected: 1,
                      onSelect: (i) {
                        if (i == 0) _leave();
                      },
                    ),
                    const SizedBox(height: 10),
                    SegmentedSwitch(
                      labels: [l.scanOneProduct, l.scanSeveralProducts],
                      selected: _several ? 1 : 0,
                      onSelect: (i) => setState(() => _several = i == 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
