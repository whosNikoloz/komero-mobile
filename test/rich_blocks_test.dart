import 'package:flutter_test/flutter_test.dart';
import 'package:komero_mobile/src/core/rich_text.dart';

void main() {
  group('htmlToBlocks', () {
    test('splits text, pictures and video into blocks', () {
      final blocks = htmlToBlocks(
        '<p>Intro</p>'
        '<img src="https://img.komero.ge/a.jpg" alt="">'
        '<p>Between</p>'
        '<div data-iframe-wrapper="true"><div>'
        '<iframe src="https://www.youtube.com/embed/abc123" allowfullscreen></iframe>'
        '</div></div>'
        '<p>Outro</p>',
      );

      expect(blocks.length, 5);
      expect((blocks[0] as TextBlock).text, 'Intro');
      expect((blocks[1] as ImageBlock).url, 'https://img.komero.ge/a.jpg');
      expect((blocks[2] as TextBlock).text, 'Between');
      expect((blocks[3] as VideoBlock).embedUrl, 'https://www.youtube.com/embed/abc123');
      expect((blocks[4] as TextBlock).text, 'Outro');
    });

    test('plain markup is one text block, and nothing is no blocks', () {
      expect(htmlToBlocks('<p>just words</p>').length, 1);
      expect(htmlToBlocks(''), isEmpty);
      expect(htmlToBlocks(null), isEmpty);
      // A tag with no src is dropped rather than becoming an empty picture.
      expect(htmlToBlocks('<p>a</p><img alt="">').length, 1);
    });
  });

  group('blocksToHtml', () {
    test('writes the shapes the web editor parses back', () {
      final html = blocksToHtml(const [
        TextBlock('Intro'),
        ImageBlock('https://img.komero.ge/a.jpg'),
        VideoBlock('https://www.youtube.com/embed/abc123'),
      ]);

      expect(html, startsWith('<p>Intro</p>'));
      expect(html, contains('<img src="https://img.komero.ge/a.jpg"'));
      // The storefront and TipTap both key off the wrapper.
      expect(html, contains('data-iframe-wrapper="true"'));
      expect(html, contains('<iframe src="https://www.youtube.com/embed/abc123"'));
    });

    test('a description survives the round trip the editor puts it through', () {
      const blocks = [
        TextBlock('Specs:\n\n- 2.4 GHz\n- **12** months'),
        ImageBlock('https://img.komero.ge/a.jpg'),
        VideoBlock('https://www.youtube.com/embed/abc123'),
        TextBlock('Tom & Jerry, 5 < 7'),
      ];

      final back = htmlToBlocks(blocksToHtml(blocks));

      expect(back.length, 4);
      expect(
        (back[0] as TextBlock).text,
        'Specs:\n\n- 2.4 GHz\n- **12** months',
        reason: 'paragraph and list come back as the one text block they were',
      );
      expect((back[1] as ImageBlock).url, 'https://img.komero.ge/a.jpg');
      expect((back[2] as VideoBlock).embedUrl, 'https://www.youtube.com/embed/abc123');
      expect((back[3] as TextBlock).text, 'Tom & Jerry, 5 < 7');
    });
  });

  group('an article written on the web', () {
    const article =
        '<h2 style="text-align: center">Candles</h2>'
        '<p>Read <a target="_blank" href="https://a.ge/x_y_z?a=1&amp;b=2">this '
        '<strong>guide</strong></a>, <span style="color: red">please</span>.</p>'
        '<ol><li><p>Pick</p></li><li><p>Light</p></li></ol>'
        '<blockquote><p>Never alone</p></blockquote>'
        '<a href="/p/1"><img src="https://img.komero.ge/a.jpg?w=1&amp;h=2" alt="A candle"></a>'
        '<table><tbody><tr><td>Wax</td></tr></tbody></table>'
        '<p>End</p>';

    test('shows its marks', () {
      final blocks = htmlToBlocks(article);

      expect(
        (blocks[0] as TextBlock).text,
        '## Candles\n\n'
        'Read [this **guide**](https://a.ge/x_y_z?a=1&b=2), please.\n\n'
        '1. Pick\n2. Light\n\n'
        '> Never alone',
      );
      expect((blocks[1] as ImageBlock).url, 'https://img.komero.ge/a.jpg?w=1&h=2');
      expect((blocks[2] as KeptBlock).text, 'Wax');
      expect((blocks[3] as TextBlock).text, 'End');
    });

    test('comes back exactly as it was when nothing is touched', () {
      expect(blocksToHtml(htmlToBlocks(article)), article);
    });

    test('an edit rewrites only the paragraph it was made in', () {
      final blocks = htmlToBlocks(article);
      final text = blocks[0] as TextBlock;

      blocks[0] = text.withText(text.text.replaceFirst('please', 'now'));

      expect(
        blocksToHtml(blocks),
        article.replaceFirst(
          RegExp('<p>Read.*?</p>'),
          '<p>Read <a href="https://a.ge/x_y_z?a=1&amp;b=2">this '
          '<strong>guide</strong></a>, now.</p>',
        ),
      );
    });

    test('tags that do not close still give up their words', () {
      final blocks = htmlToBlocks('<p>One<p>Two</div><img src="a.jpg">');

      expect(blocks.last, isA<ImageBlock>());
      expect((blocks.first as TextBlock).text, contains('One'));
    });
  });

  test('the marks the toolbar writes become the web editor\'s tags', () {
    expect(
      plainTextToHtml('## Title\nBody\n\n1. a\n2. b\n\n> said'),
      '<h2>Title</h2><p>Body</p><ol><li>a</li><li>b</li></ol>'
      '<blockquote><p>said</p></blockquote>',
    );
    expect(
      plainTextToHtml('[a](https://x.ge/a_b_c) and [b](javascript:x)'),
      '<p><a href="https://x.ge/a_b_c">a</a> and [b](javascript:x)</p>',
    );
  });

  test('a YouTube link becomes a player URL whichever form it is pasted in', () {
    const embed = 'https://www.youtube.com/embed/abc123';

    expect(youtubeEmbedUrl('https://www.youtube.com/watch?v=abc123'), embed);
    expect(youtubeEmbedUrl('https://youtu.be/abc123'), embed);
    expect(youtubeEmbedUrl('https://youtube.com/shorts/abc123'), embed);
    expect(youtubeEmbedUrl(embed), embed);
    // Not YouTube, and not a URL at all: the caller decides what to do.
    expect(youtubeEmbedUrl('https://vimeo.com/123'), isNull);
    expect(youtubeEmbedUrl('nonsense'), isNull);
  });
}
