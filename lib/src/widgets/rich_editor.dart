import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../core/net/api_client.dart';
import '../core/rich_text.dart';
import '../core/theme/tokens.dart';
import '../data/repositories.dart';
import '../l10n_ext.dart';
import 'common.dart';
import 'sheet.dart';
import '../core/theme/app_theme.dart';

/// Opens the description editor on [initialHtml] and returns the HTML the
/// operator left behind, or null if they backed out.
///
/// The same markup the web admin's editor reads and writes, so a description
/// can be started on a laptop and finished on a phone: headings, bold, italic,
/// links, lists and quotes, pictures, and embedded video.
Future<String?> editRichText(
  BuildContext context, {
  required String title,
  String? subtitle,
  String initialHtml = '',
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _RichEditorScreen(
        title: title,
        subtitle: subtitle,
        initialHtml: initialHtml,
      ),
    ),
  );
}

/// Asks where a photo should come from and returns it at a size worth
/// uploading, or null if the operator backed out.
Future<XFile?> pickPhoto(BuildContext context) async {
  final l = context.l;

  final fromCamera = await showKomeroSheet<bool>(
    context,
    title: l.addPhoto,
    builder: (sheetContext) => Column(
      children: [
        ListTile(
          leading: const Icon(LucideIcons.camera),
          title: Text(l.takePhoto),
          onTap: () => Navigator.of(sheetContext).pop(true),
        ),
        ListTile(
          leading: const Icon(LucideIcons.images),
          title: Text(l.chooseFromLibrary),
          onTap: () => Navigator.of(sheetContext).pop(false),
        ),
      ],
    ),
  );

  if (fromCamera == null) return null;

  return ImagePicker().pickImage(
    source: fromCamera ? ImageSource.camera : ImageSource.gallery,
    // Shown at content width; a phone camera's full frame is several
    // megabytes of detail nobody will see.
    maxWidth: kPhotoMaxSide,
    maxHeight: kPhotoMaxSide,
    imageQuality: kPhotoQuality,
  );
}

/// A text field that paints its own marks: `**bold**` really is bold while it
/// is being typed, and the asterisks sit behind it in the muted colour.
///
/// This is the whole trick that lets a plain [TextField] stand in for a
/// rich-text editor. The marks stay in the text — they are what gets saved as
/// `<strong>` — but nobody has to read them as punctuation.
class MarkupEditingController extends TextEditingController {
  MarkupEditingController({super.text});

  /// The colour the marks themselves are drawn in. Set from the build method,
  /// because a controller is created before there is a theme to ask.
  Color? markColor;

  static final _marks = RegExp(
    '${linkMark.pattern}|${boldMark.pattern}|${italicMark.pattern}',
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    final spans = <TextSpan>[];

    for (final (i, line) in text.split('\n').indexed) {
      if (i > 0) spans.add(TextSpan(text: '\n', style: base));

      final heading = headingMark.firstMatch(line);
      final opening = heading ?? quoteMark.firstMatch(line);
      final from = opening?.end ?? 0;
      final look = heading == null
          ? (opening == null
                ? base
                : base.copyWith(fontStyle: FontStyle.italic))
          : base.copyWith(
              fontSize:
                  (base.fontSize ?? 15) *
                  const [1.6, 1.4, 1.2][heading[1]!.length - 1],
              fontWeight: FontWeight.w700,
            );

      if (opening != null) {
        spans.add(TextSpan(text: line.substring(0, from), style: _faded(look)));
      }

      _paint(line.substring(from), look, spans);
    }

    return TextSpan(style: base, children: spans);
  }

  TextStyle _faded(TextStyle style) =>
      style.copyWith(color: markColor ?? style.color);

  void _paint(String line, TextStyle look, List<TextSpan> spans) {
    final faded = _faded(look);
    var cursor = 0;

    void add(String text, TextStyle style) {
      if (text.isNotEmpty) spans.add(TextSpan(text: text, style: style));
    }

    for (final m in _marks.allMatches(line)) {
      add(line.substring(cursor, m.start), look);

      if (m[1] case final words?) {
        add('[', faded);
        add(words, look.copyWith(decoration: TextDecoration.underline));
        add('](${m[2]})', faded);
      } else {
        final bold = m[3] != null;
        final mark = bold ? '**' : '_';

        add(mark, faded);
        add(
          m[3] ?? m[4]!,
          bold
              ? look.copyWith(fontWeight: FontWeight.w700)
              : look.copyWith(fontStyle: FontStyle.italic),
        );
        add(mark, faded);
      }

      cursor = m.end;
    }

    add(line.substring(cursor), look);
  }
}

/// One row of the editor: a paragraph being typed, or a piece of media sitting
/// between paragraphs.
class _Row {
  _Row.text(String text, {this.sources = const {}})
      : controller = MarkupEditingController(text: text),
        focus = FocusNode(),
        media = null;

  _Row.media(DescriptionBlock this.media)
      : controller = null,
        focus = null,
        sources = const {};

  /// The markup the paragraphs were read from. See [TextBlock.sources].
  final Map<String, String> sources;

  final MarkupEditingController? controller;
  final FocusNode? focus;
  final DescriptionBlock? media;

  bool get isText => media == null;

  void dispose() {
    controller?.dispose();
    focus?.dispose();
  }
}

class _RichEditorScreen extends ConsumerStatefulWidget {
  const _RichEditorScreen({
    required this.title,
    required this.subtitle,
    required this.initialHtml,
  });

  final String title;
  final String? subtitle;
  final String initialHtml;

  @override
  ConsumerState<_RichEditorScreen> createState() => _RichEditorScreenState();
}

class _RichEditorScreenState extends ConsumerState<_RichEditorScreen> {
  late final List<_Row> _rows;

  /// The paragraph the toolbar acts on, and where new media lands. Tracked by
  /// focus, so it is always the one the operator was last typing in.
  int _active = 0;

  bool _uploading = false;

  @override
  void initState() {
    super.initState();

    final blocks = htmlToBlocks(widget.initialHtml);

    _rows = [
      for (final block in blocks)
        if (block case TextBlock(:final text, :final sources))
          _Row.text(text, sources: sources)
        else
          _Row.media(block),
    ];

    // Always something to type in, and always a paragraph after the last
    // picture — otherwise a description that ends in media has no way to grow.
    if (_rows.isEmpty || !_rows.last.isText) _rows.add(_Row.text(''));

    for (final row in _rows) {
      _follow(row);
    }

    _opened = _html();
  }

  /// What the text came to before anything was done to it.
  late final String _opened;

  void _follow(_Row row) => row.focus?.addListener(() {
    if (row.focus!.hasFocus) _active = _rows.indexOf(row);
  });

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }

    super.dispose();
  }

  // ── text marks ────────────────────────────────────────────────

  MarkupEditingController? get _activeController =>
      _active < _rows.length ? _rows[_active].controller : null;

  /// Wraps the selection in [mark], or opens an empty pair with the caret
  /// inside it when nothing is selected. Tapping it again on text that already
  /// carries the mark takes it off, so the button is a toggle rather than a way
  /// to stack marks.
  void _wrap(String mark) {
    final controller = _activeController;

    if (controller == null) return;

    final text = controller.text;
    final sel = controller.selection;

    if (!sel.isValid) return;

    final start = sel.start;
    final end = sel.end;
    final selected = text.substring(start, end);
    final before = text.substring(0, start);
    final after = text.substring(end);

    // Marks just outside the selection: what you get by selecting the word
    // inside **bold** and tapping bold again.
    if (before.endsWith(mark) && after.startsWith(mark)) {
      _set(
        controller,
        text: before.substring(0, before.length - mark.length) +
            selected +
            after.substring(mark.length),
        start: start - mark.length,
        end: end - mark.length,
      );

      return;
    }

    // Marks inside the selection: what you get by selecting **bold** whole.
    if (selected.length > 2 * mark.length &&
        selected.startsWith(mark) &&
        selected.endsWith(mark)) {
      final inner = selected.substring(mark.length, selected.length - mark.length);

      _set(controller, text: before + inner + after, start: start, end: start + inner.length);

      return;
    }

    _set(
      controller,
      text: '$before$mark$selected$mark$after',
      start: start + mark.length,
      end: start + mark.length + selected.length,
    );
  }

  static final _lineMark = RegExp(r'^\s*(?:[-•>]|#{1,3}|\d{1,2}[.)])\s+');

  /// Opens every line the selection touches with what [markOf] says, in place
  /// of any other opening — or takes it off when they all already have [own].
  void _lines(RegExp own, String Function(int line) markOf) {
    final controller = _activeController;

    if (controller == null) return;

    final text = controller.text;
    final sel = controller.selection;

    if (!sel.isValid) return;

    // Grow the range to whole lines: a bullet belongs to a line, not to the
    // three characters the operator happened to have selected.
    final lineStart = sel.start == 0
        ? 0
        : text.lastIndexOf('\n', sel.start - 1) + 1;
    final nextBreak = text.indexOf('\n', sel.end);
    final lineEnd = nextBreak == -1 ? text.length : nextBreak;

    final lines = text.substring(lineStart, lineEnd).split('\n');
    final marked = lines.every(own.hasMatch);
    var n = 0;

    final next = lines
        .map((line) {
          final bare = line.replaceFirst(_lineMark, '');

          // On an empty line of its own the mark is where typing starts.
          return marked || (line.trim().isEmpty && lines.length > 1)
              ? bare
              : '${markOf(++n)}$bare';
        })
        .join('\n');

    _set(
      controller,
      text: text.replaceRange(lineStart, lineEnd, next),
      // A caret stays a caret, or the next key would replace the line.
      start: sel.isCollapsed ? lineStart + next.length : lineStart,
      end: lineStart + next.length,
    );
  }

  static final _bulletLine = RegExp(r'^\s*[-•]\s+');
  static final _numberLine = RegExp(r'^\s*\d{1,2}[.)]\s+');
  static final _quoteLine = RegExp(r'^\s*>\s+');

  /// Text → heading → smaller heading → text.
  void _heading() {
    final controller = _activeController;

    if (controller == null || !controller.selection.isValid) return;

    final at = controller.selection.start;
    final from = at == 0 ? 0 : controller.text.lastIndexOf('\n', at - 1) + 1;
    final line = controller.text.substring(from).split('\n').first;

    if (line.startsWith('## ')) {
      _lines(RegExp(r'^### '), (_) => '### ');
    } else {
      _lines(RegExp(r'^### '), (_) => '## ');
    }
  }

  Future<void> _link() async {
    final controller = _activeController;
    final l = context.l;

    if (controller == null) return;

    final sel = controller.selection;
    final typed = await _askFor(l.formatLink, l.linkAddress, 'https://');

    if (typed == null || typed.trim().isEmpty || !mounted) return;

    var to = typed.trim();

    // What people type is "komero.ge/x"; the web editor fills this in too.
    if (!RegExp(r'^(https?://|mailto:|tel:|/|#)').hasMatch(to)) {
      to = 'https://$to';
    }

    to = to.replaceAll('(', '%28').replaceAll(')', '%29');

    final text = controller.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final words = start == end ? to : text.substring(start, end);
    final link = '[$words]($to)';

    if (linkMark.stringMatch(link) != link) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.invalidLink)));

      return;
    }

    _set(
      controller,
      text: text.replaceRange(start, end, link),
      start: start + link.length,
      end: start + link.length,
    );
  }

  void _set(
    TextEditingController controller, {
    required String text,
    required int start,
    required int end,
  }) {
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: start, extentOffset: end),
    );
  }

  // ── media ─────────────────────────────────────────────────────

  /// Media goes in after the paragraph the caret is in. What followed it moves
  /// below the media; an article is one long field, and a picture belongs in
  /// the middle of it as often as at the end.
  void _insertMedia(DescriptionBlock block) {
    final at = (_active + 1).clamp(0, _rows.length);
    final active = at == 0 ? null : _rows[at - 1];
    var rest = '';

    if (active?.controller case final controller?) {
      final text = controller.text;
      final caret = controller.selection.isValid
          ? controller.selection.end
          : text.length;
      final cut = text.indexOf(RegExp(r'\n\s*\n'), caret);

      if (cut != -1) {
        rest = text.substring(cut).trim();
        _set(controller, text: text.substring(0, cut), start: caret, end: caret);
      }
    }

    final paragraph = _Row.text(rest, sources: active?.sources ?? const {});

    _follow(paragraph);

    setState(() {
      _rows.insertAll(at, [_Row.media(block), paragraph]);
      _active = at + 1;
    });
  }

  Future<void> _addPhoto() async {
    final picked = await pickPhoto(context);

    if (picked == null || !mounted) return;

    setState(() => _uploading = true);

    try {
      final url = await ref.read(mediaRepositoryProvider).upload(
            await MultipartFile.fromFile(picked.path, filename: picked.name),
            folder: 'descriptions',
          );

      if (!mounted) return;

      _insertMedia(ImageBlock(url));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException ? e.message : context.l.somethingWentWrong,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _addVideo() async {
    final l = context.l;
    final link = await _askFor(l.addVideo, l.videoLink, l.videoLinkHint);

    if (link == null || !mounted) return;

    final embed = youtubeEmbedUrl(link);
    final uri = Uri.tryParse(link.trim());

    // Anything that is not YouTube is taken as a player URL as given — plenty
    // of hosts hand out an embed link — but it still has to be a URL.
    if (embed == null && (uri == null || !uri.isScheme('https'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.invalidVideoLink)),
      );

      return;
    }

    _insertMedia(VideoBlock(embed ?? link.trim()));
  }

  Future<String?> _askFor(String title, String label, String hint) {
    final l = context.l;
    final controller = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => OnUnmount(
        onUnmount: controller.dispose,
        child: AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              labelText: label,
              hintText: hint,
            ),
            onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(controller.text),
              child: Text(l.done),
            ),
          ],
        ),
      ),
    );
  }

  void _removeAt(int index) {
    setState(() {
      _rows.removeAt(index).dispose();

      if (_rows.isEmpty || !_rows.last.isText) _rows.add(_Row.text(''));

      _active = _active.clamp(0, _rows.length - 1);
    });
  }

  void _move(int index, int by) {
    final to = index + by;

    if (to < 0 || to >= _rows.length) return;

    setState(() {
      final row = _rows.removeAt(index);

      _rows.insert(to, row);
      _active = _rows.indexWhere((r) => r.isText);
    });
  }

  // ── result ────────────────────────────────────────────────────

  String _html() => blocksToHtml([
        for (final row in _rows)
          if (row.media case final media?)
            media
          else if (row.controller!.text.trim().isNotEmpty)
            TextBlock(row.controller!.text.trim(), sources: row.sources),
      ]);

  /// Untouched text goes back as it came, down to the empty paragraphs the
  /// blocks do not carry.
  String _result() {
    final html = _html();

    return html == _opened ? widget.initialHtml : html;
  }

  /// Leaving drops the edits, so a page of them is not lost to one tap.
  Future<void> _leave() async {
    final l = context.l;

    if (_html() != _opened &&
        !await confirmSheet(
          context,
          title: l.discardChanges,
          confirmLabel: l.discard,
          destructive: true,
        )) {
      return;
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
      backgroundColor: c.card,
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          // Close, not back: this is a sheet over the product, and leaving it
          // discards rather than navigates.
          onPressed: _leave,
          icon: const Icon(LucideIcons.x),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.onOverlay),
            ),
            if (widget.subtitle != null)
              Text(
                widget.subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: c.onOverlay.withValues(alpha: 0.65)),
              ),
          ],
        ),
        actions: [
          OnBar(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(_result()),
              child: Text(l.done),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_uploading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                itemCount: _rows.length,
                itemBuilder: (context, i) {
                  final row = _rows[i];

                  if (row.media case final media?) {
                    return _MediaRow(
                      block: media,
                      onRemove: () => _removeAt(i),
                      onUp: i == 0 ? null : () => _move(i, -1),
                      onDown: i == _rows.length - 1 ? null : () => _move(i, 1),
                    );
                  }

                  row.controller!.markColor = c.textDisabled;

                  return TextField(
                    controller: row.controller,
                    focusNode: row.focus,
                    // The first paragraph of a new description is where the
                    // cursor belongs; anywhere else the operator chose to tap.
                    autofocus: i == 0 && _rows.length == 1,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    style: TextStyle(fontSize: 15, height: 1.45, color: c.text),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      hintText: i == 0 ? widget.title : null,
                      hintStyle: TextStyle(fontSize: 15, color: c.textDisabled),
                    ),
                  );
                },
              ),
            ),
            // The bar sits at the bottom of the body, which puts it directly
            // above the keyboard — in reach of the thumb that is typing,
            // rather than up by the title.
            _FormatBar(
              onBold: () => _wrap('**'),
              onItalic: () => _wrap('_'),
              onBullets: () => _lines(_bulletLine, (_) => '- '),
              onHeading: _heading,
              onNumbers: () => _lines(_numberLine, (n) => '$n. '),
              onQuote: () => _lines(_quoteLine, (_) => '> '),
              onLink: _link,
              onPhoto: _uploading ? null : _addPhoto,
              onVideo: _uploading ? null : _addVideo,
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// A picture or a video in the flow of the text, with the three things that
/// can be done to it. Not resizable and not alignable: those are decisions for
/// a mouse and a wide screen, and the storefront lays description media out at
/// content width anyway.
class _MediaRow extends StatelessWidget {
  const _MediaRow({
    required this.block,
    required this.onRemove,
    required this.onUp,
    required this.onDown,
  });

  final DescriptionBlock block;
  final VoidCallback onRemove;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: switch (block) {
              ImageBlock(:final url) => CachedNetworkImage(
                  imageUrl: absoluteImageUrl(url) ?? url,
                  fit: BoxFit.cover,
                  // Drawn at the editor's width, so decode it at that — the
                  // originals are camera-sized.
                  memCacheWidth: (MediaQuery.sizeOf(context).width *
                          MediaQuery.devicePixelRatioOf(context))
                      .round(),
                  errorWidget: (_, _, _) => _Placeholder(
                    icon: LucideIcons.image_off,
                    label: l.photos,
                  ),
                  placeholder: (_, _) => const _Placeholder(icon: LucideIcons.image),
                ),
              // An embedded player is not worth a webview inside an editor:
              // the row says a video sits here and which one, and the
              // storefront plays it.
              VideoBlock(:final embedUrl) => _Placeholder(
                  icon: LucideIcons.circle_play,
                  label: embedUrl,
                ),
              KeptBlock(:final image, :final text) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (image != null)
                      CachedNetworkImage(
                        imageUrl: absoluteImageUrl(image) ?? image,
                        height: 150,
                        fit: BoxFit.cover,
                        memCacheWidth: (MediaQuery.sizeOf(context).width *
                                MediaQuery.devicePixelRatioOf(context))
                            .round(),
                        errorWidget: (_, _, _) =>
                            const _Placeholder(icon: LucideIcons.image_off),
                      ),
                    Container(
                      color: c.surfaceHover,
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        text.isEmpty ? l.keptFromWeb : '${l.keptFromWeb}\n$text',
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: c.textMuted),
                      ),
                    ),
                  ],
                ),
              TextBlock() => const SizedBox.shrink(),
            },
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              IconButton(
                onPressed: onUp,
                tooltip: l.moveUp,
                icon: const Icon(LucideIcons.arrow_up, size: 18),
                color: c.textMuted,
              ),
              IconButton(
                onPressed: onDown,
                tooltip: l.moveDown,
                icon: const Icon(LucideIcons.arrow_down, size: 18),
                color: c.textMuted,
              ),
              const Spacer(),
              IconButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onRemove();
                },
                tooltip: l.delete,
                icon: const Icon(LucideIcons.trash, size: 18),
                color: c.error,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, this.label});

  final IconData icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.c;

    return Container(
      height: 150,
      color: c.surfaceHover,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 30, color: c.textMuted),
          if (label != null) ...[
            const SizedBox(height: 8),
            Text(
              label!,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// What a text is actually made of: headings, emphasis, links, lists, a
/// picture, a video. No colours or alignment — those are decisions for a wide
/// screen; a paragraph that has them keeps them until it is rewritten here.
class _FormatBar extends StatelessWidget {
  const _FormatBar({
    required this.onBold,
    required this.onItalic,
    required this.onBullets,
    required this.onHeading,
    required this.onNumbers,
    required this.onQuote,
    required this.onLink,
    required this.onPhoto,
    required this.onVideo,
  });

  final VoidCallback onBold;
  final VoidCallback onItalic;
  final VoidCallback onBullets;
  final VoidCallback onHeading;
  final VoidCallback onNumbers;
  final VoidCallback onQuote;
  final VoidCallback onLink;
  final VoidCallback? onPhoto;
  final VoidCallback? onVideo;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final l = context.l;

    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.border))),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          // The marks slide under the two that add something, which stay put.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FormatButton(icon: LucideIcons.heading_1, label: l.formatHeading, onTap: onHeading),
                  _FormatButton(icon: Icons.format_bold, label: l.formatBold, onTap: onBold),
                  _FormatButton(icon: Icons.format_italic, label: l.formatItalic, onTap: onItalic),
                  _FormatButton(icon: LucideIcons.link, label: l.formatLink, onTap: onLink),
                  _FormatButton(
                    icon: LucideIcons.list,
                    label: l.formatBulletList,
                    onTap: onBullets,
                  ),
                  _FormatButton(
                    icon: LucideIcons.list_ordered,
                    label: l.formatNumberedList,
                    onTap: onNumbers,
                  ),
                  _FormatButton(icon: LucideIcons.quote, label: l.formatQuote, onTap: onQuote),
                ],
              ),
            ),
          ),
          _FormatButton(icon: LucideIcons.image, label: l.addPhoto, onTap: onPhoto),
          _FormatButton(
            icon: LucideIcons.video,
            label: l.addVideo,
            onTap: onVideo,
          ),
        ],
      ),
    );
  }
}

class _FormatButton extends StatelessWidget {
  const _FormatButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 22),
      // Narrow enough that a phone shows the next one cut in half, which is
      // what says the row slides.
      constraints: const BoxConstraints(minWidth: 44, minHeight: 48),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      color: context.c.textSecondary,
      tooltip: label,
    );
  }
}
