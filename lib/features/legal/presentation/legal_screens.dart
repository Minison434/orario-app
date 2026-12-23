import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s8.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/presentation/cover/empty_plate.dart';
import '../data/consent.dart';
import '../domain/legal_info.dart';

/// Splits "a **b** c" into plain and bold spans.
List<InlineSpan> boldSpans(String text, TextStyle? base) {
  final spans = <InlineSpan>[];
  final parts = text.split('**');
  for (var i = 0; i < parts.length; i++) {
    if (parts[i].isEmpty) continue;
    spans.add(TextSpan(
      text: parts[i],
      style: i.isOdd ? base?.copyWith(fontWeight: FontWeight.w800) : base,
    ));
  }
  return spans;
}

/// Renders the parsed legal text.
class LegalBody extends StatelessWidget {
  const LegalBody({super.key, required this.blocks});

  final List<MdBlock> blocks;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in blocks)
          switch (b.kind) {
            BlockKind.heading1 => Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: Text(b.text, style: text.headlineSmall),
              ),
            BlockKind.heading2 => Padding(
                padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.sm),
                child: Text(b.text, style: text.titleMedium),
              ),
            BlockKind.note => Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: SizedBox(
                  width: double.infinity,
                  child: OCard(
                    variant: OCardVariant.sunken,
                    child: Text(b.text, style: text.bodyMedium),
                  ),
                ),
              ),
            BlockKind.bullet => Padding(
                padding: const EdgeInsets.only(left: Gap.xs, bottom: Gap.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: text.bodyMedium),
                    Expanded(child: Text.rich(TextSpan(children: boldSpans(b.text, text.bodyMedium)))),
                  ],
                ),
              ),
            BlockKind.paragraph => Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: Text.rich(TextSpan(children: boldSpans(b.text, text.bodyMedium))),
              ),
          },
      ],
    );
  }
}

/// One legal document from the bundled texts.
class LegalDocScreen extends StatefulWidget {
  const LegalDocScreen({super.key, required this.doc});

  final LegalDoc doc;

  @override
  State<LegalDocScreen> createState() => _LegalDocScreenState();
}

class _LegalDocScreenState extends State<LegalDocScreen> {
  late Future<List<MdBlock>> _blocks = _load();

  // Not cached: a failed read must not stay, so that "try again" reads anew.
  Future<List<MdBlock>> _load() =>
      rootBundle.loadString(widget.doc.asset, cache: false).then(parseMarkdown);

  void _retry() => setState(() {
        _blocks = _load();
      });

  /// The page title already shows the first heading of the document.
  List<MdBlock> _withoutTitle(List<MdBlock> blocks) {
    final i = blocks.indexWhere((b) => b.kind == BlockKind.heading1);
    if (i < 0 || blocks[i].text != widget.doc.title) return blocks;
    return [...blocks]..removeAt(i);
  }

  @override
  Widget build(BuildContext context) {
    return OPage(
      title: widget.doc.title,
      children: [
        FutureBuilder<List<MdBlock>>(
          future: _blocks,
          builder: (context, snap) {
            final loading = snap.connectionState != ConnectionState.done;
            if (loading) return const SkeletonList();
            if (snap.hasError) return ErrorState(onRetry: _retry);
            return LegalBody(blocks: _withoutTitle(snap.data!));
          },
        ),
      ],
    );
  }
}

/// First launch (and after a new version of the texts): one phrase about the app,
/// links to the terms and the privacy policy and one button. The disclaimer is
/// reached from the terms and from "About". Nothing else is reachable before it.
class ConsentScreen extends ConsumerWidget {
  const ConsentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final again = ref.watch(consentProvider) != null; // accepted an older version

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(Gap.x2, Gap.x2, Gap.x2, Gap.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: EmptyPlate(size: 96)),
                  const SizedBox(height: Gap.lg),
                  Text(SS8.brand, textAlign: TextAlign.center, style: AppText.of(context).heroMoney),
                  const SizedBox(height: Gap.xs),
                  Text(again ? S.consentUpdated : SS8.tagline,
                      textAlign: TextAlign.center, style: text.titleMedium),
                  const SizedBox(height: Gap.xl),
                  const _DocList([LegalDoc.terms, LegalDoc.privacy]),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: ActionBar(
        primaryLabel: S.consentAccept,
        leading: Text(
          S.consentAgeNote(LegalInfo.minAge),
          textAlign: TextAlign.center,
          style: text.bodySmall,
        ),
        onPrimary: () async {
          await ref.read(consentProvider.notifier).accept();
          if (context.mounted) context.go('/today');
        },
      ),
    );
  }
}

/// Rows that open the legal documents, in one sunken card; [more] rows follow them.
class _DocList extends StatelessWidget {
  const _DocList(this.docs, {this.more = const []});

  final List<LegalDoc> docs;
  final List<Widget> more;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      for (final d in docs)
        ListTile(
          title: Text(d.title),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => context.push('/legal/${d.slug}'),
        ),
      ...more,
    ];
    return OCard(
      variant: OCardVariant.sunken,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const Divider(height: 1),
            row,
          ],
        ],
      ),
    );
  }
}

bool _fontLicensesAdded = false;

/// The licences of the bundled fonts, added to the licence page once.
void _addFontLicenses() {
  if (_fontLicensesAdded) return;
  _fontLicensesAdded = true;
  LicenseRegistry.addLicense(() async* {
    for (final family in const ['Manrope', 'Unbounded']) {
      yield LicenseEntryWithLineBreaks(
        [family],
        await rootBundle.loadString('assets/fonts/OFL-$family.txt', cache: false),
      );
    }
  });
}

/// "About": version, documents, data sources, licences and contacts.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, required this.appName, this.version});

  final String appName;
  final String? version;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return OPage(
      title: S.aboutApp,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(appName, style: text.headlineSmall),
            if (version != null) Text(S.aboutVersion(version!), style: text.bodySmall),
            const SizedBox(height: Gap.xl),
            _DocList(
              LegalDoc.values,
              more: [
                const ExpansionTile(
                  title: Text(S.aboutSources),
                  // No lines of its own: the card already divides the rows.
                  shape: Border(),
                  collapsedShape: Border(),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  childrenPadding: EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
                  children: [Text(S.aboutSourcesBody)],
                ),
                ListTile(
                  title: const Text(SS8.licenses),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    _addFontLicenses();
                    showLicensePage(
                      context: context,
                      applicationName: appName,
                      applicationVersion: version,
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: Gap.xl),
            Text('${LegalInfo.operatorName}\n${LegalInfo.contactEmail}', style: text.bodyMedium),
          ],
        ),
      ],
    );
  }
}
