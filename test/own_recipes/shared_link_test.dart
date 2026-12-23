import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/shared_link.dart';

void main() {
  group('extractTikTokUrl', () {
    test('takes the link out of a share text', () {
      expect(
        extractTikTokUrl('Дивись, смакота! https://vm.tiktok.com/ZMabc123/ #recipe'),
        'https://vm.tiktok.com/ZMabc123/',
      );
      expect(
        extractTikTokUrl('https://www.tiktok.com/@dr.vegan/video/7598263213955829014?is_from_webapp=1'),
        'https://www.tiktok.com/@dr.vegan/video/7598263213955829014?is_from_webapp=1',
      );
    });

    test('drops punctuation glued to the link', () {
      expect(extractTikTokUrl('Рецепт (https://vt.tiktok.com/ZSabc/).'), 'https://vt.tiktok.com/ZSabc/');
    });

    test('ignores other sites, http, look-alike hosts and plain text', () {
      expect(extractTikTokUrl('https://example.com/video'), isNull);
      expect(extractTikTokUrl('http://www.tiktok.com/@a/video/1'), isNull);
      expect(extractTikTokUrl('https://tiktok.com.evil.example/x'), isNull);
      expect(extractTikTokUrl('https://nottiktok.com/x'), isNull);
      expect(extractTikTokUrl('просто текст без посилання'), isNull);
      expect(extractTikTokUrl(''), isNull);
    });

    test('takes the first TikTok link when several links are shared', () {
      expect(
        extractTikTokUrl('https://example.com/a https://www.tiktok.com/@a/video/1'),
        'https://www.tiktok.com/@a/video/1',
      );
    });
  });

  group('extractWebUrl', () {
    test('takes the first link out of a text', () {
      expect(
        extractWebUrl('Рецепт тут: https://example.com/borscht, смачного!'),
        'https://example.com/borscht',
      );
      expect(extractWebUrl('(https://example.com/a?b=1#c).'), 'https://example.com/a?b=1#c');
    });

    test('returns http links too', () {
      expect(extractWebUrl('http://example.com/borscht'), 'http://example.com/borscht');
    });

    test('takes the first link when several are shared', () {
      expect(
        extractWebUrl('https://example.com/a https://example.com/b'),
        'https://example.com/a',
      );
    });

    test('returns null without a link with a host', () {
      expect(extractWebUrl('просто текст без посилання'), isNull);
      expect(extractWebUrl(''), isNull);
      expect(extractWebUrl('https://'), isNull);
      expect(extractWebUrl('ftp://example.com/file'), isNull);
    });
  });
}
