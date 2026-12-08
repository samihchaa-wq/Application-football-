import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_motion.dart';

Widget _app({required bool reduce, int index = 0}) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: child!,
      ),
      home: Scaffold(
        body: PfReveal(index: index, child: const Text('Karim')),
      ),
    );

double _opacity(WidgetTester tester) =>
    tester.widget<Opacity>(find.byType(Opacity).first).opacity;

void main() {
  testWidgets('l’entrée est progressive, puis complète', (tester) async {
    await tester.pumpWidget(_app(reduce: false, index: 3));
    expect(_opacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 150));
    expect(_opacity(tester), lessThan(1));
    await tester.pumpAndSettle();
    expect(_opacity(tester), 1);
  });

  testWidgets('animations réduites : contenu visible tout de suite',
      (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    expect(_opacity(tester), 1);
  });

  testWidgets('réduire les animations pendant l’entrée l’achève aussitôt',
      (tester) async {
    await tester.pumpWidget(_app(reduce: false, index: 8));
    await tester.pump(const Duration(milliseconds: 50));
    expect(_opacity(tester), lessThan(1));

    await tester.pumpWidget(_app(reduce: true, index: 8));
    expect(_opacity(tester), 1);
  });

  testWidgets('le compteur affiche directement la valeur si réduit',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const Scaffold(body: PfCountUp(value: 9)),
    ));
    expect(find.text('9'), findsOneWidget);
  });
}
