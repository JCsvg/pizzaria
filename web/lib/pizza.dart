import 'package:flutter/material.dart';
import 'cart.dart';
import 'theme.dart';

const photos = {
  'Margherita': 31596394,
  'Calabresa': 31450870,
  'Quatro queijos': 16022890,
  'Portuguesa': 845812,
  'Funghi': 9514262,
  'Napolitana': 6223177,
};

Widget photo(RowData pizza, {double height = 170, double radius = 10}) =>
    ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        "assets/${photos[pizza['name']] ?? 31596394}.jpg",
        fit: BoxFit.cover,
        width: double.infinity,
        height: height,
        semanticLabel: pizza['name'],
      ),
    );

const sizes = [
  ('broto', 'Broto', '4 fatias'),
  ('', 'Grande', '8 fatias'),
  ('familia', 'Família', '12 fatias'),
];

class SizePicker extends StatelessWidget {
  final String selected;
  final void Function(String) onPick;
  const SizePicker(this.selected, this.onPick, {super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (final (id, label, slices) in sizes) ...[
          if (id != 'broto') const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              button: true,
              selected: selected == id,
              child: InkWell(
                onTap: () => onPick(id),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      width: 2,
                      color: selected == id
                          ? colors.primary
                          : colors.surfaceContainer,
                    ),
                  ),
                  child: Text('$label\n$slices', textAlign: TextAlign.center),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class Customize extends StatefulWidget {
  final RowData pizza;
  final Line? initial;
  const Customize(this.pizza, {super.key, this.initial});
  @override
  State<Customize> createState() => _Customize();
}

class _Customize extends State<Customize> {
  late final line = Line(widget.pizza['id'], {
    ...?widget.initial?.ids,
  }, widget.initial?.quantity ?? 1);
  @override
  Widget build(BuildContext context) {
    final all = options(widget.pizza);
    final halves = all.where((o) => o['group'] == 'half');
    final half = halves.where((o) => line.ids.contains(o['id'])).firstOrNull;
    final toppings = line
        .extras(widget.pizza)
        .where((o) => o['group'] == 'topping');
    final crusts = all.where((o) => o['group'] == 'crust');
    final selected = crusts
        .where((c) => line.ids.contains(c['id']))
        .firstOrNull;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 820),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.pizza['name'],
                      style: const TextStyle(
                        fontFamily: condensed,
                        fontWeight: FontWeight.w800,
                        fontSize: 30,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (halves.isEmpty)
                        photo(widget.pizza, height: 135)
                      else ...[
                        Center(
                          child: ClipOval(
                            child: SizedBox.square(
                              dimension: 175,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  photo(widget.pizza),
                                  if (half != null)
                                    ClipRect(
                                      clipper: const RightSide(),
                                      child: photo({'name': half['photo']}),
                                    ),
                                  for (final (i, t) in toppings.indexed)
                                    for (final (x, y) in [
                                      (35, 25),
                                      (92, 65),
                                      (48, 105),
                                    ])
                                      Positioned(
                                        left: x + (i % 2) * 25.0,
                                        top: y + (i ~/ 2) * 21.0,
                                        child: Container(
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white,
                                              width: 2,
                                            ),
                                            color: switch (t['id']) {
                                              'bacon' => Colors.red.shade900,
                                              'azeitona' => Colors.black87,
                                              'cebola' => Colors.purple,
                                              _ => Colors.amber.shade100,
                                            },
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        DropdownButton<String>(
                          value: half?['id'] ?? '',
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('Um sabor'),
                            ),
                            for (final o in halves)
                              DropdownMenuItem(
                                value: o['id'],
                                child: Text(
                                  "${o['name']} · + ${money(o['price'])}",
                                ),
                              ),
                          ],
                          onChanged: (id) => setState(() {
                            line.ids.removeAll(halves.map((o) => o['id']));
                            if (id != null && id.isNotEmpty) line.ids.add(id);
                          }),
                        ),
                        const Text(
                          'Meio a meio pelo preço do sabor mais caro.',
                        ),
                      ],
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          "${widget.pizza['description']} · ${money(widget.pizza['price'])}",
                        ),
                      ),
                      if (all.any((o) => o['group'] == 'size'))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizePicker(
                            line.ids.contains('broto')
                                ? 'broto'
                                : line.ids.contains('familia')
                                ? 'familia'
                                : '',
                            (id) => setState(() {
                              line.ids.removeAll(['broto', 'familia']);
                              if (id.isNotEmpty) line.ids.add(id);
                            }),
                          ),
                        ),
                      const Text(
                        'Borda',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      RadioGroup<String>(
                        groupValue: selected?['id'] ?? '',
                        onChanged: (value) => setState(() {
                          line.ids.removeAll(crusts.map((c) => c['id']));
                          if (value != null && value.isNotEmpty)
                            line.ids.add(value);
                        }),
                        child: Column(
                          children: [
                            const RadioListTile<String>(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('Tradicional'),
                              value: '',
                              secondary: Text('Inclusa'),
                            ),
                            for (final c in crusts)
                              RadioListTile<String>(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(c['name']),
                                value: c['id'],
                                secondary: Text("+ ${money(c['price'])}"),
                              ),
                          ],
                        ),
                      ),
                      const Text(
                        'Adicionais',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      for (final o in all.where((o) => o['group'] == 'topping'))
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(o['name']),
                          secondary: Text("+ ${money(o['price'])}"),
                          value: line.ids.contains(o['id']),
                          onChanged: (checked) => setState(() {
                            if (checked == true) {
                              line.ids.add(o['id']);
                            } else {
                              line.ids.remove(o['id']);
                            }
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  IconButton(
                    tooltip: 'Diminuir',
                    onPressed: line.quantity == 1
                        ? null
                        : () => setState(() => line.quantity--),
                    icon: const Icon(Icons.remove),
                  ),
                  Text('${line.quantity}'),
                  IconButton(
                    tooltip: 'Aumentar',
                    onPressed: () => setState(() => line.quantity++),
                    icon: const Icon(Icons.add),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, line),
                    child: Text(
                      "${widget.initial == null ? 'Adicionar' : 'Salvar'} · ${money(line.unit(widget.pizza) * line.quantity)}",
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RightSide extends CustomClipper<Rect> {
  const RightSide();
  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height);
  @override
  bool shouldReclip(RightSide oldClipper) => false;
}
