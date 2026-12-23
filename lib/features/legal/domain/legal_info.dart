/// Facts about the operator and the legal texts. Change them here only: the
/// screens and the consent logic read these values.
abstract final class LegalInfo {
  static const operatorName = "ФОП Ліщенко В.В.";
  static const contactEmail = 'contact@example.com';

  /// Version of the Terms, Privacy Policy and Disclaimer (the date of the
  /// edition). Raise it when a text changes: everyone is asked to accept
  /// again.
  static const documentsVersion = '2026-10-20';

  /// Minimum age in the Terms and the Privacy Policy.
  static const minAge = 16;
}

enum LegalDoc {
  terms('terms', 'Умови користування', 'assets/legal/terms.md'),
  privacy('privacy', 'Політика конфіденційності', 'assets/legal/privacy.md'),
  disclaimer('disclaimer', 'Відмова від відповідальності', 'assets/legal/disclaimer.md');

  const LegalDoc(this.slug, this.title, this.asset);

  final String slug;
  final String title;
  final String asset;

  static LegalDoc? bySlug(String slug) {
    for (final d in values) {
      if (d.slug == slug) return d;
    }
    return null;
  }
}

/// One block of a very small markdown subset used by the legal texts.
enum BlockKind { heading1, heading2, bullet, note, paragraph }

class MdBlock {
  const MdBlock(this.kind, this.text);

  final BlockKind kind;
  final String text;
}

/// Reads `# title`, `## section`, `- bullet`, `> note` and plain paragraphs.
/// Blank lines separate paragraphs. `**bold**` is left for the renderer.
List<MdBlock> parseMarkdown(String source) {
  final blocks = <MdBlock>[];
  final para = <String>[];
  void flush() {
    if (para.isNotEmpty) blocks.add(MdBlock(BlockKind.paragraph, para.join(' ')));
    para.clear();
  }

  for (final raw in source.split('\n')) {
    final line = raw.trimRight();
    if (line.isEmpty) {
      flush();
    } else if (line.startsWith('## ')) {
      flush();
      blocks.add(MdBlock(BlockKind.heading2, line.substring(3)));
    } else if (line.startsWith('# ')) {
      flush();
      blocks.add(MdBlock(BlockKind.heading1, line.substring(2)));
    } else if (line.startsWith('- ')) {
      flush();
      blocks.add(MdBlock(BlockKind.bullet, line.substring(2)));
    } else if (line.startsWith('> ')) {
      flush();
      blocks.add(MdBlock(BlockKind.note, line.substring(2)));
    } else {
      para.add(line.trim());
    }
  }
  flush();
  return blocks;
}
