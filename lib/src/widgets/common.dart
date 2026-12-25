import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/net/api_client.dart';
import '../core/theme/tokens.dart';
import '../l10n_ext.dart';
import '../models/order.dart';
import 'skeleton.dart';

/// Section heading above a group of cards.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      // A Wrap rather than a Row: the trailing slot carries a hint, and a
      // Georgian one ("დააჭირე პარამეტრებისთვის · დაიჭირე გადასატანად") is most
      // of a phone's width on its own. In a Row it took its full intrinsic
      // width and squeezed the title into two broken lines while still running
      // off the right edge. Here it simply drops onto its own line when the two
      // will not share one, and wraps instead of overflowing if it is long
      // enough to need to.
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 4,
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              color: context.c.textSecondary,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// The card surface used everywhere — one border radius, one border colour.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    final body = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: child,
    );

    if (onTap == null) return body;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: body,
    );
  }
}

/// Order status as a coloured dot plus a label.
///
/// Flat on purpose: no pill background, no border, no radius — the Komero
/// design system is a flat system, and a bordered capsule around every row's
/// status competed with the row itself. The colour carries the meaning and the
/// dot keeps it readable for anyone who cannot separate the hues.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    final color = switch (status) {
      OrderStatus.pending => c.warning,
      OrderStatus.paid => c.success,
      OrderStatus.processing => c.info,
      OrderStatus.shipped => c.primary,
      OrderStatus.delivered => c.success,
      OrderStatus.cancelled => c.error,
      OrderStatus.refunded => c.textMuted,
    };

    return StatusDot(label: context.l.orderStatusLabel(status), color: color);
  }
}

/// A coloured dot and its label — the shape every status in the app reads as.
/// [StatusBadge] is the order-specific wrapper; anything else passes its own
/// label and tone.
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// A segmented-control label that shrinks instead of wrapping.
///
/// Material gives each segment an equal share of the row and lets the label
/// wrap inside it, which clips the second line against the segment's height.
/// Georgian hits that first — its words run about half again as long as the
/// English they are translated from — but a long enough English label does the
/// same, so every segment in the app uses this rather than a bare Text.
class SegmentLabel extends StatelessWidget {
  const SegmentLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, softWrap: false),
    );
  }
}

/// Product/order thumbnail. Image paths from the API may be relative.
class EntityThumb extends StatelessWidget {
  const EntityThumb({super.key, this.path, this.size = 48, this.icon});

  final String? path;
  final double size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final url = absoluteImageUrl(path);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: size,
        height: size,
        color: c.surfaceHover,
        child: url == null
            ? Icon(
                icon ?? Icons.inventory_2_outlined,
                size: size * 0.45,
                color: c.textMuted,
              )
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                // A catalog photo is a couple of thousand pixels wide; drawn
                // at 40dp it was costing ~16 MB of decoded image per row for
                // 160x160 of screen. Decoding at the drawn size is what keeps
                // a long list scrolling at frame rate.
                memCacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                errorWidget: (_, _, _) => Icon(
                  icon ?? Icons.broken_image_outlined,
                  size: size * 0.45,
                  color: c.textMuted,
                ),
                placeholder: (_, _) => const SizedBox.shrink(),
              ),
      ),
    );
  }
}

/// Resolves whatever the API put in `imagePath` into a URL the phone can load.
///
/// The catalog stores absolute URLs on `img.komero.ge`, but it stores them as
/// **http://**. Android blocks cleartext traffic by default (API 28+), so those
/// loads fail silently and every product shows the placeholder icon. The host
/// serves the same bytes over TLS and 301s http → https anyway, so the scheme
/// is upgraded here rather than by opening a cleartext hole in the manifest.
///
/// Relative paths (`/assets/...`) are resolved against the API base, matching
/// `resolveImageUrl` in commerce/lib/utils.ts.
String? absoluteImageUrl(String? path) {
  final raw = path?.trim();

  if (raw == null || raw.isEmpty) return null;

  if (raw.startsWith('https://')) return raw;

  if (raw.startsWith('http://')) {
    return 'https://${raw.substring('http://'.length)}';
  }

  final base = kApiBaseUrl.endsWith('/') ? kApiBaseUrl : '$kApiBaseUrl/';

  return '$base${raw.startsWith('/') ? raw.substring(1) : raw}';
}

/// Centred empty state.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message, this.icon, this.action});

  final String message;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon ?? Icons.inbox_outlined, size: 44, color: c.textDisabled),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textMuted, fontSize: 14),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// Error state that knows the difference between "no signal", "no
/// permission", "wrong store" and a plain failure — those need different
/// words, and they need different pictures.
///
/// One red exclamation mark for every failure told the operator only that
/// something is wrong, in the loudest way available. A dropped signal in a
/// cellar is not an alarm, it is a fact about the cellar, and the icon says
/// so: the picture names the cause, and only a real fault is painted in the
/// error colour.
///
/// Every screen in the app renders its failures through this widget, so the
/// mapping lives here once.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  /// What went wrong, as a picture, a tint and a sentence.
  ///
  /// `status == 0` is this client's own "the request never reached anyone" —
  /// no signal, not a server fault, so it is neither red nor worded as one.
  static ({IconData icon, _Tone tone, String Function(L) message}) _kindOf(
    Object error,
  ) {
    if (error is! ApiException) {
      return (
        icon: Icons.error_outline_rounded,
        tone: _Tone.error,
        message: (l) => l.somethingWentWrong,
      );
    }

    if (error.status == 0) {
      return (
        icon: Icons.wifi_off_rounded,
        tone: _Tone.muted,
        message: (l) => l.noConnection,
      );
    }

    if (error.isAuth) {
      return (
        icon: Icons.lock_outline_rounded,
        tone: _Tone.warning,
        message: (l) => l.sessionExpired,
      );
    }

    if (error.isForbidden) {
      return (
        icon: Icons.no_accounts_outlined,
        tone: _Tone.warning,
        message: (l) => l.permissionDenied,
      );
    }

    if (error.isTenantUnresolved) {
      return (
        icon: Icons.storefront_outlined,
        tone: _Tone.warning,
        message: (l) => l.storeNotFound,
      );
    }

    if (error.status == 404) {
      return (
        icon: Icons.search_off_rounded,
        tone: _Tone.muted,
        message: (l) => error.message,
      );
    }

    if (error.status >= 500) {
      return (
        icon: Icons.cloud_off_rounded,
        tone: _Tone.muted,
        message: (l) => l.serverProblem,
      );
    }

    return (
      icon: Icons.error_outline_rounded,
      tone: _Tone.error,
      message: (l) => error.message,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;
    final kind = _kindOf(error);
    final tint = switch (kind.tone) {
      _Tone.error => c.error,
      _Tone.warning => c.warning,
      _Tone.muted => c.textMuted,
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // The icon sits on its own tinted disc rather than floating as a
            // bare glyph: at 44dp a lone outline reads as a warning sign, and
            // most of these are not warnings.
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(kind.icon, size: 34, color: tint),
            ),
            const SizedBox(height: 16),
            Text(
              kind.message(l),
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 14, height: 1.4),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(l.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// How loudly a failure is painted. Most are not the error colour.
enum _Tone { error, warning, muted }

/// Renders an AsyncValue with the three states handled once, instead of in
/// every screen.
class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.loading,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    // Riverpod retries a failed load on its own, and while it does the value
    // is "loading, with the last error attached" — which `when` draws as the
    // error. That flashed an error on a cold start that then fixed itself
    // with nobody touching Try again. Until the retries give up, it is still
    // loading.
    if (value.retrying && !value.hasValue) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: KeyedSubtree(
          key: const ValueKey('loading'),
          child: loading ?? const SkeletonList(hasThumb: true),
        ),
      );
    }

    final child = value.when(
      // Keep the rows on screen while a refetch runs — a filter change or a
      // keystroke in a search box is a reload, and replacing the whole list
      // with a spinner for it makes the screen flash on every change.
      skipLoadingOnReload: true,
      data: (d) => KeyedSubtree(key: const ValueKey('data'), child: data(d)),
      // Bones, not a spinner: the rows arrive where they were already drawn,
      // so nothing jumps when the data lands. Screens whose content is not a
      // list pass their own.
      loading: () => KeyedSubtree(
        key: const ValueKey('loading'),
        child: loading ?? const SkeletonList(hasThumb: true),
      ),
      error: (e, _) => KeyedSubtree(
        key: const ValueKey('error'),
        child: ErrorState(error: e, onRetry: onRetry),
      ),
    );

    // The bones dissolve into the rows rather than being cut away. Keyed by
    // state, not by content, so a list that merely gains rows is not
    // cross-faded against itself while the operator is reading it.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: child,
    );
  }
}

/// Money formatting. The backend returns GEL for Georgian tenants but carries
/// the currency on the order, so callers pass it where they have it.
String money(num value, {String currency = 'GEL', String? locale}) {
  final symbol = switch (currency.toUpperCase()) {
    'GEL' => '₾',
    'USD' => '\$',
    'EUR' => '€',
    'RUB' => '₽',
    _ => '$currency ',
  };

  return NumberFormat.currency(
    locale: locale,
    symbol: symbol,
    decimalDigits: value % 1 == 0 ? 0 : 2,
  ).format(value);
}

String compactNumber(num value, {String? locale}) =>
    NumberFormat.compact(locale: locale).format(value);

String shortDate(DateTime? value, {String? locale}) => value == null
    ? '—'
    : DateFormat.MMMd(locale).add_Hm().format(value.toLocal());

/// The disclosure arrow in front of a tree row. A leaf gets the same slot
/// with nothing in it, so labels at one level all start on the same line.
class TreeTwisty extends StatelessWidget {
  const TreeTwisty({
    super.key,
    required this.hasChildren,
    required this.isExpanded,
    this.onToggle,
  });

  final bool hasChildren;
  final bool isExpanded;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    if (!hasChildren) return const SizedBox(width: 28);

    return SizedBox(
      width: 28,
      height: 28,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedRotation(
          turns: isExpanded ? 0.25 : 0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: c.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// A card of actions, hairline-separated — the thing to reach for when a
/// screen ends in more than two of them.
///
/// A column of full-width buttons is right for one decision and wrong for
/// five: at five they are the same size, the same weight and the same shape,
/// so the one an operator wants is found by reading rather than by looking,
/// and the page grows a 300px ladder of blue. Rows carry the same taps in a
/// third of the height, with the icon doing the finding.
///
/// This is the action flavour of the grouped row the settings list uses: same
/// geometry, same tinted tile, no value column and no chevron — these do
/// something rather than lead somewhere.
class ActionGroup extends StatelessWidget {
  const ActionGroup({super.key, required this.children, this.busy = false});

  final List<Widget> children;

  /// Shows a hairline progress bar across the top of the card and expects the
  /// rows to have been passed `onTap: null`. One indicator for the group, not
  /// a spinner per row and not a dialog over the page.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 2,
            child: busy
                ? LinearProgressIndicator(
                    minHeight: 2,
                    backgroundColor: c.surface,
                  )
                : null,
          ),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, color: c.border, indent: 54),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One action inside an [ActionGroup].
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.note,
    this.destructive = false,
  });

  final IconData icon;
  final String label;

  /// Null disables the row — the group's [ActionGroup.busy] bar says why.
  final VoidCallback? onTap;

  /// A second line for an action whose consequence is not obvious from its
  /// name, such as a refund that moves money versus one that only records it.
  final String? note;

  /// Cancellation and friends: error-tinted tile and label, so the one row
  /// that cannot be undone does not look like the four that can.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onTap != null;
    final tint = destructive ? c.error : c.primary;
    final ink = destructive ? c.error : c.text;

    return InkWell(
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onTap!();
            }
          : null,
      highlightColor: c.surfaceHover,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: tint),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: ink,
                      ),
                    ),
                    if (note != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        note!,
                        style: TextStyle(fontSize: 12, color: c.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An iOS-style segmented control: a sunken track with a raised thumb that
/// slides to the choice.
///
/// Use it wherever a screen had a sideways-scrolling row of pills. A chip
/// row with more labels than fit cuts the last one off at the screen edge,
/// drifts under a thumb, and reads as n separate buttons rather than as one
/// setting with n values — and in Georgian every such row overflows.
///
/// The thumb is the app's card colour, not the brand blue: a row of
/// heavyweight blue pills outshouts the content it is filtering.
class SegmentedSwitch extends StatelessWidget {
  const SegmentedSwitch({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
  });

  final List<String> labels;

  /// -1 for "none of these", which is what a custom range leaves behind.
  final int selected;
  final ValueChanged<int> onSelect;

  static const height = 38.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: c.border),
      ),
      child: Stack(
        children: [
          if (selected >= 0)
            AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              // Alignment runs -1..1 across the track, so n segments land on
              // evenly spaced stops with the first and last flush to the ends.
              alignment: Alignment(
                labels.length == 1 ? 0 : selected / (labels.length - 1) * 2 - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / labels.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: c.overlay.withValues(alpha: 0.10),
                        blurRadius: 5,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Row(
            children: [
              for (final (i, label) in labels.indexed)
                Expanded(
                  child: Semantics(
                    selected: i == selected,
                    button: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i == selected) return;

                        HapticFeedback.selectionClick();
                        onSelect(i);
                      },
                      child: Padding(
                        // Air inside each segment: with none, a scaled-down
                        // Georgian label ran right up against its neighbour
                        // and the three read as one smear of text.
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: i == selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: i == selected ? c.primary : c.textMuted,
                          ),
                          // Scales down rather than ellipsising: a segment
                          // reading "პროდუქტ…" is a segment nobody can use,
                          // and Georgian runs about half again as long as the
                          // English it is translated from.
                            child: SegmentLabel(label),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A product's price, with a discount told apart at a glance: the sale price
/// bigger, bolder and in the error red, its original struck through beside it.
/// Everywhere a product price is printed uses this, so "is it discounted"
/// reads the same on the list, in search and on a scan.
class ProductPriceText extends StatelessWidget {
  const ProductPriceText({
    super.key,
    required this.price,
    this.discountPrice,
    this.fontSize = 12,
    this.color,
  });

  final num price;
  final num? discountPrice;

  /// Size of the plain price; a sale price is drawn 2pt larger.
  final double fontSize;

  /// Plain-price colour, for a muted subtitle line. The sale price ignores it.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tag = context.localeTag;
    final onSale = discountPrice != null && discountPrice! > 0;

    final shown = Text(
      money(onSale ? discountPrice! : price, locale: tag),
      maxLines: 1,
      style: TextStyle(
        fontSize: onSale ? fontSize + 2 : fontSize,
        fontWeight: onSale ? FontWeight.w700 : FontWeight.w600,
        height: 1.2,
        color: onSale ? c.error : (color ?? c.text),
      ),
    );

    // Shrinks to fit rather than ending in dots: a price missing its last
    // digits reads as another price.
    Widget fit(Widget child) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: child,
    );

    if (!onSale) return fit(shown);

    return fit(
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          shown,
          const SizedBox(width: 6),
          Text(
            money(price, locale: tag),
            maxLines: 1,
            style: TextStyle(
              // The old price has to stay readable to be worth printing, so
              // it trails the sale price by a step, not by a whole size.
              fontSize: fontSize - 1,
              fontWeight: FontWeight.w500,
              height: 1.2,
              color: c.textSecondary,
              decoration: TextDecoration.lineThrough,
              decorationColor: c.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// What a photo is resized to before it is uploaded, the same as the web
/// admin: at most this many pixels on the long side (a phone camera frame is
/// 4-8 MB, and the upload is usually on mobile data).
const kPhotoMaxSide = 1920.0;

/// JPEG quality for that resize, landing around half a megabyte.
const kPhotoQuality = 80;

/// A product's pictures as one tappable strip: the web images first, then the
/// staff-only stock photos, each of those badged so an operator can tell a
/// shelf snapshot from what the shop shows.
///
/// Tapping any of them opens [showPhotoViewer] on that picture.
class ProductPhotoStrip extends StatelessWidget {
  const ProductPhotoStrip({
    super.key,
    this.shopImages = const [],
    this.stockPhotos = const [],
    this.shownAbove,
    this.size = 56,
  });

  final List<String> shopImages;
  final List<String> stockPhotos;

  /// A picture already on screen: not drawn again, but first in the viewer.
  final String? shownAbove;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final all = [...shopImages, ...stockPhotos];

    if (all.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: size,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: all.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, n) => GestureDetector(
          onTap: () => showPhotoViewer(
            context,
            [?shownAbove, ...all],
            initialIndex: shownAbove == null ? n : n + 1,
          ),
          child: Stack(
            children: [
              EntityThumb(path: all[n], size: size),
              if (n >= shopImages.length)
                Positioned(
                  left: 3,
                  right: 3,
                  bottom: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: c.overlay.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        context.l.stockPhotoBadge,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: c.onOverlay,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A picture at full size: swipe between them, pinch to zoom, tap to close.
///
/// Theme exception: the viewer is black in both themes. It is a photograph on
/// screen, not an app surface, and the picture is what the operator came to
/// look at.
Future<void> showPhotoViewer(
  BuildContext context,
  List<String> paths, {
  int initialIndex = 0,
}) {
  final urls = [for (final p in paths) ?absoluteImageUrl(p)];

  if (urls.isEmpty) return Future.value();

  return Navigator.of(context).push<void>(
    PageRouteBuilder(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (_, _, _) =>
          _PhotoViewer(urls: urls, initialIndex: initialIndex.clamp(0, urls.length - 1)),
    ),
  );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.urls, required this.initialIndex});

  final List<String> urls;
  final int initialIndex;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: PageView.builder(
              controller: _pages,
              itemCount: widget.urls.length,
              onPageChanged: (n) => setState(() => _index = n),
              itemBuilder: (_, n) => InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: CachedNetworkImage(
                    imageUrl: widget.urls[n],
                    fit: BoxFit.contain,
                    errorWidget: (_, _, _) => const Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white54,
                      size: 48,
                    ),
                    placeholder: (_, _) => const CircularProgressIndicator(
                      color: Colors.white54,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
                if (widget.urls.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Text(
                      '${_index + 1} / ${widget.urls.length}',
                      style: const TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
