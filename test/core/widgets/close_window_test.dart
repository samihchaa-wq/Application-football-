import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/widgets/close_window.dart';

class _SavingDialog extends StatelessWidget {
  const _SavingDialog(this.answer);

  final Future<void> answer;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Saisie'),
        actions: [
          TextButton(
            onPressed: () async {
              await answer;
              if (context.mounted) closeWindow(context, true);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      );
}

void main() {
  late Completer<void> server;
  late List<Object?> results;

  Future<void> openAndSave(WidgetTester tester) async {
    server = Completer<void>();
    results = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => Scaffold(
                  body: Builder(
                    builder: (context) => TextButton(
                      onPressed: () async => results.add(
                        await showDialog<bool>(
                          context: context,
                          builder: (_) => _SavingDialog(server.future),
                        ),
                      ),
                      child: const Text('Page'),
                    ),
                  ),
                ),
              ),
            ),
            child: const Text('Page du dessous'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Page du dessous'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Page'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
  }

  testWidgets('la réponse du serveur ferme la fenêtre', (tester) async {
    await openAndSave(tester);
    server.complete();
    await tester.pumpAndSettle();
    expect(find.text('Saisie'), findsNothing);
    expect(find.text('Page'), findsOneWidget);
    expect(results, [true]);
  });

  // La réponse arrive pendant que la fenêtre, fermée à la main, disparaît.
  testWidgets('une fenêtre déjà fermée ne ferme pas la page', (tester) async {
    await openAndSave(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('Saisie'), findsOneWidget);
    server.complete();
    await tester.pumpAndSettle();
    expect(find.text('Saisie'), findsNothing);
    expect(find.text('Page'), findsOneWidget);
    expect(results, [null]);
  });
}
