import 'package:forno/cart.dart';
import 'package:forno/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart';

void main() {
  test('separa combinações e recalcula o favorito com o preço atual', () {
    final cart = Cart();
    final pizza = <String, dynamic>{
      'id': 1,
      'price': 4200,
      'extras': [
        {'id': 'bacon', 'price': 650},
      ],
    };
    cart.add(Line(1, {}, 1));
    cart.add(Line(1, {'bacon'}, 1));
    cart.add(Line(1, {'bacon'}, 1));
    expect(cart.lines.length, 2);
    expect(cart.total([pizza]), 13900);
    expect(cart.items.last['extra_ids'], ['bacon']);
    cart.repeat(
      [
        {
          'pizza_id': 1,
          'quantity': 1,
          'extras': [
            {'id': 'bacon', 'price': 100},
          ],
        },
      ],
      [pizza],
    );
    expect(cart.total([pizza]), 4850);
  });
  test('repetir usa preços atuais e ignora sabores retirados', () {
    final cart = Cart();
    final menu = <RowData>[
      {'id': 1, 'price': 4125},
    ];
    expect(
      cart.repeat([
        {'pizza_id': 1, 'quantity': 2},
        {'pizza_id': 2, 'quantity': 1},
      ], menu),
      isTrue,
    );
    expect(money(cart.total(menu)), 'R\$ 82,50');
    cart.change(cart.lines.single, -2);
    expect(cart.items, isEmpty);
  });
  testWidgets('exibe cardápio e valida login vazio', (tester) async {
    final client = MockClient(
      (r) async => Response(
        r.url.path.endsWith('pizzas')
            ? '[{"id":1,"name":"Roma","description":"Tomate","price":4200}]'
            : '[]',
        200,
      ),
    );
    await tester.pumpWidget(MaterialApp(home: Store(client)));
    await tester.pumpAndSettle();
    expect(find.text('Roma'), findsOneWidget);
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Preencha este campo'), findsNWidgets(2));
  });
  testWidgets('abre a comanda pelo atalho no celular', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient(
      (r) async => Response(
        r.url.path.endsWith('pizzas')
            ? '[{"id":1,"name":"Calabresa","description":"Cebola","price":4600}]'
            : '[]',
        200,
      ),
    );
    await tester.pumpWidget(MaterialApp(home: Store(client)));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Montar por'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Adicionar ·'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Ver comanda'));
    await tester.pumpAndSettle();
    expect(find.text('Sua comanda').hitTestable(), findsOneWidget);
    expect(find.textContaining(r'Ver comanda  ·  R$ 46,00'), findsOneWidget);
  });
}
