import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:walk_algarve_app/l10n/app_localizations.dart';
import 'package:walk_algarve_app/views/components/language_switch/language_switch_widget.dart';
import 'package:walk_algarve_app/views/context/locale_provider.dart';
import 'package:walk_algarve_app/views/screens/login/login_screen.dart';
import 'package:walk_algarve_app/views/screens/register/register_screen.dart';
import 'package:walk_algarve_app/views/screens/trail_map/components/map_attribution.dart';

import 'auth_screens_test.dart' show open;

/// Taps just inside the top and bottom of a 44px area around [target].
Future<void> tapEdge(WidgetTester tester, Finder target, double dy) async {
  await tester.tapAt(tester.getCenter(target) + Offset(0, dy));
  await tester.pumpAndSettle();
}

void main() {
  final en = lookupAppLocalizations(const Locale('en'));

  Future<LocaleProvider> openSwitch(
    WidgetTester tester, {
    String language = 'en',
  }) async {
    final locale = LocaleProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: locale,
        child: MaterialApp(
          locale: Locale(language),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Center(child: LanguageSwitchWidget())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return locale;
  }

  testWidgets('the language switch answers across 44px', (tester) async {
    final locale = await openSwitch(tester);
    final size = tester.getSize(find.byType(LanguageSwitchWidget));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));

    for (final dy in [-21.0, 21.0]) {
      final before = locale.locale;
      await tapEdge(tester, find.byType(LanguageSwitchWidget), dy);
      expect(locale.locale, isNot(before));
    }
  });

  for (final (language, label) in [
    ('en', 'Switch to Portuguese'),
    ('pt', 'Mudar para inglês'),
  ]) {
    testWidgets('screen readers hear the switch as "$label"', (tester) async {
      final semantics = tester.ensureSemantics();
      await openSwitch(tester, language: language);

      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(label: label, isButton: true, hasTapAction: true),
      );
      semantics.dispose();
    });
  }

  testWidgets('the map credit answers across 44px but draws no larger', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: MapAttribution(text: 'Esri')),
        ),
      ),
    );
    final target = find.byType(MapAttribution);
    final drawn = find.descendant(
      of: target,
      matching: find.byType(DecoratedBox),
    );
    expect(tester.getSize(target).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(target).width, greaterThanOrEqualTo(44));
    expect(tester.getSize(drawn).height, lessThan(30));

    for (final (dy, lines) in [(-21.0, null), (21.0, 1)]) {
      await tapEdge(tester, target, dy);
      expect(tester.widget<Text>(find.text('Esri')).maxLines, lines);
    }
  });

  testWidgets('the expanded credit keeps its margin', (tester) async {
    const text =
        'Powered by Esri and a list of names long enough to wrap onto '
        'several lines on a phone, as the imagery credit does';
    tester.view
      ..physicalSize = const Size(240, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: MapAttribution(text: text)),
        ),
      ),
    );
    final target = find.byType(MapAttribution);
    final drawn = find.descendant(
      of: target,
      matching: find.byType(DecoratedBox),
    );
    double margin() => tester.getRect(drawn).top - tester.getRect(target).top;
    final collapsed = margin();

    await tester.tap(target);
    await tester.pump();

    expect(tester.getSize(drawn).height, greaterThan(44));
    expect(margin(), moreOrLessEquals(collapsed, epsilon: 0.5));
  });

  testWidgets('coming back from Register leaves no field half focused', (
    tester,
  ) async {
    await open(tester, const LoginScreen());
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    await tester.ensureVisible(find.text(en.register));
    await tester.pump();
    await tester.tap(find.text(en.register));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(en.back));
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isFalse);
  });

  for (final dy in [-21.0, 21.0]) {
    testWidgets('the Register link answers $dy px from its middle', (
      tester,
    ) async {
      await open(tester, const LoginScreen());
      await tester.ensureVisible(find.text(en.register));
      await tester.pump();

      await tapEdge(tester, find.text(en.register), dy);

      expect(find.byType(RegisterScreen), findsOneWidget);
    });
  }
}
