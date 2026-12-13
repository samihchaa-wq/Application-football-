import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';

void main() {
  testWidgets('la barre reste fine même dans un bloc de taille imposée',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [SizedBox(height: 96, child: PfLoader.inline())],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final size = tester.getSize(find.byType(LinearProgressIndicator));
    expect(size.height, 3);
    expect(size.width, lessThan(200));
  });
}
