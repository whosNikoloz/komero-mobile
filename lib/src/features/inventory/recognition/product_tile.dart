import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../models/inventory.dart';
import '../../../widgets/common.dart';
import '../../../widgets/press.dart';

/// One product to tap: picture, name, code and variant — what tells two
/// look-alikes apart.
class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    required this.onTap,
    this.count = 1,
    this.sure = true,
    this.footer,
  });

  final BarcodeLookup product;
  final VoidCallback onTap;

  /// How many of it are in view.
  final int count;

  /// False draws the name with a question mark.
  final bool sure;

  /// Under the name: the price and stock, where they are wanted.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final details = [
      if (product.sku.isNotEmpty) product.sku,
      ...product.variant,
    ].join('  ·  ');

    return Press(
      child: Material(
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                EntityThumb(
                  path: (product.coverImage ?? '').isNotEmpty
                      ? product.coverImage
                      : product.stockPhotos.firstOrNull,
                  size: 44,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sure ? product.name : '${product.name}?',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: c.text,
                        ),
                      ),
                      if (details.isNotEmpty)
                        Text(
                          details,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.textMuted),
                        ),
                      if (footer case final footer?)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: footer,
                        ),
                    ],
                  ),
                ),
                if (count > 1)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      '×$count',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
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
