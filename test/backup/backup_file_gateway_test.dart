import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/backup/presentation/backup_file_gateway.dart';

const _channel = MethodChannel('orario/backup');

void _mock(Future<Object?> Function(MethodCall call)? handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, handler);
}

Matcher _fails(BackupFileError error) =>
    throwsA(isA<BackupFileException>().having((e) => e.error, 'error', error));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => _mock(null));

  test('save sends the name and the text and passes the answer on', () async {
    final calls = <MethodCall>[];
    for (final answer in [true, false, null]) {
      _mock((call) async {
        calls.add(call);
        return answer;
      });
      expect(await FileBackupGateway().export('{}', fileName: 'a.json'), answer);
    }
    expect(calls.first.method, 'save');
    expect(calls.first.arguments, {'name': 'a.json', 'text': '{}'});
  });

  test('a failed save is false', () async {
    _mock((_) async => throw PlatformException(code: 'busy'));
    expect(await FileBackupGateway().export('{}', fileName: 'a.json'), isFalse);
    _mock(null);
    expect(await FileBackupGateway().export('{}', fileName: 'a.json'), isFalse);
  });

  test('open returns the text, or null when cancelled', () async {
    _mock((call) async => call.method == 'open' ? 'текст' : 'wrong');
    expect(await FileBackupGateway().import(), 'текст');
    _mock((_) async => null);
    expect(await FileBackupGateway().import(), isNull);
  });

  test('open problems are typed', () async {
    for (final (code, error) in [
      ('too_large', BackupFileError.tooLarge),
      ('read_failed', BackupFileError.readFailed),
      ('no_picker', BackupFileError.readFailed),
    ]) {
      _mock((_) async => throw PlatformException(code: code));
      await expectLater(FileBackupGateway().import(), _fails(error));
    }
    _mock(null);
    await expectLater(FileBackupGateway().import(), _fails(BackupFileError.readFailed));
  });
}
