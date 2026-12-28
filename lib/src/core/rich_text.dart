/// Product descriptions are stored as HTML — the web admin edits them in a
/// TipTap editor (`commerce/components/editor/wysiwyg/text-custom.tsx`) and the
/// storefront renders them as markup
/// (`commerce/components/commerce/product/collapsible-description.tsx`).
///
/// The phone edits the same HTML, as a short list of blocks: text, a picture,
/// an embedded video. Text carries a handful of marks — `**bold**`,
/// `_italic_`, `[words](link)`, and at the start of a line `## ` for a heading,
/// `- ` or `1. ` for a list item and `> ` for a quote — which the editor's
/// toolbar writes and its field renders live, so nobody types a tag
/// (`widgets/rich_editor.dart`).
///
/// What the marks cannot say (colour, size, alignment, tables, rows of
/// pictures) is not lost: every block remembers the markup it was read from,
/// and whatever the operator left alone is written back exactly as it was.
///
/// Pictures and videos are written in the shapes the web editor's own nodes
/// emit, so a description touched on a phone still opens as an image and a
/// video there rather than as stripped text.
library;

// ─────────────────────────────────────────────────── text ↔ markup

/// HTML → the text a person meant to write.
///
/// Bold and italic keep their marks, list items become `- ` lines, block ends
/// become blank lines, `<br>` a single newline; every other tag is dropped.
/// Entities are decoded, because `&amp;nbsp;` on screen is exactly the leak
/// this is here to stop.
String htmlToPlainText(String? html) {
  final raw = html ?? '';

  if (raw.isEmpty) return '';

  // No tags and no entities means it was never markup — a value typed on an
  // older build, or by this editor. Hand it back untouched rather than
  // normalising someone's whitespace for no reason.
  if (!raw.contains('<') && !raw.contains('&')) return raw;

  var text = raw
      .replaceAll(RegExp(r'</?(strong|b)\s*>', caseSensitive: false), '**')
      .replaceAll(RegExp(r'</?(em|i)\s*>', caseSensitive: false), '_')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      // The closing tag is where a block break actually belongs, so it is the
      // one that marks.
      .replaceAll(RegExp(r'</(p|div|h[1-6]|tr|blockquote)\s*>', caseSensitive: false), '\n\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '- ')
      .replaceAll(RegExp(r'</li\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '');

  text = _decodeEntities(text);

  return text
      // Three or more newlines is the editor's own padding, not structure.
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .trim();
}

/// The text a person wrote → HTML the storefront renders the same way.
///
/// One `<p>` per paragraph, a `<ul>` for a run of `- ` lines, `<br>` for a
/// single line break inside a paragraph, and `<strong>`/`<em>` for the inline
/// marks. Nothing cleverer: this is the inverse of [htmlToPlainText], not a
/// markdown parser.
String plainTextToHtml(String text) {
  final trimmed = text
      .trim()
      // A heading is always a block of its own, blank line or not.
      .replaceAllMapped(_headingLine, (m) => '\n${m[0]}\n');

  if (trimmed.trim().isEmpty) return '';

  final blocks = trimmed
      .replaceAll('\r\n', '\n')
      .split(RegExp(r'\n\s*\n'))
      .map((b) => b.trim())
      .where((b) => b.isNotEmpty);

  final out = StringBuffer();

  for (final block in blocks) {
    final lines = block.split('\n');

    if (headingMark.firstMatch(block) case final m? when lines.length == 1) {
      final level = m[1]!.length;

      out.write('<h$level>${_inline(block.substring(m.end))}</h$level>');

      continue;
    }

    if (lines.every((line) => numberMark.hasMatch(line))) {
      out.write('<ol>');

      for (final line in lines) {
        out.write('<li>${_inline(line.replaceFirst(numberMark, ''))}</li>');
      }

      out.write('</ol>');

      continue;
    }

    if (lines.every((line) => quoteMark.hasMatch(line))) {
      final said = lines.map((line) => _inline(line.replaceFirst(quoteMark, '')));

      out.write('<blockquote><p>${said.join('<br>')}</p></blockquote>');

      continue;
    }

    // A block where every line is a bullet is a list. A block where only some
    // are stays a paragraph — splitting it would reorder what the operator
    // typed, and they can always leave a blank line to mean two blocks.
    if (lines.every((line) => bulletMark.hasMatch(line))) {
      out.write('<ul>');

      for (final line in lines) {
        out.write('<li>${_inline(line.replaceFirst(bulletMark, ''))}</li>');
      }

      out.write('</ul>');

      continue;
    }

    out.write('<p>${lines.map(_inline).join('<br>')}</p>');
  }

  return out.toString();
}

/// `- ` or `• ` at the start of a line. The bullet glyph is accepted because
/// that is what an older build of this editor wrote into descriptions.
final bulletMark = RegExp(r'^\s*[-•]\s+');

/// `1. ` at the start of a line. Two digits at most, so a paragraph opening
/// with a year is not taken for the two-thousandth item of a list.
final numberMark = RegExp(r'^\s*\d{1,2}[.)]\s+');

/// `## ` at the start of a line: one to three, the levels the web editor has.
final headingMark = RegExp(r'^(#{1,3})\s+(?=\S)');

final _headingLine = RegExp(r'^#{1,3}\s+\S.*$', multiLine: true);

/// `> ` at the start of a line.
final quoteMark = RegExp(r'^\s*>\s+');

/// `[words](address)`. Only addresses a link may safely have, so brackets
/// somebody typed as text stay text.
final linkMark = RegExp(
  r'\[([^\]\n]+)\]\(((?:https?://|mailto:|tel:|/|#)[^\s()]*)\)',
);

/// `**bold**`, with the marks. The editor paints these runs bold as they are
/// typed, which is why the pattern lives here next to the HTML that consumes
/// it rather than in the widget.
final boldMark = RegExp(r'\*\*(\S(?:.*?\S)?)\*\*');

/// `_italic_`, with the marks. Both marks need non-space inside them, so a
/// lone `_` in a SKU or a `**` used as a divider is left alone instead of
/// swallowing the rest of the line.
final italicMark = RegExp(r'_(\S(?:[^_]*\S)?)_');

/// Escape first, then apply the marks: a `<` the operator typed stays text,
/// and `**` and `_` survive escaping untouched.
///
/// Link addresses sit out the marks: `_` is common in one and means nothing.
String _inline(String line) {
  final hrefs = <String>[];

  return _escape(
        line.replaceAllMapped(linkMark, (m) {
          hrefs.add(m[2]!);

          return '\u0001${m[1]}\u0002';
        }),
      )
      .replaceAllMapped(boldMark, (m) => '<strong>${m[1]}</strong>')
      .replaceAllMapped(italicMark, (m) => '<em>${m[1]}</em>')
      .replaceAll('\u0002', '</a>')
      .replaceAllMapped(
        '\u0001',
        (_) => '<a href="${_attr(hrefs.removeAt(0))}">',
      );
}

String _escape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// The entities a rich-text editor actually emits, plus numeric escapes.
/// `&amp;` is unescaped last, so `&amp;lt;` does not turn into a tag.
String _decodeEntities(String s) {
  var out = s
      .replaceAll(RegExp(r'&nbsp;', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'&quot;', caseSensitive: false), '"')
      .replaceAll(RegExp(r'&apos;', caseSensitive: false), "'")
      .replaceAll(RegExp(r'&#39;'), "'")
      .replaceAll(RegExp(r'&lt;', caseSensitive: false), '<')
      .replaceAll(RegExp(r'&gt;', caseSensitive: false), '>');

  out = out.replaceAllMapped(
    RegExp(r'&#(\d+);'),
    (m) {
      final code = int.tryParse(m[1]!);

      // Zero-width space: the storefront injects one after every <br> so the
      // line keeps its height. It is invisible, so it must not reach a text
      // field where it would sit in the middle of a word.
      if (code == null || code == 8203) return '';

      return String.fromCharCode(code);
    },
  );

  return out.replaceAll(RegExp(r'&amp;', caseSensitive: false), '&');
}

// ─────────────────────────────────────────────── blocks ↔ markup

/// One piece of a description. A description is a short list of these, which is
/// all the structure a phone needs to offer: paragraphs, a picture, a video.
sealed class DescriptionBlock {
  const DescriptionBlock();
}

/// Text, with the inline marks in it.
class TextBlock extends DescriptionBlock {
  const TextBlock(this.text, {this.sources = const {}});

  final String text;

  /// The markup [text] was read from: under the whole of it, and under each
  /// paragraph of it. What still reads the same is written back from here.
  final Map<String, String> sources;

  TextBlock withText(String next) => TextBlock(next, sources: sources);
}

/// A picture, already uploaded — [url] is what the storefront will load.
class ImageBlock extends DescriptionBlock {
  const ImageBlock(this.url, {this.source});

  final String url;

  /// The markup it was read from, with its alt text, link, width and side.
  final String? source;
}

/// An embedded video. [embedUrl] is the player URL that goes in the iframe,
/// which for YouTube is not the URL anyone copies from the address bar — see
/// [youtubeEmbedUrl].
class VideoBlock extends DescriptionBlock {
  const VideoBlock(this.embedUrl, {this.source});

  final String embedUrl;
  final String? source;
}

/// Something laid out on the web that has no editor here: a table, a row of
/// pictures. Shown, moved and deleted whole, and saved as it was.
class KeptBlock extends DescriptionBlock {
  const KeptBlock(this.source);

  final String source;

  /// The words in it, to tell one from another.
  String get text => htmlToPlainText(source);

  /// The first picture in it, when there is one.
  String? get image {
    for (final m in _mediaTag.allMatches(source)) {
      if (m[1]!.toLowerCase() == 'img') return _src(m[0]!);
    }

    return null;
  }
}

/// Picture and video tags, wherever they sit in the markup. Matched directly
/// rather than by walking the tree: the web editor wraps an iframe in two
/// styled divs and an image sometimes in a link, and none of that wrapping
/// changes what the block is.
final _mediaTag = RegExp(
  r'<(img|iframe)\b[^>]*>',
  caseSensitive: false,
);

final _srcAttr = RegExp(r'''\bsrc\s*=\s*("([^"]*)"|'([^']*)')''', caseSensitive: false);

String? _src(String tag) {
  final m = _srcAttr.firstMatch(tag);
  final url = _decodeEntities(m?[2] ?? m?[3] ?? '').trim();

  return url.isEmpty ? null : url;
}

/// One tag, with quoted attributes read whole: a `>` may sit inside one.
final _tag = RegExp(
  r"""<(/?)([a-zA-Z][\w-]*)((?:"[^"]*"|'[^']*'|[^>"'])*)>""",
);

const _voidTags = {'br', 'img', 'hr', 'input', 'source', 'wbr', 'col', 'embed'};

const _textTags = {'p', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'ul', 'ol', 'blockquote'};

const _boxTags = {'div', 'section', 'article', 'main'};

/// Tags that start a block; anything else at the top level runs on with the
/// words around it.
const _blockTags = {
  ..._textTags,
  ..._boxTags,
  'table', 'figure', 'pre', 'hr', 'img', 'iframe', 'video', 'details', 'style', //
};

/// The elements [html] is made of, side by side. Null when its tags do not
/// close, which leaves nothing to go by.
List<({String tag, String html})>? _elements(String html) {
  final out = <({String tag, String html})>[];
  var depth = 0;
  var start = 0;
  var open = '';

  void run(int end) {
    final loose = html.substring(start, end);

    if (loose.trim().isNotEmpty) out.add((tag: 'p', html: loose));
  }

  for (final m in _tag.allMatches(html)) {
    final tag = m[2]!.toLowerCase();
    final closes = m[1] == '/';
    final single = _voidTags.contains(tag) || m[3]!.trimRight().endsWith('/');

    if (closes) {
      if (single) continue;
      if (depth == 0) return null;

      depth--;

      if (depth == 0 && _blockTags.contains(open)) {
        out.add((tag: open, html: html.substring(start, m.end)));
        start = m.end;
      }

      continue;
    }

    if (depth == 0) {
      open = tag;

      if (_blockTags.contains(tag)) {
        run(m.start);
        start = m.start;

        if (single) {
          out.add((tag: tag, html: html.substring(start, m.end)));
          start = m.end;
        }
      }
    }

    if (!single) depth++;
  }

  if (depth != 0) return null;

  run(html.length);

  return out;
}

/// One element's words, with the marks. Never holds a blank line for a list, a
/// quote or a heading, so each stays one paragraph of the text it lands in.
String _marked(String tag, String html) {
  final inner = html
      .replaceAll(RegExp(r'<(/?)(strong|b)\b[^>]*>', caseSensitive: false), '**')
      .replaceAll(RegExp(r'<(/?)(em|i)\b[^>]*>', caseSensitive: false), '_')
      .replaceAllMapped(
        RegExp(r'<a\b([^>]*)>(.*?)</a\s*>', caseSensitive: false, dotAll: true),
        (m) {
          final href = RegExp(
            r"""\bhref\s*=\s*(?:"([^"]*)"|'([^']*)')""",
            caseSensitive: false,
          ).firstMatch(m[1]!);
          final to = (href?[1] ?? href?[2] ?? '')
              .replaceAll('(', '%28')
              .replaceAll(')', '%29');
          final link = '[${m[2]}]($to)';

          return linkMark.hasMatch(_decodeEntities(link)) ? link : m[2]!;
        },
      );

  if (tag.startsWith('h')) {
    // The web editor has three levels; deeper ones read as the third.
    final marks = '#' * int.parse(tag[1]).clamp(1, 3);
    final words = htmlToPlainText(inner).replaceAll(RegExp(r'\s*\n\s*'), ' ');

    return words.isEmpty ? '' : '$marks $words';
  }

  if (tag == 'p') return htmlToPlainText(inner);

  var item = 0;
  final text = htmlToPlainText(
    inner.replaceAllMapped(
      RegExp(r'<li\b[^>]*>\s*(?:<p\b[^>]*>)?', caseSensitive: false),
      (_) => tag == 'ol' ? '<br>${++item}. ' : '<li>',
    ),
  ).replaceAll(RegExp(r'\n\s*\n'), '\n');

  if (tag != 'blockquote' || text.isEmpty) return text;

  return text.split('\n').map((line) => '> $line').join('\n');
}

/// HTML → the blocks the editor shows. Neighbouring paragraphs are one text
/// block; what has no editor here is kept whole rather than flattened.
List<DescriptionBlock> htmlToBlocks(String? html) {
  final raw = html ?? '';

  if (raw.trim().isEmpty) return const [];

  final elements = _elements(raw);

  if (elements == null) return _looseBlocks(raw);

  final blocks = <DescriptionBlock>[];
  final texts = <String>[];
  final sources = <String, String>{};
  final markup = StringBuffer();

  void endText() {
    if (texts.isNotEmpty) {
      final text = texts.join('\n\n');

      blocks.add(TextBlock(text, sources: {...sources, text: '$markup'}));
    }

    texts.clear();
    sources.clear();
    markup.clear();
  }

  void read(List<({String tag, String html})> elements) {
    for (final (:tag, :html) in elements) {
      final media = _mediaTag.allMatches(html).toList();

      if (media.isNotEmpty) {
        final url = _src(media.first[0]!);
        final alone = media.length == 1 && htmlToPlainText(html).isEmpty;

        if (alone && url == null) continue;

        endText();
        blocks.add(
          !alone
              ? KeptBlock(html)
              : media.first[1]!.toLowerCase() == 'img'
              ? ImageBlock(url!, source: html)
              : VideoBlock(youtubeEmbedUrl(url!) ?? url, source: html),
        );

        continue;
      }

      // A bare box is only there to hold what is in it.
      if (_boxTags.contains(tag)) {
        final inside = html.substring(
          _tag.firstMatch(html)!.end,
          html.lastIndexOf('</'),
        );
        final parts = _elements(inside);

        if (parts != null && parts.any((p) => p.html.trim() != inside.trim())) {
          read(parts);

          continue;
        }
      } else if (!_textTags.contains(tag)) {
        endText();
        blocks.add(KeptBlock(html));

        continue;
      }

      final text = _marked(_textTags.contains(tag) ? tag : 'p', html);

      markup.write(html);

      if (text.isEmpty) continue;

      texts.add(text);
      sources[text] = html;
    }
  }

  read(elements);
  endText();

  return blocks;
}

/// The same for markup whose tags do not add up: split at the pictures and
/// videos, words in between.
List<DescriptionBlock> _looseBlocks(String raw) {
  final blocks = <DescriptionBlock>[];
  var cursor = 0;

  void addText(String markup) {
    final text = htmlToPlainText(markup);

    if (text.isNotEmpty) blocks.add(TextBlock(text));
  }

  for (final m in _mediaTag.allMatches(raw)) {
    addText(raw.substring(cursor, m.start));
    cursor = m.end;

    final url = _src(m[0]!);

    if (url == null) continue;

    blocks.add(
      m[1]!.toLowerCase() == 'img'
          ? ImageBlock(url)
          : VideoBlock(youtubeEmbedUrl(url) ?? url),
    );
  }

  addText(raw.substring(cursor));

  return blocks;
}

/// Text → HTML, taking every paragraph that was not touched from the markup it
/// came from.
String _textToHtml(TextBlock block) {
  final text = block.text.trim();

  if (block.sources[text] case final whole?) return whole;

  return [
    for (final part in text.split(RegExp(r'\n\s*\n')))
      block.sources[part.trim()] ?? plainTextToHtml(part),
  ].join();
}

/// The blocks → HTML, in the shapes the web editor's nodes emit (`image-node`
/// and `iframe-node` in `commerce/components/editor/wysiwyg/`), so what the
/// phone writes is what that editor parses back.
String blocksToHtml(List<DescriptionBlock> blocks) {
  final out = StringBuffer();

  for (final block in blocks) {
    switch (block) {
      case TextBlock():
        out.write(_textToHtml(block));

      case ImageBlock(:final source?) ||
          VideoBlock(:final source?) ||
          KeptBlock(:final source):
        out.write(source);

      case ImageBlock(:final url):
        out.write(
          '<img src="${_attr(url)}" alt="" data-align="center" '
          'style="display:block;margin:0 auto" '
          'class="rounded-lg border border-slate-200 max-w-full h-auto my-2">',
        );

      case VideoBlock(:final embedUrl):
        out.write(
          '<div data-iframe-wrapper="true" style="display:flex;justify-content:center">'
          '<div style="position:relative;display:inline-block;width:100%;max-width:100%">'
          '<iframe src="${_attr(embedUrl)}" frameborder="0" scrolling="no" '
          'style="border:none;overflow:hidden;display:block;width:100%;height:400px" '
          'allowfullscreen></iframe>'
          '</div></div>',
        );
    }
  }

  return out.toString();
}

String _attr(String value) =>
    value.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll('<', '&lt;');

/// A YouTube link as the player URL an iframe needs, or null if it is not a
/// YouTube link — a plain embed URL from anywhere else is used as given.
///
/// Mirrors `toYouTubeEmbedUrl` in the web editor's `iframe-node.tsx`: watch
/// links, youtu.be, shorts and already-embed URLs all have to work, because
/// those are what someone pastes.
String? youtubeEmbedUrl(String input) {
  final uri = Uri.tryParse(input.trim());

  if (uri == null || !uri.hasScheme) return null;

  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  final segments = uri.pathSegments;

  if ((host == 'youtube.com' || host == 'youtube-nocookie.com') &&
      segments.length >= 2 &&
      segments.first == 'embed') {
    return uri.toString();
  }

  if (host == 'youtu.be' && segments.isNotEmpty) {
    return 'https://www.youtube.com/embed/${segments.first}';
  }

  if (host == 'youtube.com') {
    if (uri.path == '/watch') {
      final id = uri.queryParameters['v'];

      if (id != null && id.isNotEmpty) return 'https://www.youtube.com/embed/$id';
    }

    if (segments.length >= 2 && segments.first == 'shorts') {
      return 'https://www.youtube.com/embed/${segments[1]}';
    }
  }

  return null;
}
