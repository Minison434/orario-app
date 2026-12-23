import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s8.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/features/legal/data/consent.dart';
import 'package:my_app/features/legal/domain/legal_info.dart';
import 'package:my_app/features/legal/presentation/legal_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

String read(String path) => File(path).readAsStringSync();

void main() {
  group('legal texts', () {
    test('every document exists, names the operator and the contact', () {
      for (final d in LegalDoc.values) {
        final text = read(d.asset);
        expect(text.length, greaterThan(1500), reason: d.slug);
        expect(parseMarkdown(text).first.kind, BlockKind.heading1, reason: d.slug);
      }
      final terms = read(LegalDoc.terms.asset);
      final privacy = read(LegalDoc.privacy.asset);
      for (final t in [terms, privacy]) {
        expect(t, contains(LegalInfo.operatorName));
        expect(t, contains(LegalInfo.contactEmail));
      }
    });

    test('the texts agree with each other and with the app facts', () {
      final all = LegalDoc.values.map((d) => read(d.asset)).join('\n');
      // The minimum age is the same everywhere it is mentioned.
      expect(all, contains('${LegalInfo.minAge} років'));
      // The key promises: approximate data, allergies, no ads, deleting the account.
      expect(read(LegalDoc.disclaimer.asset), contains('орієнтов'));
      expect(read(LegalDoc.disclaimer.asset), contains('алергії'));
      expect(read(LegalDoc.privacy.asset), contains('Видалити акаунт'));
      expect(read(LegalDoc.privacy.asset), contains('рекламн'));
      // The version is a date in ISO form and appears as the edition date.
      expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(LegalInfo.documentsVersion), isTrue);
    });

    test('slugs are unique and found by name', () {
      expect(LegalDoc.values.map((d) => d.slug).toSet().length, LegalDoc.values.length);
      expect(LegalDoc.bySlug('privacy'), LegalDoc.privacy);
      expect(LegalDoc.bySlug('nope'), isNull);
    });
  });

  group('markdown subset', () {
    test('headings, bullets, notes and paragraphs', () {
      final b = parseMarkdown('# A\n\n> note\n\n## B\n\nline one\nline two\n\n- x\n- y\n');
      expect(b.map((x) => x.kind), [
        BlockKind.heading1,
        BlockKind.note,
        BlockKind.heading2,
        BlockKind.paragraph,
        BlockKind.bullet,
        BlockKind.bullet,
      ]);
      expect(b[3].text, 'line one line two');
    });

    test('bold spans alternate plain and bold', () {
      final spans = boldSpans('a **b** c', const TextStyle());
      expect(spans.map((s) => (s as TextSpan).text), ['a ', 'b', ' c']);
      expect((spans[1] as TextSpan).style!.fontWeight, FontWeight.w800);
    });
  });

  group('consent logic', () {
    test('nothing accepted, then accepted: saved with the version and a date', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(consentProvider), isNull);
      await c.read(consentProvider.notifier).accept(now: DateTime.utc(2026, 10, 19, 12));
      expect(c.read(consentProvider), LegalInfo.documentsVersion);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('legal_accepted_version'), LegalInfo.documentsVersion);
      expect(prefs.getString('legal_accepted_at'), '2026-10-19T12:00:00.000Z');
      expect(await loadAcceptedVersion(), LegalInfo.documentsVersion);
    });

    test('an older accepted version is not current', () {
      final c = ProviderContainer(overrides: [initialConsentProvider.overrideWithValue('2020-01-01')]);
      addTearDown(c.dispose);
      expect(c.read(consentProvider.notifier).isCurrent, isFalse);
      final ok = ProviderContainer(overrides: [initialConsentProvider.overrideWithValue(LegalInfo.documentsVersion)]);
      addTearDown(ok.dispose);
      expect(ok.read(consentProvider.notifier).isCurrent, isTrue);
    });
  });

  testWidgets('after an older accepted version the screen says the terms changed', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [initialConsentProvider.overrideWithValue('2020-01-01')],
      child: const MaterialApp(home: ConsentScreen()),
    ));
    await tester.pump();
    expect(find.text(S.consentUpdated), findsOneWidget);
    expect(find.text(SS8.tagline), findsNothing);
  });

  testWidgets('the app stops at the consent screen until the documents are accepted', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      consentRequiredProvider.overrideWithValue(true),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    // First launch: a calm consent screen with only the terms and the privacy
    // policy linked; the disclaimer is reached from the terms and from "About".
    expect(find.text(SS8.tagline), findsOneWidget);
    expect(find.text(S.consentUpdated), findsNothing);
    expect(find.text(S.consentAccept), findsOneWidget);
    expect(find.text(LegalDoc.terms.title), findsOneWidget);
    expect(find.text(LegalDoc.privacy.title), findsOneWidget);
    expect(find.text(LegalDoc.disclaimer.title), findsNothing);
    expect(find.byIcon(Icons.info_outline), findsNothing);
    expect(find.textContaining('від ${LegalInfo.minAge} років'), findsOneWidget);

    // Trying to go elsewhere sends the person back to the consent screen.
    router.go('/planner');
    await tester.pumpAndSettle();
    expect(find.text(S.consentAccept), findsOneWidget);

    // A document opens (the consent screen is not left) and shows its text.
    await tester.tap(find.text(LegalDoc.privacy.title));
    await tester.pumpAndSettle();
    expect(find.text('Політика конфіденційності'), findsWidgets);
    expect(find.textContaining('Хто відповідає за дані'), findsOneWidget);
    GoRouter.of(tester.element(find.byType(LegalDocScreen))).pop();
    await tester.pumpAndSettle();

    // Accepting saves the version and opens the app.
    await tester.tap(find.text(S.consentAccept));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(container.read(consentProvider), LegalInfo.documentsVersion);
    expect(find.text(S.consentAccept), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('legal_accepted_version'), LegalInfo.documentsVersion);
  });
}
