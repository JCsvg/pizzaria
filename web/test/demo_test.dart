import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forno/cart.dart';
import 'package:forno/delivery.dart';
import 'package:forno/main.dart';
import 'package:forno/pizza.dart';
import 'package:forno/routes.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final client = MockClient((r) async => Response('[]', 200));

void screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> open(
  WidgetTester tester, {
  Key? key,
  ValueNotifier<String>? route,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Store(client, key: key, route: route, isDemo: true),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('o passo Pagamento leva a pizza da tábua', (tester) async {
    screen(tester, const Size(1366, 900));
    await open(tester);
    await tester.tap(find.text('4 Pagamento'));
    await tester.pumpAndSettle();
    expect(find.text('1 pizza na comanda'), findsOneWidget);
    expect(find.text('Escolha uma pizza para começar.'), findsNothing);
  });

  test('pedido não sai sem a cozinha e o toque repetido não reinicia', () {
    final order = DemoOrder(4600, 40, ['1 × Margherita']);
    expect(order.stage, 'Recebido');
    expect(order.progress, 0);
    order.advance();
    expect(order.stage, 'No forno');
    order.advance();
    final left = order.dispatched;
    order.advance();
    expect(order.dispatched, left);
    expect(order.stage, 'Saiu para entrega');
  });

  testWidgets('a janela de adicionais deixa trocar o tamanho', (tester) async {
    screen(tester, const Size(500, 1000));
    Line? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await showDialog<Line>(
                context: context,
                builder: (_) =>
                    Customize(demoMenu.first, initial: Line(1, {'broto'}, 1)),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Família'));
    await tester.pump();
    await tester.tap(find.textContaining('Salvar'));
    await tester.pumpAndSettle();
    expect(picked!.ids, {'familia'});
    expect(picked!.unit(demoMenu.first), 6000);
  });

  testWidgets('comanda, pedidos e pontos voltam depois de recarregar', (
    tester,
  ) async {
    screen(tester, const Size(1366, 900));
    await open(tester, key: const ValueKey(1));
    await tester.tap(find.text('Ir para o pagamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simular entrega'));
    await tester.pump(const Duration(seconds: 1));
    final saved = jsonDecode(
      (await SharedPreferences.getInstance()).getString(saveKey)!,
    );
    expect(saved['shop']['points'], 1);
    await tester.pumpWidget(const SizedBox());
    await open(tester, key: const ValueKey(2));
    await tester.tap(find.text('Fidelidade'));
    await tester.pumpAndSettle();
    expect(find.text('1 pontos'), findsOneWidget);
    await tester.tap(find.text('Meus pedidos'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Recebido · R\$ 46,00'), findsOneWidget);
    await tester.ensureVisible(find.text('Pedir de novo'));
    await tester.pump();
    await tester.tap(find.text('Pedir de novo'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('1 pizza na comanda'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('trocar de tela antes de ler o navegador não repõe a pizza', (
    tester,
  ) async {
    screen(tester, const Size(1366, 900));
    SharedPreferences.setMockInitialValues({
      saveKey: jsonEncode({
        'shop': DemoShop().json,
        'cart': [],
        'draft': {'halves': [], 'extras': [], 'quantity': 1},
      }),
    });
    final route = ValueNotifier('Cardápio');
    final slow = Completer<SharedPreferences>();
    await tester.pumpWidget(
      MaterialApp(
        home: Store(
          client,
          route: route,
          isDemo: true,
          storage: () => slow.future,
        ),
      ),
    );
    route.value = 'Fidelidade';
    await tester.pump();
    slow.complete(await SharedPreferences.getInstance());
    await tester.pumpAndSettle();
    route.value = 'Cardápio';
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma pizza ainda'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('cada tela tem endereço e o voltar troca de tela', (
    tester,
  ) async {
    screen(tester, const Size(1366, 900));
    expect(pageFor(Uri.parse('/cozinha')), 'Cozinha');
    expect(pageFor(Uri.parse('/nada')), 'Cardápio');
    final route = ValueNotifier('Cardápio');
    await open(tester, route: route);
    await tester.tap(find.text('Indicadores'));
    await tester.pumpAndSettle();
    expect(route.value, 'Indicadores');
    route.value = 'Cardápio';
    await tester.pumpAndSettle();
    expect(find.text('Monte meio a meio'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('link direto abre a tela e não quebra com nome de fora', (
    tester,
  ) async {
    screen(tester, const Size(1366, 900));
    await open(tester, route: ValueNotifier('Indicadores'));
    expect(find.text('Números desta sessão da demonstração.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final route = ValueNotifier('Favoritos');
    await open(tester, key: const ValueKey(2), route: route);
    expect(find.text('Monte meio a meio'), findsOneWidget);
    expect(route.value, 'Cardápio');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no celular o menu inteiro cabe na tela', (tester) async {
    screen(tester, const Size(390, 844));
    await open(tester);
    for (final link in ['Cozinha', 'Entregador', 'Indicadores']) {
      final rect = tester.getRect(find.text(link));
      expect(rect.right, lessThanOrEqualTo(390), reason: link);
      expect(rect.left, greaterThanOrEqualTo(0), reason: link);
    }
  });
}
