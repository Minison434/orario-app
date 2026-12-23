// Guards on the source text of lib/. They read the .dart files as plain text,
// so they run fast and need no widgets. Each rule is a pure function that
// returns "path:line: text" for every violation; each rule has a test on the
// real files (must be empty) and a test on a planted violation (must find it).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

typedef Files = Map<String, String>;

/// Paths (or path prefixes ending with '/') excepted from the paint rules.
const _paintExceptions = <String, String>{
  'lib/features/recipes/presentation/cover/':
      'drawn covers, the picture is always light',
  'lib/features/portion/presentation/plate_painter.dart':
      'a drawing',
};

/// Paths excepted from the Cyrillic rule: texts that are data, not UI texts.
const _cyrillicExceptions = <String, String>{
  'lib/features/recipes/presentation/cover/cover_spec.dart':
      'keywords for choosing a cover',
  'lib/features/shopping/presentation/quick_add.dart':
      'regular expressions for parsing input',
  'lib/features/stores/presentation/my_location_screen.dart':
      'city names with coordinates, data',
};

/// Paths excepted from the http rule.
const _httpExceptions = <String, String>{
  'lib/features/own_recipes/domain/recipe_page.dart':
      'schema.org identifiers, not requests',
};

/// Files whose unchecked preference writes are allowed, with the reason.
const _prefsExceptions = <String, String>{
  'lib/core/storage/safe_prefs.dart': 'all writes are checked there',
  'lib/features/backup/data/backup_service.dart':
      'best-effort rollback after a failed restore',
  'lib/features/shopping/data/widget_snapshot.dart':
      'widget copy must never fail the app',
  'lib/features/onboarding/data/onboarding.dart':
      'lost flag only shows the questions again',
  'lib/features/stores/presentation/location_prompt.dart':
      'lost flag only shows the card again',
  'lib/features/own_recipes/data/own_recipes_providers.dart':
      'spare copy of damaged data, must not block loading',
  'lib/features/legal/data/consent.dart':
      'acceptance must not block the person; a lost write only shows the consent again',
};

bool _isLib(String path) => path.startsWith('lib/');

bool _isUiPath(String path) =>
    (path.startsWith('lib/features/') && path.contains('/presentation/')) ||
    path.startsWith('lib/core/widgets/');

bool _excepted(String path, Map<String, String> exceptions) => exceptions.keys.any(
      (k) => path == k || (k.endsWith('/') && path.startsWith(k)),
    );

/// The text of [line] without a trailing // comment. Quotes are respected.
/// A comment-only line becomes empty.
String _code(String line) {
  var quote = '';
  for (var i = 0; i < line.length; i++) {
    final ch = line[i];
    if (quote.isNotEmpty) {
      if (ch == '\\') {
        i++;
      } else if (ch == quote) {
        quote = '';
      }
    } else if (ch == "'" || ch == '"') {
      quote = ch;
    } else if (ch == '/' && i + 1 < line.length && line[i + 1] == '/') {
      return line.substring(0, i);
    }
  }
  return line;
}

/// Index of the ')' that closes the '(' at [open], or -1. Strings and
/// comments are skipped.
int _matchingParen(String s, int open) {
  var depth = 0;
  var quote = '';
  for (var i = open; i < s.length; i++) {
    final ch = s[i];
    if (quote.isNotEmpty) {
      if (ch == '\\') {
        i++;
      } else if (ch == quote) {
        quote = '';
      }
      continue;
    }
    if (ch == "'" || ch == '"') {
      quote = ch;
    } else if (ch == '/' && i + 1 < s.length && s[i + 1] == '/') {
      final end = s.indexOf('\n', i);
      if (end < 0) return -1;
      i = end;
    } else if (ch == '(') {
      depth++;
    } else if (ch == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

int _lineOf(String text, int index) =>
    '\n'.allMatches(text.substring(0, index)).length + 1;

/// Calls [onLine] for every line of [text] with its code part and its raw text.
void _forEachLine(String text, void Function(int n, String code, String raw) onLine) {
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    onLine(i + 1, _code(lines[i]), lines[i]);
  }
}

List<String> checkPaint(Files files, {Map<String, String> exceptions = _paintExceptions}) {
  final out = <String>[];
  final colors = RegExp(r'(?<![A-Za-z0-9_])Colors\.(?!transparent\b)');
  final emoji = RegExp(
    '[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}]',
    unicode: true,
  );
  files.forEach((path, text) {
    if (!_isUiPath(path) || _excepted(path, exceptions)) return;
    _forEachLine(text, (n, code, raw) {
      if (code.contains('Color(0x')) out.add('$path:$n: ${raw.trim()}');
      if (colors.hasMatch(code)) out.add('$path:$n: ${raw.trim()}');
      if (emoji.hasMatch(code)) out.add('$path:$n: ${raw.trim()}');
    });
  });
  return out;
}

List<String> checkSnackBarPersist(Files files) {
  final out = <String>[];
  final call = RegExp(r'(?<![A-Za-z0-9_])SnackBar\(');
  final action = RegExp(r'(?<![A-Za-z0-9_])action:');
  final persist = RegExp(r'persist:\s*false');
  files.forEach((path, text) {
    if (!_isLib(path)) return;
    for (final m in call.allMatches(text)) {
      final open = m.end - 1;
      final close = _matchingParen(text, open);
      if (close < 0) continue;
      final inside = text.substring(open + 1, close);
      final code = inside.split('\n').map(_code).join('\n');
      if (action.hasMatch(code) && !persist.hasMatch(code)) {
        out.add('$path:${_lineOf(text, m.start)}: SnackBar with action needs persist: false');
      }
    }
  });
  return out;
}

List<String> checkNoUnicodeApostrophe(Files files) {
  final out = <String>[];
  files.forEach((path, text) {
    if (!_isLib(path)) return;
    _forEachLine(text, (n, _, raw) {
      if (raw.contains('\u02BC')) out.add('$path:$n: ${raw.trim()}');
    });
  });
  return out;
}

List<String> checkNoCyrillicInUi(Files files, {Map<String, String> exceptions = _cyrillicExceptions}) {
  final out = <String>[];
  final cyrillic = RegExp('[\u0400-\u04FF]');
  files.forEach((path, text) {
    if (!_isUiPath(path) || _excepted(path, exceptions)) return;
    _forEachLine(text, (n, code, raw) {
      if (cyrillic.hasMatch(code)) out.add('$path:$n: ${raw.trim()}');
    });
  });
  return out;
}

List<String> checkNoDebugPrint(Files files) {
  final out = <String>[];
  final debug = RegExp(r'(?<![A-Za-z0-9_])(?:debugPrint|print)\(');
  files.forEach((path, text) {
    if (!_isLib(path)) return;
    _forEachLine(text, (n, code, raw) {
      if (debug.hasMatch(code)) out.add('$path:$n: ${raw.trim()}');
    });
  });
  return out;
}

List<String> checkNoHttp(Files files, {Map<String, String> exceptions = _httpExceptions}) {
  final out = <String>[];
  files.forEach((path, text) {
    if (!_isLib(path) || _excepted(path, exceptions)) return;
    _forEachLine(text, (n, code, raw) {
      if (code.contains('http://')) out.add('$path:$n: ${raw.trim()}');
    });
  });
  return out;
}

List<String> checkPrefsWritesChecked(Files files, {Map<String, String> exceptions = _prefsExceptions}) {
  final out = <String>[];
  final write = RegExp(r'(?<![A-Za-z0-9_])_?prefs\.(?:set[A-Z]\w*|remove)\(');
  final assigned = RegExp(r'=\s*await\s*$');
  files.forEach((path, text) {
    if (!_isLib(path) || _excepted(path, exceptions)) return;
    final codes = text.split('\n').map(_code).toList();
    for (var i = 0; i < codes.length; i++) {
      final code = codes[i];
      for (final m in write.allMatches(code)) {
        final before = code.substring(0, m.start);
        final checked = before.contains('checkWrite(') ||
            (i > 0 && codes[i - 1].contains('checkWrite('));
        if (checked || assigned.hasMatch(before)) continue;
        out.add('$path:${i + 1}: ${code.trim()}');
      }
    }
  });
  return out;
}

void main() {
  final files = <String, String>{
    for (final f in Directory('lib').listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart'))
        f.path.replaceAll('\\', '/'): f.readAsStringSync(),
  };

  group('UI guard', () {
    test('paint: no raw colors or emoji in presentation and widgets', () {
      expect(checkPaint(files), isEmpty);
    });

    test('paint: a planted Color(0x) and Colors. and emoji are found', () {
      final bad = {
        'lib/features/x/presentation/a.dart': "final c = Color(0xFF000000);\nfinal d = Colors.red;\nfinal e = Text('\u{1F600}');\n",
        'lib/features/x/presentation/ok.dart': "final c = Colors.transparent;\nfinal d = AppColors.ink;\n// Color(0x00)\n",
      };
      expect(checkPaint(bad), hasLength(3));
    });

    test('SnackBar with action has persist: false', () {
      expect(checkSnackBarPersist(files), isEmpty);
    });

    test('SnackBar: a planted action without persist is found', () {
      final bad = {
        'lib/a.dart': "messenger.showSnackBar(SnackBar(\n  content: Text('x'),\n  action: SnackBarAction(label: 'y', onPressed: () {}),\n));\n",
        'lib/b.dart': "messenger.showSnackBar(SnackBar(content: Text('x'), persist: false, action: SnackBarAction(label: 'y', onPressed: () {})));\n",
        'lib/c.dart': "const SnackBar(content: Text('x'));\n",
      };
      expect(checkSnackBarPersist(bad), hasLength(1));
    });

    test('no U+02BC apostrophe in lib', () {
      expect(checkNoUnicodeApostrophe(files), isEmpty);
    });

    test('U+02BC: a planted literal is found', () {
      final bad = {'lib/a.dart': "final s = 'a\u02BCb';\n"};
      expect(checkNoUnicodeApostrophe(bad), hasLength(1));
    });

    test('no Cyrillic outside comments in presentation and widgets', () {
      expect(checkNoCyrillicInUi(files), isEmpty);
    });

    test('Cyrillic: a planted literal is found, a comment is not', () {
      final bad = {
        'lib/features/x/presentation/a.dart': "final s = 'текст';\n// коментар\nfinal t = 'ok'; // коментар\n",
      };
      expect(checkNoCyrillicInUi(bad), hasLength(1));
    });

    test('no print or debugPrint in lib, no http:// except identifiers', () {
      expect(checkNoDebugPrint(files), isEmpty);
      expect(checkNoHttp(files), isEmpty);
    });

    test('print and http: planted violations are found', () {
      final bad = {
        'lib/a.dart': "void f() {\n  print('x');\n  debugPrint('y');\n  final u = 'http://a';\n}\n",
        'lib/b.dart': "final p = myprint('x');\n",
      };
      expect(checkNoDebugPrint(bad), hasLength(2));
      expect(checkNoHttp(bad), hasLength(1));
    });

    test('every prefs write is checked or assigned', () {
      expect(checkPrefsWritesChecked(files), isEmpty);
    });

    test('prefs: a planted unchecked write is found, checked and assigned ones are not', () {
      final bad = {
        'lib/features/x/data/a.dart':
            "await prefs.setInt('k', 1);\n"
            "await checkWrite('k', prefs.setInt('k', 1));\n"
            "await checkWrite(\n  'k', prefs.remove('k'),\n);\n"
            "final ok = await prefs.setBool('k', true);\n"
            "await _prefs.remove('k');\n",
      };
      expect(checkPrefsWritesChecked(bad), hasLength(2));
    });
  });
}
