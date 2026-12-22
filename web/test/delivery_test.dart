import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forno/delivery.dart';
import 'package:forno/discover.dart';
import 'package:forno/cart.dart';

void main() {
  test('guarda comanda, extras e vendas mesmo após limpar carrinho', () {
    final cart = Cart()..add(Line(1, {'bacon'}, 2));
    final shop = DemoShop()
      ..checkout(cart)
      ..checkout(cart);
    expect(cart.lines, isEmpty);
    expect(shop.orders.single.total, 9700);
    expect(shop.sold['Margherita'], 2);
    expect(shop.edited, 2);
    expect(shop.orders.single.receipt.first, contains('Bacon'));
  });
  testWidgets('deslizar para esquerda ignora e direita adiciona', (
    tester,
  ) async {
    final picked = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Discovery(demoMenu, (p, line, ms) {
            if (line != null) picked.add(line.id);
          }, () {}),
        ),
      ),
    );
    for (final delta in [-420.0, 420.0]) {
      await tester.drag(find.byType(Dismissible), Offset(delta, 0));
      await tester.pumpAndSettle();
    }
    expect(picked, [2]);
  });
  testWidgets('simulação permite acompanhar e conversar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Tracking(DemoOrder(4200, 20, ['Margherita']))),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Olá');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    expect(find.text('Você · Olá'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
