import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cantina.dart';
import 'cart.dart';
import 'pizza.dart';

const demo = bool.fromEnvironment('DEMO');
final demoMenu = [
  for (final (i, name) in photos.keys.indexed)
    <String, dynamic>{
      'id': i + 1,
      'name': name,
      'price': [4200, 4600, 5200, 4900, 5400, 4400][i],
      'description': [
        'Tomate italiano, muçarela fresca e manjericão',
        'Calabresa artesanal, cebola roxa e orégano',
        'Muçarela, parmesão, gorgonzola e requeijão',
        'Presunto, ovos, cebola, ervilha e azeitonas',
        'Cogumelos salteados e tomilho',
        'Tomate em rodelas, parmesão e alho',
      ][i],
      'extras': [
        for (final (id, label, price, group) in [
          ('cheddar', 'Borda de cheddar', 900, 'crust'),
          ('requeijao', 'Borda de requeijão', 800, 'crust'),
          ('bacon', 'Bacon crocante', 650, 'topping'),
          ('mucarela', 'Muçarela extra', 550, 'topping'),
          ('azeitona', 'Azeitonas', 300, 'topping'),
          ('cebola', 'Cebola roxa', 250, 'topping'),
        ])
          <String, dynamic>{
            'id': id,
            'name': label,
            'price': price,
            'group': group,
          },
      ],
    },
];

class DemoOrder {
  final DateTime started = DateTime.now();
  final int total, seconds;
  final List<String> messages = [];
  final List<String> receipt;
  DemoOrder(this.total, this.seconds, this.receipt);
  double get progress =>
      (DateTime.now().difference(started).inMilliseconds / 1000 - 5) / seconds;
  String get stage => progress < 0
      ? 'Em preparo'
      : progress < 1
      ? 'Saiu para entrega'
      : 'Entregue';
}

class DemoShop {
  final orders = <DemoOrder>[];
  final sold = <String, int>{};
  int skipped = 0, added = 0, edited = 0, viewMs = 0;
  int traffic = 40;
  void checkout(Cart cart) {
    if (cart.lines.isEmpty) return;
    final receipt = <String>[];
    for (final line in cart.lines) {
      final p = demoMenu.firstWhere((p) => p['id'] == line.id);
      final String name = p['name'];
      sold[name] = (sold[name] ?? 0) + line.quantity;
      if (line.ids.isNotEmpty) edited += line.quantity;
      receipt.add(
        '${line.quantity} × $name ${line.extras(p).map((x) => x["name"]).join(", ")}',
      );
    }
    orders.insert(0, DemoOrder(cart.total(demoMenu), traffic, receipt));
    cart.lines.clear();
  }

  Widget report() {
    final sales = sold.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final viewed = skipped + added;
    final total = orders.fold<int>(0, (s, o) => s + o.total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('DEMONSTRAÇÃO · SESSÃO ATUAL', style: labelStyle),
        const SizedBox(height: 20),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final (key, value) in [
              ('Pedidos', '${orders.length}'),
              ('Faturamento', money(total)),
              (
                'Ticket médio',
                money(orders.isEmpty ? 0 : total ~/ orders.length),
              ),
              ('Pizzas personalizadas', '$edited'),
              ('Cartões ignorados', '$skipped'),
              ('Adições pelo Descobrir', '$added'),
              (
                'Tempo por cartão',
                viewed == 0
                    ? 'Sem dados'
                    : '${(viewMs / viewed / 1000).toStringAsFixed(1)} s',
              ),
            ])
              Container(
                width: 242,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: basil,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(key, style: const TextStyle(color: paper)),
                    Text(
                      value,
                      style: const TextStyle(
                        color: paper,
                        fontSize: 28,
                        fontFamily: 'DMSerif',
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        const Text(
          'Sabores mais pedidos',
          style: TextStyle(fontFamily: 'DMSerif', fontSize: 26, color: basil),
        ),
        if (sales.isEmpty) const Text('Nenhum pedido nesta sessão.'),
        for (final row in sales)
          ListTile(
            title: Text(row.key),
            trailing: Text(row.value.toString()),
            subtitle: LinearProgressIndicator(
              value: row.value / sales.first.value,
              color: tomato,
            ),
          ),
      ],
    );
  }
}

class Tracking extends StatefulWidget {
  final DemoOrder order;
  const Tracking(this.order, {super.key});
  @override
  State<Tracking> createState() => _Tracking();
}

class _Tracking extends State<Tracking> {
  final message = TextEditingController();
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(milliseconds: 80), (t) {
      setState(() {});
      if (widget.order.progress >= 1) t.cancel();
    });
  }

  @override
  void dispose() {
    timer.cancel();
    message.dispose();
    super.dispose();
  }

  void send() {
    final body = message.text.trim();
    if (body.isEmpty) return;
    setState(() {
      widget.order.messages.add('Você · $body');
      widget.order.messages.add(
        'Atendimento automático · ${widget.order.stage}',
      );
      message.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final t = o.progress.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${o.stage} · ${money(o.total)}',
          style: const TextStyle(
            color: basil,
            fontFamily: 'DMSerif',
            fontSize: 28,
          ),
        ),
        Text(o.receipt.join('\n')),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: LayoutBuilder(
            builder: (_, c) {
              final w = c.maxWidth;
              const h = 250.0;
              final path = Path()
                ..moveTo(w * .09, 195)
                ..lineTo(w * .36, 195)
                ..lineTo(w * .36, 115)
                ..lineTo(w * .69, 115)
                ..lineTo(w * .69, 55)
                ..lineTo(w * .91, 55);
              final metric = path.computeMetrics().first;
              final pos = metric
                  .getTangentForOffset(metric.length * t)!
                  .position;
              return SizedBox(
                height: h,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _Streets(path)),
                    ),
                    Positioned(
                      left: w * .09 - 15,
                      top: 150,
                      child: const Icon(
                        Icons.local_pizza,
                        color: tomato,
                        size: 30,
                      ),
                    ),
                    Positioned(
                      left: w * .91 - 15,
                      top: 12,
                      child: const Icon(Icons.home, color: basil, size: 30),
                    ),
                    Positioned(
                      left: pos.dx - 18,
                      top: pos.dy - 18,
                      child: const CircleAvatar(
                        radius: 18,
                        backgroundColor: tomato,
                        child: Icon(Icons.delivery_dining, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        Text(
          'Trajeto simulado · ${o.seconds ~/ 2} min em ${o.seconds} s · ${((1 - t) * o.seconds).ceil()} s restantes',
        ),
        const SizedBox(height: 18),
        const Text(
          'Chat simulado',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        for (final m in o.messages) Text(m),
        TextField(
          controller: message,
          onSubmitted: (_) => send(),
          decoration: InputDecoration(
            hintText: 'Mensagem',
            suffixIcon: IconButton(
              onPressed: send,
              icon: const Icon(Icons.send),
            ),
          ),
        ),
      ],
    );
  }
}

class _Streets extends CustomPainter {
  final Path path;
  _Streets(this.path);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xffe2dfc8), BlendMode.src);
    final brush = Paint()
      ..color = Colors.white
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;
    for (double y = 15; y < size.height; y += 40)
      canvas.drawLine(Offset(0, y), Offset(size.width, y), brush);
    for (double x = 0; x < size.width; x += math.max(54, size.width / 10))
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), brush);
    canvas.drawPath(
      path,
      brush
        ..color = basil
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Streets old) => false;
}
