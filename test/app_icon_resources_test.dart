import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Checks the icon and launch screen resources by reading the files only.
const res = 'android/app/src/main/res';
const assets = 'ios/Runner/Assets.xcassets';

/// Width, height and colour type from the IHDR chunk of a PNG.
({int width, int height, int colorType}) header(String path) {
  final bytes = File(path).readAsBytesSync();
  expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10], reason: path);
  final data = ByteData.sublistView(bytes);
  return (width: data.getUint32(16), height: data.getUint32(20), colorType: bytes[25]);
}

String read(String path) => File(path).readAsStringSync();

void main() {
  test('adaptive icon has background, foreground and monochrome', () {
    final xml = read('$res/mipmap-anydpi-v26/ic_launcher.xml');
    for (final layer in ['background', 'foreground', 'monochrome']) {
      expect(xml, contains('<$layer android:drawable='), reason: layer);
    }
    expect(File('$res/drawable/ic_launcher_foreground.xml').existsSync(), isTrue);
    expect(File('$res/drawable/ic_launcher_monochrome.xml').existsSync(), isTrue);
  });

  test('plain launcher icon and launch mark exist for five densities', () {
    const sizes = {
      'mdpi': (48, 80),
      'hdpi': (72, 120),
      'xhdpi': (96, 160),
      'xxhdpi': (144, 240),
      'xxxhdpi': (192, 320),
    };
    sizes.forEach((density, size) {
      final icon = header('$res/mipmap-$density/ic_launcher.png');
      expect((icon.width, icon.height), (size.$1, size.$1), reason: density);
      final mark = header('$res/drawable-$density/launch_mark.png');
      expect((mark.width, mark.height), (size.$2, size.$2), reason: density);
    });
  });

  test('iOS app icons match Contents.json and have no alpha', () {
    const folder = '$assets/AppIcon.appiconset';
    final contents = jsonDecode(read('$folder/Contents.json')) as Map<String, dynamic>;
    final images = contents['images'] as List<dynamic>;
    expect(images, isNotEmpty);
    for (final item in images.cast<Map<String, dynamic>>()) {
      final points = double.parse((item['size'] as String).split('x').first);
      final scale = int.parse((item['scale'] as String).replaceAll('x', ''));
      final pixels = (points * scale).round();
      final path = '$folder/${item['filename']}';
      final png = header(path);
      expect((png.width, png.height), (pixels, pixels), reason: path);
      expect(png.colorType, 2, reason: path);
    }
  });

  test('Android 12+ splash screen is set for light and dark', () {
    for (final folder in ['values-v31', 'values-night-v31']) {
      final xml = read('$res/$folder/styles.xml');
      expect(xml, contains('android:windowSplashScreenBackground'), reason: folder);
      expect(xml, contains('android:windowSplashScreenAnimatedIcon'), reason: folder);
      expect(xml, contains('name="NormalTheme"'), reason: folder);
    }
  });

  test('launch screen is never plain white', () {
    for (final folder in ['drawable', 'drawable-v21']) {
      expect(read('$res/$folder/launch_background.xml'),
          isNot(contains('@android:color/white')), reason: folder);
    }
    expect(read('ios/Runner/Base.lproj/LaunchScreen.storyboard'),
        contains('name="LaunchBackground"'));
  });

  test('iOS bundle name is Orario', () {
    expect(read('ios/Runner/Info.plist'),
        matches(RegExp(r'<key>CFBundleName</key>\s*<string>Orario</string>')));
  });
}
