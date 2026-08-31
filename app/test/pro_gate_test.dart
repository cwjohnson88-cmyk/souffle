import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:souffle/entitlement.dart';
import 'package:souffle/store.dart';
import 'package:souffle/ui/events_screen.dart';
import 'package:souffle/ui/pro_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });

  group('the gate', () {
    test('a fresh install is free', () {
      expect(store.isPro, isFalse);
      expect(locked(Feature.catering), isTrue);
      expect(locked(Feature.clients), isTrue);
    });

    test('granting Pro unlocks every gated feature', () {
      store.grantPro(const Entitlement.license('KEY-123'));
      expect(store.isPro, isTrue);
      for (final f in Feature.values) {
        expect(locked(f), isFalse, reason: '$f should be unlocked with Pro');
      }
    });

    test('the entitlement survives a reload', () async {
      store.grantPro(const Entitlement.license('KEY-123'));
      await store.load(); // re-read from the same mock prefs
      expect(store.isPro, isTrue);
      expect(store.proSource, ProSource.license);
    });

    test('a desktop licence remembers its activation instance', () async {
      store.grantPro(
          const Entitlement.license('KEY-123', instanceId: 'inst_9'));
      await store.load();
      expect(store.proSource, ProSource.license);
      expect(store.entitlement.instanceId, 'inst_9');
    });

    // Guards against a feature silently dropping out of the gate (an omission
    // from proFeatures un-gates it). Every business feature must be Pro.
    test('every business feature stays behind the gate', () {
      for (final f in Feature.values) {
        expect(proFeatures.contains(f), isTrue, reason: '$f must be Pro');
        expect(locked(f), isTrue, reason: '$f must be locked for a free user');
      }
    });

    test('clearing Pro returns to free', () {
      store.grantPro(const Entitlement.play());
      expect(store.isPro, isTrue);
      store.clearPro();
      expect(store.isPro, isFalse);
      expect(locked(Feature.clients), isTrue);
    });
  });

  group('ensurePro', () {
    testWidgets('a locked feature opens the paywall', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => ElevatedButton(
            onPressed: () => ensurePro(c, Feature.catering),
            child: const Text('go'),
          ),
        ),
      ));
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(find.text('Maybe later'), findsOneWidget);
    });

    testWidgets('with Pro, the guard passes and shows no sheet', (t) async {
      store.grantPro(const Entitlement.license('KEY-123'));
      bool? allowed;
      await t.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => ElevatedButton(
            onPressed: () async => allowed = await ensurePro(c, Feature.catering),
            child: const Text('go'),
          ),
        ),
      ));
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      expect(allowed, isTrue);
      expect(find.text('Maybe later'), findsNothing);
    });
  });

  group('the Catering tab', () {
    testWidgets('is locked for free and live once Pro is granted', (t) async {
      await t.pumpWidget(const MaterialApp(home: CateringTab()));
      await t.pumpAndSettle();
      // Free: the upsell stands in for the real screen.
      expect(find.text('Run your catering business.'), findsOneWidget);
      expect(find.byType(EventsScreen), findsNothing);

      store.grantPro(const Entitlement.license('KEY-123'));
      await t.pumpAndSettle();
      // Pro: the real screen, no upsell — no restart needed.
      expect(find.text('Run your catering business.'), findsNothing);
      expect(find.byType(EventsScreen), findsOneWidget);
    });
  });

  // costingEngine was the leak class found in the sibling app; assert Soufflé's
  // costing feature routes to the paywall when free too.
  testWidgets('the costing feature routes to the paywall when free', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (c) => ElevatedButton(
          onPressed: () => ensurePro(c, Feature.costingEngine),
          child: const Text('cost'),
        ),
      ),
    ));
    await t.tap(find.text('cost'));
    await t.pumpAndSettle();
    expect(find.text('Maybe later'), findsOneWidget);
  });
}
