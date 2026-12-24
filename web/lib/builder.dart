import 'package:flutter/material.dart';
import 'cart.dart';
import 'pizza.dart';
import 'theme.dart';

const sizes = [
  ('broto', 'Broto', '4 fatias'),
  ('', 'Grande', '8 fatias'),
  ('familia', 'Família', '12 fatias'),
];

/// Pizza em montagem: até duas metades, tamanho, borda e adicionais.
class Draft {
  final List<int> halves = [];
  final Set<String> extras = {};
  int quantity = 1;

  bool get empty => halves.isEmpty;
  String get size => extras.contains('broto')
      ? 'broto'
      : extras.contains('familia')
      ? 'familia'
      : '';

  void clear() {
    halves.clear();
    extras.clear();
    quantity = 1;
  }

  void resize(String id) {
    extras.removeAll(['broto', 'familia']);
    if (id.isNotEmpty) extras.add(id);
  }

  static RowData? byId(List<RowData> menu, int id) =>
      menu.where((p) => p['id'] == id).firstOrNull;

  static String? halfId(RowData first, RowData second) => options(first)
      .where((o) => o['group'] == 'half' && o['photo'] == second['name'])
      .firstOrNull?['id'];

  /// Toca num sabor: entra como metade livre, sai se já estava.
  /// Com as duas preenchidas, o novo sabor troca a segunda.
  void toggle(List<RowData> menu, int id) {
    if (halves.remove(id)) return;
    if (halves.length == 2) halves.removeLast();
    halves.add(id);
    final first = byId(menu, halves.first);
    final last = byId(menu, id);
    if (halves.length == 2 && halfId(first!, last!) == null) {
      halves.removeAt(0);
    }
  }

  Line? line(List<RowData> menu) {
    if (empty) return null;
    final first = byId(menu, halves.first);
    if (first == null) return null;
    final ids = {
      for (final o in options(first))
        if (o['group'] != 'half' && extras.contains(o['id'])) o['id'] as String,
    };
    if (halves.length == 2) {
      final second = byId(menu, halves.last);
      final half = second == null ? null : halfId(first, second);
      if (half != null) ids.add(half);
    }
    return Line(first['id'], ids, quantity);
  }

  /// Recebe de volta o que a janela de borda e adicionais devolveu.
  void load(List<RowData> menu, Line value) {
    final pizza = byId(menu, value.id)!;
    final half = value.extras(pizza).where((o) => o['group'] == 'half');
    halves
      ..clear()
      ..add(value.id);
    for (final o in half) {
      final other = menu.where((p) => p['name'] == o['photo']).firstOrNull;
      if (other != null) halves.add(other['id']);
    }
    extras
      ..clear()
      ..addAll(value.ids.where((id) => !id.startsWith('half-')));
    quantity = value.quantity;
  }

  String describe() {
    final label = sizes.firstWhere((s) => s.$1 == size).$2.toLowerCase();
    return 'pizza $label${halves.length == 2 ? ', meio a meio' : ''}';
  }
}

/// Pizza redonda com borda dourada e corte tracejado entre as metades.
class PizzaPie extends StatelessWidget {
  final List<String> names;
  final double diameter;
  const PizzaPie(this.names, {super.key, required this.diameter});
  @override
  Widget build(BuildContext context) => Container(
    width: diameter,
    height: diameter,
    padding: EdgeInsets.all(diameter * .032),
    decoration: const BoxDecoration(color: crustColor, shape: BoxShape.circle),
    child: ClipOval(
      child: names.isEmpty
          ? ColoredBox(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: const Center(child: Text('Escolha um sabor')),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                photo({'name': names.first}, height: diameter, radius: 0),
                if (names.length == 2) ...[
                  ClipRect(
                    clipper: const RightSide(),
                    child: photo(
                      {'name': names.last},
                      height: diameter,
                      radius: 0,
                    ),
                  ),
                  const Center(
                    child: CustomPaint(
                      size: Size(4, double.infinity),
                      painter: _Cut(),
                    ),
                  ),
                ],
              ],
            ),
    ),
  );
}

class _Cut extends CustomPainter {
  const _Cut();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white;
    for (double y = 0; y < size.height; y += 18) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 11), paint);
    }
  }

  @override
  bool shouldRepaint(_Cut old) => false;
}

class HalfBuilder extends StatelessWidget {
  final List<RowData> menu;
  final Draft draft;
  final String? suggestion;
  final void Function(int) onFlavor;
  final void Function(String) onSize;
  final VoidCallback? onExtras, onAdd;
  final bool locked;
  const HalfBuilder({
    super.key,
    required this.menu,
    required this.draft,
    required this.onFlavor,
    required this.onSize,
    this.suggestion,
    this.onExtras,
    this.onAdd,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 900;
      final chosen = [for (final id in draft.halves) ?Draft.byId(menu, id)];
      final colors = Theme.of(context).colorScheme;
      final diameter = wide ? 440.0 : (box.maxWidth - 40).clamp(200.0, 340.0);
      final extras = chosen.isEmpty
          ? const <RowData>[]
          : [
              for (final o in options(chosen.first))
                if (draft.extras.contains(o['id']) && o['group'] != 'size') o,
            ];
      final board = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading(context, 'Monte meio a meio', wide ? 42 : 34),
          const SizedBox(height: 18),
          Center(
            child: PizzaPie([
              for (final p in chosen) p['name'],
            ], diameter: diameter),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final p in chosen)
                Flexible(
                  child: Text(
                    '${p['name']}\n${money(p['price'])}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          if (extras.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Com ${extras.map((o) => o['name']).join(', ')}',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ),
          if (!locked && chosen.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onExtras != null)
                  TextButton.icon(
                    onPressed: onExtras,
                    icon: const Icon(Icons.tune),
                    label: const Text('Borda e adicionais'),
                  ),
                if (onAdd != null)
                  TextButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar e montar outra'),
                  ),
              ],
            ),
          ],
        ],
      );
      final hasSizes = menu.any(
        (p) => options(p).any((o) => o['group'] == 'size'),
      );
      final picker = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasSizes && !locked)
            Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 12),
              child: Row(
                children: [
                  for (final (id, label, slices) in sizes) ...[
                    if (id != 'broto') const SizedBox(width: 10),
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: draft.size == id,
                        child: InkWell(
                          onTap: () => onSize(id),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                width: 2,
                                color: draft.size == id
                                    ? colors.primary
                                    : colors.surfaceContainer,
                              ),
                            ),
                            child: Text(
                              '$label\n$slices',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (menu.isEmpty) const Text('Cardápio vazio'),
          LayoutBuilder(
            builder: (_, c) {
              final two = c.maxWidth >= 500;
              return Wrap(
                spacing: 26,
                children: [
                  for (final p in menu)
                    SizedBox(
                      width: two ? (c.maxWidth - 26) / 2 : c.maxWidth,
                      child: _Flavor(
                        p,
                        half: draft.halves.indexOf(p['id']),
                        suggested: p['name'] == suggestion,
                        onTap: locked ? null : () => onFlavor(p['id']),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
      return wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: box.maxWidth * .47, child: board),
                const SizedBox(width: 46),
                Expanded(child: picker),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [board, const SizedBox(height: 16), picker],
            );
    },
  );
}

class _Flavor extends StatelessWidget {
  final RowData pizza;
  final int half;
  final bool suggested;
  final VoidCallback? onTap;
  const _Flavor(
    this.pizza, {
    required this.half,
    required this.suggested,
    this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.surfaceContainer)),
      ),
      child: Row(
        children: [
          ClipOval(
            child: SizedBox.square(
              dimension: 74,
              child: photo(pizza, height: 74, radius: 0),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (suggested)
                  Text(
                    'Sugestão da casa',
                    style: TextStyle(fontSize: 12, color: colors.secondary),
                  ),
                Text(
                  pizza['name'],
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  pizza['description'],
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  money(pizza['price']),
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            Semantics(
              label: pizza['name'],
              child: OutlinedButton(
                onPressed: onTap,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  backgroundColor: half < 0 ? null : colors.primary,
                  foregroundColor: half < 0 ? colors.primary : Colors.white,
                ),
                child: Text(half < 0 ? 'Escolher' : 'Metade ${half + 1}'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
