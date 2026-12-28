import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_info.dart';
import '../../core/app_lock.dart';
import '../auth/pin_pad.dart';
import '../../core/net/api_client.dart';
import '../../core/notifications.dart';
import '../../core/prefs.dart';
import '../../core/session.dart';
import '../../data/repositories.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../data/branding.dart';
import '../../widgets/app_scaffold.dart';
import '../customers/customers_screen.dart';
import '../store/blog_screen.dart';
import '../store/content_screens.dart';
import '../store/media_screen.dart';
import '../store/promotions_screen.dart';
import '../support/support_screen.dart';
import 'delivery_screen.dart';
import 'integrations_screen.dart';
import 'staff_screen.dart';
import '../../widgets/branding.dart';
import '../shell/app_shell.dart' show navClearanceOf;
import '../../widgets/language_picker.dart';
import '../../widgets/sheet.dart';
import '../dashboard/dashboard_screen.dart' show meProvider;
import '../auth/access.dart';
import '../../models/perm.dart';
import '../../widgets/press.dart';
import '../../widgets/common.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final prefs = ref.watch(prefsProvider);
    final session = ref.watch(sessionProvider);
    final me = ref.watch(meProvider).value;
    final push = ref.watch(pushServiceProvider).value;
    final branding = ref.watch(storeBrandingProvider).value;
    final pushOn = push?.firebaseReady == true;

    return AppScaffold(
      title: l.settings,
      body: ListView(
        // Measured, not assumed: the nav pill, the home indicator under it, and
        // the offline banner when there is one. The byline is the last thing on
        // this page, so anything the clearance misses lands on top of it.
        padding: EdgeInsets.fromLTRB(20, 14, 20, navClearanceOf(context)),
        children: [
          // Who you are and which store you are in, as one card: the store
          // row on top, the operator's details under it. The page opens on
          // identity without spending half the screen on it.
          _Group(
            children: [
              _AccountHeader(
                branding: branding,
                name: branding?.displayName.isNotEmpty == true
                    ? branding!.displayName
                    : (session.domain ?? '—'),
                domain: session.domain ?? '',
                // The same operator account opens every store they run — the
                // token is tenant-agnostic and the store comes from a header.
                // The header is the only thing a switch changes.
                onSwitch: () => showStoreSwitcher(context, ref),
              ),
              _Row(
                label: l.email,
                value: me?.displayName ?? session.email ?? '—',
              ),
              if (me?.tenant != null)
                _Row(
                  label: l.role,
                  trailing: _Badge(
                    me!.tenant!.role == 'Owner' ? l.roleOwner : l.roleMember,
                  ),
                ),
            ],
          ),
          if ([
            Perm.promotionsView,
            Perm.blogView,
            Perm.mediaView,
            Perm.faqsView,
          ].any(ref.allowed)) ...[
          const _GroupGap(),
          _Group(
            children: [
              // The parts of the web admin an operator adds to rather than
              // configures. The catalog itself lives behind the Products
              // title; these have no tab of their own.
              if (ref.allowed(Perm.promotionsView))
              _Row(
                icon: Icons.local_offer_outlined,
                label: l.promotions,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PromotionsScreen()),
                ),
              ),
              if (ref.allowed(Perm.blogView))
              _Row(
                icon: Icons.article_outlined,
                label: l.blog,
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const BlogScreen())),
              ),
              if (ref.allowed(Perm.mediaView))
              _Row(
                icon: Icons.perm_media_outlined,
                label: l.media,
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const MediaScreen())),
              ),
              if (ref.allowed(Perm.faqsView))
              _Row(
                icon: Icons.help_outline_rounded,
                label: l.faqs,
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const FaqsScreen())),
              ),
            ],
          ),
          ],
          if ([
            Perm.customersView,
            Perm.usersView,
            Perm.shippingView,
            Perm.integrationsView,
          ].any(ref.allowed)) ...[
          const _GroupGap(),
          _Group(
            children: [
              // The configuration an operator does change away from the desk:
              // who may sign in, what delivery costs, and whether a provider
              // is still answering.
              if (ref.allowed(Perm.customersView))
              _Row(
                icon: Icons.people_outlined,
                label: l.customers,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const CustomersScreen()),
                ),
              ),
              if (ref.allowed(Perm.usersView))
              _Row(
                icon: Icons.badge_outlined,
                label: l.staff,
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const StaffScreen())),
              ),
              if (ref.allowed(Perm.shippingView))
              _Row(
                icon: Icons.local_shipping_outlined,
                label: l.deliveryZones,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DeliveryScreen()),
                ),
              ),
              if (ref.allowed(Perm.integrationsView))
              _Row(
                icon: Icons.extension_outlined,
                label: l.integrations,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const IntegrationsScreen()),
                ),
              ),
            ],
          ),
          ],
          const _GroupGap(),
          _Group(
            children: [
              // Changed right here, in one tap, with the page turning under
              // the finger: a sheet to pick one of three was a step too many.
              _Row(
                icon: Icons.brightness_6_outlined,
                label: l.appearance,
                chevronSlot: false,
                trailing: _Choice<ThemeMode>(
                  value: prefs.themeMode,
                  onChanged: ref.read(prefsProvider.notifier).setThemeMode,
                  options: [
                    for (final (mode, icon, label) in [
                      (
                        ThemeMode.system,
                        Icons.phone_iphone_outlined,
                        l.themeSystem,
                      ),
                      (
                        ThemeMode.light,
                        Icons.light_mode_outlined,
                        l.themeLight,
                      ),
                      (ThemeMode.dark, Icons.dark_mode_outlined, l.themeDark),
                    ])
                      (mode, label, Icon(icon, size: 20)),
                  ],
                ),
              ),
              _Row(
                icon: Icons.language_rounded,
                label: l.language,
                chevronSlot: false,
                trailing: _Choice<String?>(
                  value: prefs.localeCode,
                  onChanged: ref.read(prefsProvider.notifier).setLocale,
                  options: [
                    (
                      null,
                      l.themeSystem,
                      const Icon(Icons.phone_iphone_outlined, size: 20),
                    ),
                    for (final locale in kSupportedLocales)
                      (
                        locale.languageCode,
                        kLanguageNames[locale.languageCode]!,
                        LanguageFlag(localeCode: locale.languageCode, size: 18),
                      ),
                  ],
                ),
              ),
              _Row(
                icon: pushOn
                    ? Icons.notifications_outlined
                    : Icons.notifications_off_outlined,
                label: l.notifications,
                value: pushOn ? l.notifyNewOrders : l.pushUnavailable,
              ),
              _LockRow(),
            ],
          ),
          const _GroupGap(),
          _Group(
            children: [
              // The way out of the app and to a person. It sits above sign-out
              // rather than in a help menu, because the moment an operator
              // needs it is the moment something is going wrong.
              _Row(
                icon: Icons.support_agent_outlined,
                label: l.supportTitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SupportScreen()),
                ),
              ),
              _Row(
                icon: Icons.info_outline_rounded,
                label: l.appVersion,
                value: ref.watch(appInfoProvider).value?.display ?? '—',
              ),
              _Row(
                icon: Icons.logout_rounded,
                label: l.signOut,
                destructive: true,
                onTap: () async {
                  final confirmed = await confirmSheet(
                    context,
                    title: l.signOutConfirm,
                    confirmLabel: l.signOut,
                    destructive: true,
                  );

                  if (!confirmed) return;

                  await push?.unregisterDevice();
                  await ref.read(sessionProvider.notifier).signOut();
                },
              ),
            ],
          ),
          const SizedBox(height: 28),
          const KomeroByline(),
        ],
      ),
    );
  }
}

/// The store as the top row of the account card: logo, name and domain, with
/// the switcher on the right. Tapping anywhere on it switches too — the
/// store's own name and mark are what an operator checks to see which store
/// they are in, so they are what they will tap to change it.
class _AccountHeader extends StatelessWidget {
  const _AccountHeader({
    required this.branding,
    required this.name,
    required this.domain,
    required this.onSwitch,
  });

  final StoreBranding? branding;
  final String name;
  final String domain;
  final VoidCallback onSwitch;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onSwitch();
      },
      highlightColor: c.surfaceHover,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: c.border),
              ),
              child: StoreLogo(branding: branding, size: 40),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: c.text,
                    ),
                  ),
                  if (domain.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      domain,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: c.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            // A pill, not a bare text button: it reads as the card's one
            // action, in the same tint the row icons use.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.swap_horiz_rounded, size: 15, color: c.primary),
                  const SizedBox(width: 4),
                  Text(
                    context.l.switchStore,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Between two groups. No titles: every row already says what it is, and five
/// headings made a page of a dozen rows three screens long.
class _GroupGap extends StatelessWidget {
  const _GroupGap();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 6),
    child: PartBand(),
  );
}

/// Rows, hairline-separated and inset the way a system settings list separates
/// them.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) Divider(height: 1, thickness: 1, color: context.c.border),
        children[i],
      ],
    ],
  );
}

/// One settings line: icon, label, current value, chevron. With no
/// [onTap] it is a read-only line — same metrics, no chevron.
class _Row extends StatelessWidget {
  const _Row({
    this.icon,
    required this.label,
    this.value = '',
    this.trailing,
    this.onTap,
    this.destructive = false,
    this.chevronSlot = true,
  });

  final IconData? icon;
  final String label;

  /// The current setting, shown on the right. Empty for a row that is purely a
  /// way into another screen.
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Sign-out and friends: label in the error colour, no chevron.
  final bool destructive;

  /// False for a row that ends in a control: a switch sits on the edge itself,
  /// where the chevrons end, not where the values do.
  final bool chevronSlot;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final art = icon == null
        ? null
        : Icon(
            icon,
            size: 24,
            color: destructive ? c.error : c.textSecondary,
          );

    // A floor, not padding: a switch is taller than a line of text, and its row
    // is not to stand out for it.
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          if (art != null) ...[art, const SizedBox(width: 12)],
          // Label and value in one spaceBetween row — not a Spacer plus a
          // Flexible, which splits the free space between them and leaves
          // each row's value ending somewhere different. spaceBetween also
          // lets the label keep its natural width instead of being capped at
          // half the row, which matters for the long Georgian labels.
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: destructive
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: destructive ? c.error : c.text,
                    ),
                  ),
                ),
                if (trailing != null || value.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  // A control keeps its size; only a written value gives way.
                  trailing ??
                      Flexible(
                        child: Text(
                          value,
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, color: c.textMuted),
                        ),
                      ),
                ],
              ],
            ),
          ),
          // A row without a chevron still draws one, invisibly: same glyph,
          // same metrics, so every value in the group ends on one line.
          if (!destructive && chevronSlot) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: onTap == null ? Colors.transparent : c.textDisabled,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return row;

    return InkWell(
      onTap: () {
        // The row looks like a system one; give it the system's feedback too.
        HapticFeedback.selectionClick();
        onTap!();
      },
      highlightColor: c.surfaceHover,
      child: row,
    );
  }
}

/// A few choices as pictures side by side, the chosen one raised. Each says its
/// name to a screen reader and on a long press.
class _Choice<T> extends StatelessWidget {
  const _Choice({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<(T value, String label, Widget child)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceHover,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, label, child) in options)
            Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: Semantics(
                button: true,
                selected: v == value,
                label: label,
                excludeSemantics: true,
                onTap: () => onChanged(v),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (v == value) return;

                    HapticFeedback.selectionClick();
                    onChanged(v);
                  },
                  child: AnimatedContainer(
                    duration: Duration(
                      milliseconds: MediaQuery.disableAnimationsOf(context)
                          ? 0
                          : 200,
                    ),
                    width: 40,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      // As the segmented switch: raised is lighter than the
                      // track in either theme.
                      color: v != value
                          ? c.surfaceHover
                          : isDark
                          ? c.borderStrong
                          : c.card,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: IconTheme.merge(
                      data: IconThemeData(
                        color: v == value ? c.primary : c.textMuted,
                      ),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Role: a pill rather than plain grey text, because it is a state and not a
/// value you could edit.
class _Badge extends StatelessWidget {
  const _Badge(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: c.primary,
        ),
      ),
    );
  }
}

/// Every store on the account, with the stores signed into on this device as
/// the fallback for when the list cannot be fetched.
Future<List<String>> _switchableDomains(
  WidgetRef ref,
  SessionController session,
) async {
  try {
    final stores = await ref.read(authRepositoryProvider).myStores();

    if (stores.isNotEmpty) return [for (final s in stores) s.domain];
  } on ApiException {
    // Offline, or the route is unavailable — the device's own history still
    // lets the operator move between the stores they actually use.
  }

  return session.knownDomains();
}

/// Moving the session to another store this account can open.
///
/// The list comes from `GET /Tenant`, the same source the sign-in screen
/// picks from, so it covers every store the account is a member of rather
/// than only the ones signed into on this device — those are the offline
/// fallback. The check after the switch is still the point: `User/me` is
/// called against the new store and the old one put back if it answers no,
/// rather than leaving the operator inside a store whose every screen errors.
Future<void> showStoreSwitcher(BuildContext context, WidgetRef ref) async {
  final l = context.l;
  final session = ref.read(sessionProvider.notifier);
  final current = ref.read(sessionProvider).domain;
  final known = await _switchableDomains(ref, session);

  if (!context.mounted) return;

  final picked = await showKomeroSheet<String>(
    context,
    title: l.switchStore,
    builder: (_) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final domain in known)
          ListTile(
            leading: Icon(
              domain == current
                  ? Icons.radio_button_checked_rounded
                  : Icons.storefront_rounded,
              color: domain == current
                  ? context.c.primary
                  : context.c.textMuted,
            ),
            title: Text(domain),
            onTap: () => Navigator.of(context).pop(domain),
          ),
        ListTile(
          leading: Icon(Icons.add_rounded, color: context.c.textMuted),
          title: Text(l.addStore),
          // Signing in is how a store gets on the list, so adding one is
          // simply signing out into the login screen with the field blank.
          onTap: () => Navigator.of(context).pop(''),
        ),
      ],
    ),
  );

  if (picked == null || picked == current) return;

  if (!context.mounted) return;

  if (picked.isEmpty) {
    await ref.read(sessionProvider.notifier).signOut();

    return;
  }

  final messenger = ScaffoldMessenger.of(context);
  final previous = current;

  await session.switchTo(picked);

  try {
    // apiProvider was invalidated by the domain change (see main.dart), so
    // this call goes out with the new store's header and a fresh client.
    await ref.read(authRepositoryProvider).me();
  } on ApiException {
    if (previous != null) await session.switchTo(previous);

    messenger.showSnackBar(SnackBar(content: Text(l.storeSwitchFailed)));
  }
}

/// Face ID / fingerprint in front of the app, with an app PIN that is always
/// set when the lock is turned on — the way in when Face ID does not work.
/// Backing out of the PIN screen leaves the lock off.
class _LockRow extends ConsumerStatefulWidget {
  @override
  ConsumerState<_LockRow> createState() => _LockRowState();
}

class _LockRowState extends ConsumerState<_LockRow> {
  bool _busy = false;

  Future<void> _toggle(bool on) async {
    if (_busy) return;

    setState(() => _busy = true);

    final lock = ref.read(lockProvider.notifier);

    try {
      if (!on) {
        await lock.disable();

        return;
      }

      // Face ID first when the phone has it — so the operator sees it work —
      // then a PIN either way: it is what unlocks when Face ID does not.
      if (await lock.isAvailable()) await lock.authenticate();

      if (!mounted) return;

      final pin = await CreatePinScreen.show(context);

      if (pin != null) await lock.enableWithPin(pin);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    final lock = ref.watch(lockProvider);

    return _Row(
      icon: lock.enabled ? Icons.lock_outline_rounded : Icons.lock_open_rounded,
      label: l.appLock,
      chevronSlot: false,
      // The whole line toggles, so the switch can be drawn at a line's
      // height and leave the row as tall as its neighbours.
      onTap: _busy ? null : () => _toggle(!lock.enabled),
      trailing: SizedBox(
        height: 28,
        child: FittedBox(
          child: Switch(
            padding: EdgeInsets.zero,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            value: lock.enabled,
            onChanged: ticked(_busy ? null : _toggle),
          ),
        ),
      ),
    );
  }
}
