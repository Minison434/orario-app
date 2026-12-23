import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/platform/image_sharer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('orario/image');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final png = Uint8List.fromList([1, 2, 3]);
  late List<MethodCall> calls;
  late Object? Function(MethodCall call) answer;

  setUp(() {
    calls = [];
    answer = (call) => true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('share sends the bytes, the cleaned name and the text', () async {
    expect(await ChannelImageSharer().share(png, name: 'My soup', text: 'Hi'), isTrue);
    expect(calls.single.method, 'share');
    expect(calls.single.arguments, {'bytes': png, 'name': 'My_soup', 'text': 'Hi'});
  });

  test('save sends the bytes and the cleaned name', () async {
    expect(await ChannelImageSharer().save(png, name: '../x'), isTrue);
    expect(calls.single.method, 'save');
    expect(calls.single.arguments, {'bytes': png, 'name': 'x'});
  });

  test('a native false stays false', () async {
    answer = (call) => false;
    expect(await ChannelImageSharer().share(png, name: 'a'), isFalse);
    expect(await ChannelImageSharer().save(png, name: 'a'), isFalse);
  });

  test('empty bytes do not reach the channel', () async {
    expect(await ChannelImageSharer().share(Uint8List(0), name: 'a'), isFalse);
    expect(await ChannelImageSharer().save(Uint8List(0), name: 'a'), isFalse);
    expect(calls, isEmpty);
  });

  test('platform errors become false', () async {
    answer = (call) => throw PlatformException(code: 'broken');
    expect(await ChannelImageSharer().share(png, name: 'a'), isFalse);
    expect(await ChannelImageSharer().save(png, name: 'a'), isFalse);
  });

  test('a missing plugin becomes false', () async {
    messenger.setMockMethodCallHandler(channel, null);
    expect(await ChannelImageSharer().share(png, name: 'a'), isFalse);
    expect(await ChannelImageSharer().save(png, name: 'a'), isFalse);
  });

  test('the stub returns false', () async {
    expect(await NoImageSharer().share(png, name: 'a'), isFalse);
    expect(await NoImageSharer().save(png, name: 'a'), isFalse);
  });

  group('safeImageName', () {
    test('replaces other characters and collapses underscores', () {
      expect(safeImageName('Soup  №1 (hot)'), 'Soup_1_hot');
      expect(safeImageName('a__b-c'), 'a_b-c');
    });

    test('Cyrillic and empty names become recipe', () {
      expect(safeImageName('Борщ український'), 'recipe');
      expect(safeImageName(''), 'recipe');
      expect(safeImageName('___'), 'recipe');
    });

    test('path parts cannot survive', () {
      expect(safeImageName('../../etc/passwd'), 'etc_passwd');
      expect(safeImageName('..'), 'recipe');
    });

    test('is at most 60 characters without an edge underscore', () {
      expect(safeImageName('a' * 100), 'a' * 60);
      expect(safeImageName('${'a' * 59} tail'), 'a' * 59);
    });
  });
}
