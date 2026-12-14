import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:vega_flutter/home.dart';
import 'package:vega_flutter/link.dart';
import 'package:vega_flutter/main.dart';

void main() {
  for (final size in [const Size(1600, 720), const Size(720, 1600)]) {
    testWidgets('el botón de dormir del dock llega a Kotlin $size', (tester) async {
      final calls = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('vega/ui'), (c) async {
        calls.add(c.arguments);
        return null;
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final link = Link()
        ..set({
          'clock': '21:48',
          'date': 'Lunes 14 dic',
          'mood': 'IDLE',
          'linked': true,
          'pcLink': true,
          'canAct': true,
          'safe': size.width > size.height ? [0, 0, 47, 0] : [0, 37, 0, 0],
          'settings': {'standby': true},
          'camera': {'available': true, 'on': false},
          'quick': [],
          'night': true,
        });
      await tester.pumpWidget(LiquidGlassWidgets.wrap(child: VegaApp(link: link)));
      await tester.pump(const Duration(milliseconds: 500));
      // Saca el dock: deslizar hacia arriba desde abajo.
      final h = size.height / 2;
      await tester.flingFrom(Offset(size.width / 4, h - 10), const Offset(0, -200), 800);
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final moon = find.byWidgetPredicate((w) => w is CircleButton && w.icon == 'sleep');
      expect(moon, findsOneWidget);
      await tester.tap(moon, warnIfMissed: true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(calls.any((c) => c.toString().contains('sleep')), isTrue);
    });
  }
}
