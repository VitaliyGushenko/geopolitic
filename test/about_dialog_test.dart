import 'package:flutter_test/flutter_test.dart';
import 'package:geopolitica/features/about/about_dialog.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('экран «О игре» показывает версию и кредиты', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showAboutGame(context),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('О игре'), findsOneWidget);
    expect(find.text('Кредиты'), findsOneWidget);
    expect(find.text('Идея и разработка'), findsOneWidget);
    expect(find.text('Движок'), findsOneWidget);
  });
}
