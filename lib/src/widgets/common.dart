import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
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
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: context.c.textSecondary,
              ),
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

/// Error state that knows the difference between "no permission", "wrong
/// store" and a plain failure, because those need different words.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final message = switch (error) {
      ApiException e when e.isForbidden => l.permissionDenied,
      ApiException e when e.isTenantUnresolved => l.storeNotFound,
      ApiException e => e.message,
      _ => l.somethingWentWrong,
    };

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 44, color: c.error),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textSecondary, fontSize: 14),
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
