import 'dart:ui' as ui;

import 'package:aura_coffee/core/widgets/aura_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester,
      {bool dark = true, bool reduce = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: const RepaintBoundary(
        key: ValueKey('shot'),
        child: AuraBackground(child: SizedBox.expand()),
      ),
    ));
    await tester.runAsync(AuraBackground.load);
    await tester.pump();
  }

  Future<List<int>> pixels(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')));
    return (await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 0.25);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return data!.buffer.asUint8List().toList();
    }))!;
  }

  Future<void> play(WidgetTester tester, int seconds) async {
    for (int i = 0; i < seconds * 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('the shader compiles', (tester) async {
    expect(await tester.runAsync(AuraBackground.load), isNotNull);
  });

  for (final dark in [true, false]) {
    testWidgets('moves, and stays calm enough to read on (dark: $dark)',
        (tester) async {
      await show(tester, dark: dark);
      final first = await pixels(tester);
      await play(tester, 6);
      expect(await pixels(tester), isNot(first));

      var low = 255.0, high = 0.0;
      for (int i = 0; i < first.length; i += 4) {
        final luma =
            0.2126 * first[i] + 0.7152 * first[i + 1] + 0.0722 * first[i + 2];
        if (luma < low) low = luma;
        if (luma > high) high = luma;
      }
      // Not one flat colour…
      expect(high - low, greaterThan(12));
      // …but dark stays dark and light stays light behind the text.
      if (dark) {
        expect(high, lessThan(110));
      } else {
        expect(low, greaterThan(150));
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('reduced motion draws a still frame and no ticker',
      (tester) async {
    await show(tester, reduce: true);
    final first = await pixels(tester);
    expect(tester.hasRunningAnimations, isFalse);
    await play(tester, 2);
    expect(await pixels(tester), first);
  });

  testWidgets('follows the pointer without rebuilding its child',
      (tester) async {
    var builds = 0;
    await tester.pumpWidget(MaterialApp(
      home: AuraBackground(
        child: Builder(builder: (_) {
          builds++;
          return const SizedBox.expand();
        }),
      ),
    ));
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(10, 10));
    final before = builds;
    for (int i = 0; i < 20; i++) {
      await mouse.moveTo(Offset(20.0 + i * 20, 200));
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(builds, before);
    expect(tester.takeException(), isNull);
    await mouse.removePointer();
  });
}
