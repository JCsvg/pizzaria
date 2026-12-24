import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'cart.dart';
import 'pizza.dart';
import 'theme.dart';

const demo = bool.fromEnvironment('DEMO');
const prices = [4200, 4600, 5200, 4900, 5400, 4400];
const zones = [
  'Noroeste',
  'Norte',
  'Nordeste',
  'Oeste',
  'Centro',
  'Leste',
  'Sudoeste',
  'Sul',
  'Sudeste',
];
final demoMenu = [
  for (final (i, name) in photos.keys.indexed)
    <String, dynamic>{
      'id': i + 1,
      'name': name,
      'price': prices[i],
      'description': [
        'Tomate italiano, muçarela fresca e manjericão',
        'Calabresa artesanal, cebola roxa e orégano',
        'Muçarela, parmesão, gorgonzola e requeijão',
        'Presunto, ovos, cebola, ervilha e azeitonas',
        'Cogumelos salteados e tomilho',
        'Tomate em rodelas, parmesão e alho',
      ][i],
      'extras': [
        for (final (j, other) in photos.keys.indexed)
          if (j != i)
            <String, dynamic>{
              'id': 'half-$j',
              'group': 'half',
              'name': 'Meia $other',
              'photo': other,
              'price': math.max(0, prices[j] - prices[i]),
            },
        for (final (id, label, price, group) in [
          ('broto', 'Tamanho broto', -1400, 'size'),
          ('familia', 'Tamanho família', 1800, 'size'),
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
  final int zone;
  DateTime? dispatched;
  bool done = false;
  DemoOrder(this.total, this.seconds, this.receipt, {this.zone = 4});
  void dispatch() {
    dispatched = DateTime.now();
  }

  double get progress => done
      ? 1
      : (DateTime.now().difference(dispatched ?? started).inMilliseconds /
                    1000 -
                (dispatched == null ? 5 : 0)) /
            seconds;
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
  int traffic = 40, zone = 4, points = 0, variant = 0;
  bool redeem = false;
  final impressions = [1, 0], conversions = [0, 0];
  int discount(Cart cart) =>
      redeem && points >= 10 && cart.lines.isNotEmpty ? 1000 : 0;
  void visit() {
    variant = 1 - variant;
    impressions[variant]++;
  }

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
    final off = discount(cart);
    if (off > 0) {
      points -= 10;
      receipt.add('Fidelidade · desconto de ${money(off)}');
    }
    points += cart.lines.fold<int>(0, (sum, line) => sum + line.quantity);
    redeem = false;
    orders.insert(
      0,
      DemoOrder(cart.total(demoMenu) - off, traffic, receipt, zone: zone),
    );
    cart.lines.clear();
  }

  Widget operations(bool kitchen, VoidCallback refresh) => Builder(
    builder: (context) {
      final colors = Theme.of(context).colorScheme;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (orders.isEmpty)
            const Text('Faça um pedido no Cardápio para começar.'),
          for (final (i, o) in orders.indexed)
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: colors.primary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Text(
                      '#${orders.length - i} · ${zones[o.zone]} · ${o.stage}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontFamily: condensed,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Text(o.receipt.join('\n')),
                        if (kitchen && o.progress < 0)
                          FilledButton(
                            onPressed: () {
                              o.dispatch();
                              refresh();
                            },
                            child: const Text('Liberar para entrega'),
                          ),
                        if (!kitchen && o.progress >= 0 && o.progress < 1)
                          FilledButton(
                            onPressed: () {
                              o.done = true;
                              refresh();
                            },
                            child: const Text('Confirmar entrega'),
                          ),
                        if (!kitchen && o.progress < 0)
                          const Text('Aguardando a cozinha.'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget report() => Builder(builder: _report);

  Widget _report(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sales = sold.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final viewed = skipped + added;
    final total = orders.fold<int>(0, (s, o) => s + o.total);
    final areas = [
      for (int z = 0; z < 9; z++) orders.where((o) => o.zone == z).length,
    ];
    final peak = areas.reduce(math.max);
    final recent = [
      for (int d = 0; d < 7; d++)
        [21, 19, 23, 27, 30, 35, 24][d] + (d == 6 ? orders.length : 0),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Números desta sessão da demonstração.'),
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
                  color: colors.surfaceContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(key, style: TextStyle(color: colors.onSurfaceVariant)),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 32,
                        fontFamily: condensed,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        heading(context, 'Pedidos por região'),
        LayoutBuilder(
          builder: (_, b) => Wrap(
            children: [
              for (final (i, value) in areas.indexed)
                Container(
                  width: b.maxWidth / 3,
                  padding: const EdgeInsets.all(8),
                  color: Color.lerp(
                    colors.surface,
                    colors.primary,
                    .08 + .58 * value / math.max(1, peak),
                  ),
                  child: Text('${zones[i]} · $value'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        heading(context, 'Demanda, média móvel de 7 dias'),
        Text(
          'Histórico simulado + sessão atual: ${recent.join(" · ")}. Próximo dia: ${(recent.reduce((a, b) => a + b) / 7).round()} pedidos.',
        ),
        const SizedBox(height: 20),
        heading(context, 'Teste A/B do destaque'),
        for (int i = 0; i < 2; i++)
          Text(
            '${i == 0 ? "A · Calabresa" : "B · Margherita"} · ${conversions[i]} cliques em ${impressions[i]} visitas',
          ),
        const Text(
          'A sugestão da casa alterna a cada visita. Clique é escolher o sabor sugerido.',
        ),
        const SizedBox(height: 20),
        heading(context, 'Sabores mais pedidos'),
        if (sales.isEmpty) const Text('Nenhum pedido nesta sessão.'),
        for (final row in sales)
          ListTile(
            title: Text(row.key),
            trailing: Text(row.value.toString()),
            subtitle: LinearProgressIndicator(
              value: row.value / sales.first.value,
              color: colors.primary,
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
            fontFamily: condensed,
            fontWeight: FontWeight.w800,
            fontSize: 32,
          ),
        ),
        Text(o.receipt.join('\n')),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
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
                      child: CustomPaint(
                        painter: _Streets(path, Theme.of(context).colorScheme),
                      ),
                    ),
                    Positioned(
                      left: w * .09 - 15,
                      top: 150,
                      child: Icon(
                        Icons.local_pizza,
                        color: Theme.of(context).colorScheme.primary,
                        size: 30,
                      ),
                    ),
                    Positioned(
                      left: w * .91 - 15,
                      top: 12,
                      child: Icon(
                        Icons.home,
                        color: Theme.of(context).colorScheme.secondary,
                        size: 30,
                      ),
                    ),
                    Positioned(
                      left: pos.dx - 18,
                      top: pos.dy - 18,
                      child: CircleAvatar(
                        radius: 18,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: const Icon(
                          Icons.delivery_dining,
                          color: Colors.white,
                        ),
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
  final ColorScheme colors;
  _Streets(this.path, this.colors);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(colors.surfaceContainer, BlendMode.src);
    final brush = Paint()
      ..color = colors.surface
      ..strokeWidth = 7
      ..style = PaintingStyle.stroke;
    for (double y = 15; y < size.height; y += 40)
      canvas.drawLine(Offset(0, y), Offset(size.width, y), brush);
    for (double x = 0; x < size.width; x += math.max(54, size.width / 10))
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), brush);
    canvas.drawPath(
      path,
      brush
        ..color = colors.secondary
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_Streets old) => old.colors != colors;
}
