import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_info.dart';
import '../../core/session.dart';
import '../../core/theme/tokens.dart';
import '../../l10n_ext.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/branding.dart';

/// Where support actually lives. Published on the Komero site's contact page
/// (`ecommerce-landing/messages/*.json`), so these are the real channels and
/// not a placeholder.
const _supportEmail = 'info@komero.ge';
const _supportPhone = '+995598111770';
const _helpCentre = 'https://www.komero.ge/contact';

/// A chat with Komero, not a form.
///
/// An operator with a problem wants to describe it, not classify it into a
/// dropdown. So the screen opens talking: it answers the four questions the
/// team is actually asked all day, and every path ends with a way through to a
/// person — with the store address, the signed-in operator and the app build
/// already attached, which is the part a support ticket usually spends two
/// replies establishing.
///
/// Deliberately not an LLM: there is no support endpoint behind this app, and
/// a model that invents how Komero's refunds work would cost the team more
/// than it saves. The scripted answers are true today and are one string each
/// to correct when they stop being.
class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  final _scroll = ScrollController();
  final _messages = <_Message>[];

  /// The assistant "writes" before it answers. Not decoration: it is what
  /// makes a reply read as an answer to what you just asked rather than as a
  /// panel that was always there.
  bool _typing = false;

  /// Null once a topic has been picked, so the quick replies do not sit under
  /// the conversation forever.
  _Topic? _pending = _Topic.none;

  @override
  void initState() {
    super.initState();
    _messages.add(const _Message.bot(_BotLine.greeting));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    if (!_scroll.hasClients) return;

    _scroll.animateTo(
      _scroll.position.maxScrollExtent + 160,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _ask(_Topic topic) async {
    setState(() {
      _messages.add(_Message.user(topic));
      _pending = null;
      _typing = true;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());

    // Long enough to read as a reply being written, short enough that nobody
    // taps twice.
    await Future<void>.delayed(const Duration(milliseconds: 650));

    if (!mounted) return;

    setState(() {
      _typing = false;
      _messages.add(_Message.bot(topic.answer));

      // "Talk to a person" is not a question that was answered, so it does
      // not get asked whether there is anything else.
      if (topic != _Topic.human) {
        _messages.add(const _Message.bot(_BotLine.more));
      }

      _messages.add(const _Message.handoff());
      _pending = _Topic.none;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToEnd());
  }

  /// Everything the team would otherwise have to ask for, in the body of the
  /// message the operator is about to send.
  String get _diagnostics {
    final session = ref.read(sessionProvider);

    return '\n\n---\n'
        'Store: ${session.domain ?? '—'}\n'
        'Operator: ${session.email ?? '—'}\n'
        '${(ref.read(appInfoProvider).value ?? AppInfo.unknown).diagnostics}';
  }

  Future<void> _open(Uri uri) async {
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);

      return;
    }

    if (!mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l.somethingWentWrong)));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return AppScaffold(
      title: l.supportTitle,
      body: Column(
        children: [
          const _SupportHeader(),
          Divider(height: 1, thickness: 1, color: c.border),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              itemCount: _messages.length + (_typing ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == _messages.length) return const _TypingBubble();

                return _MessageView(
                  message: _messages[i],
                  onEmail: () => _open(
                    Uri(
                      scheme: 'mailto',
                      path: _supportEmail,
                      query: Uri.encodeFull(
                        'subject=Komero · ${ref.read(sessionProvider).domain ?? 'support'}'
                        '&body=$_diagnostics',
                      ),
                    ),
                  ),
                  onCall: () => _open(Uri(scheme: 'tel', path: _supportPhone)),
                  onHelpCentre: () => _open(Uri.parse(_helpCentre)),
                );
              },
            ),
          ),
          if (_pending != null)
            _QuickReplies(
              onPick: _ask,
              // The handoff topic is always offered; the four subjects only
              // while they have not been asked yet.
              asked: _messages
                  .where((m) => m.topic != null)
                  .map((m) => m.topic!)
                  .toSet(),
            ),
        ],
      ),
    );
  }
}

/// Who you are talking to, pinned above the conversation: the Komero mark, the
/// name, and when a person is actually there — a chat that implies a human at
/// 02:00 and answers at 10:00 is worse than one that says the hours.
class _SupportHeader extends StatelessWidget {
  const _SupportHeader();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          const KomeroLogo(size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.supportTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: c.success,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      l.supportHours,
                      style: TextStyle(fontSize: 12, color: c.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One turn of the conversation.
@immutable
class _Message {
  const _Message.bot(this.line) : topic = null, isHandoff = false;
  const _Message.user(this.topic) : line = null, isHandoff = false;
  const _Message.handoff() : line = null, topic = null, isHandoff = true;

  /// What the assistant said, when it was the assistant's turn.
  final _BotLine? line;

  /// What the operator picked, when it was theirs.
  final _Topic? topic;

  /// The row of real channels that closes every answer.
  final bool isHandoff;
}

/// Everything the assistant can say: its own two lines, and one answer per
/// topic. An enum rather than a string on the message so the switch that
/// renders them is exhaustive — a new topic cannot ship without its answer.
enum _BotLine {
  greeting,
  more,
  ordersAnswer,
  productsAnswer,
  paymentsAnswer,
  bugAnswer,
  handoffPrompt,
}

enum _Topic {
  /// The opening state: nothing asked yet.
  none,
  orders,
  products,
  payments,
  bug,
  human;

  String label(L l) => switch (this) {
    _Topic.none => '',
    _Topic.orders => l.supportTopicOrders,
    _Topic.products => l.supportTopicProducts,
    _Topic.payments => l.supportTopicPayments,
    _Topic.bug => l.supportTopicBug,
    _Topic.human => l.supportTopicHuman,
  };

  IconData get icon => switch (this) {
    _Topic.none => Icons.chat_bubble_outline,
    _Topic.orders => Icons.receipt_long_rounded,
    _Topic.products => Icons.sell_rounded,
    _Topic.payments => Icons.payments_rounded,
    _Topic.bug => Icons.bug_report_rounded,
    _Topic.human => Icons.support_agent_rounded,
  };

  /// "Talk to a person" has no answer of its own — the channels below it are
  /// the answer, so it goes straight to the line that introduces them.
  _BotLine get answer => switch (this) {
    _Topic.orders => _BotLine.ordersAnswer,
    _Topic.products => _BotLine.productsAnswer,
    _Topic.payments => _BotLine.paymentsAnswer,
    _Topic.bug => _BotLine.bugAnswer,
    _Topic.human || _Topic.none => _BotLine.handoffPrompt,
  };
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    required this.message,
    required this.onEmail,
    required this.onCall,
    required this.onHelpCentre,
  });

  final _Message message;
  final VoidCallback onEmail;
  final VoidCallback onCall;
  final VoidCallback onHelpCentre;

  @override
  Widget build(BuildContext context) {
    final l = context.l;

    if (message.isHandoff) {
      return _Handoff(
        onEmail: onEmail,
        onCall: onCall,
        onHelpCentre: onHelpCentre,
      );
    }

    if (message.topic case final topic?) {
      return _Bubble(text: topic.label(l), fromOperator: true);
    }

    return _Bubble(
      text: switch (message.line!) {
        _BotLine.greeting => l.supportGreeting,
        _BotLine.more => l.supportAnythingElse,
        _BotLine.ordersAnswer => l.supportAnswerOrders,
        _BotLine.productsAnswer => l.supportAnswerProducts,
        _BotLine.paymentsAnswer => l.supportAnswerPayments,
        _BotLine.bugAnswer => l.supportAnswerBug,
        _BotLine.handoffPrompt => l.supportHandoffPrompt,
      },
      fromOperator: false,
    );
  }
}

/// A chat bubble. The assistant's are the app's surface with a square corner
/// on the side it comes from; the operator's are brand-tinted. Same geometry
/// as every messaging app, because this is the one screen where looking like
/// something else helps nobody.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, required this.fromOperator});

  final String text;
  final bool fromOperator;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Align(
      alignment: fromOperator
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: fromOperator ? c.primary : c.surface,
          border: fromOperator ? null : Border.all(color: c.border),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(fromOperator ? 16 : 4),
            bottomRight: Radius.circular(fromOperator ? 4 : 16),
          ),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 14,
            height: 1.45,
            color: fromOperator ? c.primaryForeground : c.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Three dots breathing, while the answer is "written".
class _TypingBubble extends StatefulWidget {
  const _TypingBubble();

  @override
  State<_TypingBubble> createState() => _TypingBubbleState();
}

class _TypingBubbleState extends State<_TypingBubble>
    with SingleTickerProviderStateMixin {
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    // Reduced motion gets three still dots: the bubble already says a reply is
    // coming, the movement is only there to make the wait feel attended to.
    if (MediaQuery.disableAnimationsOf(context)) {
      _wave.stop();
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(color: c.border),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(16),
          ),
        ),
        child: AnimatedBuilder(
          animation: _wave,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Opacity(
                  // Each dot a third of a cycle behind the one before it.
                  opacity: 0.3 + 0.7 * _pulse((_wave.value + i / 3) % 1),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: c.textMuted,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 0 → 1 → 0 over one cycle, smoothly.
  static double _pulse(double t) => t < 0.5 ? t * 2 : (1 - t) * 2;
}

/// The row that ends every answer: the three ways to reach a person, and a
/// note that the operator will not have to type out which store they are.
class _Handoff extends StatelessWidget {
  const _Handoff({
    required this.onEmail,
    required this.onCall,
    required this.onHelpCentre,
  });

  final VoidCallback onEmail;
  final VoidCallback onCall;
  final VoidCallback onHelpCentre;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stretch so the card whose label needs two lines does not stand
          // taller than the two beside it; IntrinsicHeight because stretch
          // needs a bounded cross axis and this Column gives it none. Three
          // children, so the measuring pass costs nothing worth counting.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _ChannelButton(
                    icon: Icons.mail_rounded,
                    label: l.supportEmail,
                    onTap: onEmail,
                    primary: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ChannelButton(
                    icon: Icons.call_rounded,
                    label: l.supportCall,
                    onTap: onCall,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ChannelButton(
                    icon: Icons.menu_book_rounded,
                    label: l.supportHelpCentre,
                    onTap: onHelpCentre,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 12, color: c.textMuted),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  l.supportDetailsAttached,
                  style: TextStyle(fontSize: 11.5, color: c.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChannelButton extends StatelessWidget {
  const _ChannelButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = primary ? c.primaryForeground : c.textSecondary;

    return InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: primary ? c.primary : c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: primary ? c.primary : c.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: ink),
            const SizedBox(height: 5),
            // "Help centre" is "დახმარების ცენტრი" in Georgian, which does
            // not fit a third of a phone on one line. Two centred lines,
            // rather than an ellipsis that leaves "დახმარები…".
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The topics, as tappable chips pinned under the conversation — a chat with
/// no keyboard needs its vocabulary on screen. Asked topics drop out, so the
/// row shrinks as the conversation covers ground.
class _QuickReplies extends StatelessWidget {
  const _QuickReplies({required this.onPick, required this.asked});

  final ValueChanged<_Topic> onPick;
  final Set<_Topic> asked;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    final topics = [
      for (final t in _Topic.values)
        if (t != _Topic.none && t != _Topic.human && !asked.contains(t)) t,
      _Topic.human,
    ];

    return Container(
      decoration: BoxDecoration(
        color: c.card,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  l.supportPickTopic,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: c.textMuted,
                  ),
                ),
              ),
              // Laid out by how much room there is, not by how wide each
              // label happens to be. Sizing themselves, the chips took their
              // full intrinsic width — and a Georgian topic
              // ("გადახდები და ჩარიცხვები") is wider than half a phone, so
              // every chip claimed a row of its own and the picker became a
              // stack of full-width bars.
              LayoutBuilder(
                builder: (context, box) {
                  const spacing = 8.0;
                  // Enough for the icon and a long topic over two lines.
                  const minChipWidth = 148.0;

                  final columns =
                      ((box.maxWidth + spacing) / (minChipWidth + spacing))
                          .floor()
                          .clamp(1, 3);
                  final chipWidth =
                      (box.maxWidth - spacing * (columns - 1)) / columns;

                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      for (final t in topics)
                        SizedBox(
                          width: chipWidth,
                          child: _ReplyChip(
                            label: t.label(l),
                            icon: t.icon,
                            accent: t == _Topic.human,
                            onTap: () => onPick(t),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReplyChip extends StatelessWidget {
  const _ReplyChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.accent = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  /// "Talk to a person" is the way out of the script, so it reads as the
  /// stronger option rather than as a fifth subject.
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = accent ? c.primary : c.textSecondary;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      borderRadius: BorderRadius.circular(999),
      child: Container(
        // One height for every chip, so a run does not step up and down with
        // whichever label needed a second line.
        constraints: const BoxConstraints(minHeight: 50),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: accent ? c.primary.withValues(alpha: 0.10) : c.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: accent ? c.primary : c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: ink),
            const SizedBox(width: 7),
            // The width comes down from the picker, so the label wraps inside
            // the chip instead of pushing it wider. Two lines, because a
            // Georgian topic needs them at phone width — an ellipsis here
            // would hide which topic this is, which is all the chip says.
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
