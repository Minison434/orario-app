import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/shared_link.dart';
import 'package:my_app/features/own_recipes/presentation/add_recipe_screen.dart';

void main() {
  test('links to a video are accepted', () {
    for (final url in [
      'https://www.instagram.com/reel/Cabc/',
      'https://instagram.com/reels/Cabc',
      'https://instagram.com/p/Cabc/',
      'https://www.instagram.com/tv/Cabc/',
      'https://www.tiktok.com/@u/video/123',
      'https://www.tiktok.com/t/ZMabc/',
      'https://vm.tiktok.com/ZMabc/',
      'https://vt.tiktok.com/ZSabc/',
      'https://youtu.be/dQw4',
      'https://www.youtube.com/shorts/dQw4',
      'https://youtube.com/shorts/dQw4',
    ]) {
      expect(isVideoLink(Uri.parse(url)), isTrue, reason: url);
      expect(socialVideoUrl('Дивись $url.'), url.replaceAll(RegExp(r'\.$'), ''), reason: url);
    }
  });

  test('profiles, other pages and http are not videos', () {
    for (final url in [
      'https://www.instagram.com/kuhar/',
      'https://instagram.com/reel/',
      'https://www.tiktok.com/@kuhar',
      'https://vm.tiktok.com/',
      'https://youtu.be/',
      'https://www.youtube.com/@kuhar',
      'https://www.youtube.com/shorts/',
      'https://notinstagram.com/reel/abc',
      'http://www.instagram.com/reel/abc',
      'https://example.com/video/1',
    ]) {
      expect(isVideoLink(Uri.parse(url)), isFalse, reason: url);
      expect(socialVideoUrl(url), isNull, reason: url);
    }
  });

  test('the video is found after a profile link', () {
    expect(
      socialVideoUrl('https://www.tiktok.com/@kuhar і відео https://vm.tiktok.com/ZMabc/'),
      'https://vm.tiktok.com/ZMabc/',
    );
  });
}
