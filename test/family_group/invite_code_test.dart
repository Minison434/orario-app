import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/family_group/data/invite_code.dart';

void main() {
  test('a made code parses back into its two ids', () {
    final code = makeInviteCode('AbC123', 'xYz789');
    final parsed = parseInviteCode(code)!;
    expect(parsed.groupId, 'AbC123');
    expect(parsed.inviteId, 'xYz789');
  });

  test('spaces around a typed code are ignored', () {
    expect(parseInviteCode('  g1.i1 \n'), isNotNull);
  });

  test('anything that is not two plain ids is refused', () {
    for (final bad in [
      '',
      'onlyone',
      'a.b.c',
      '.b',
      'a.',
      'a/b.c',
      'a.b/../c',
      'a b.c',
      'a.b\u0000',
      '${'x' * 65}.b',
    ]) {
      expect(parseInviteCode(bad), isNull, reason: 'code "$bad"');
    }
  });
}
