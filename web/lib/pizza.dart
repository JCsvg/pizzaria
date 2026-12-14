import 'package:flutter/material.dart';
import 'cart.dart';

const photos = {
  'Margherita': 31596394,
  'Calabresa': 31450870,
  'Quatro queijos': 16022890,
  'Portuguesa': 845812,
  'Funghi': 9514262,
  'Napolitana': 6223177,
};

Widget photo(RowData pizza, {double height = 170}) => ClipRRect(
  borderRadius: BorderRadius.circular(4),
  child: Image.asset(
    "assets/${photos[pizza['name']] ?? 31596394}.jpg",
    fit: BoxFit.cover,
    width: double.infinity,
    height: height,
    semanticLabel: pizza['name'],
  ),
);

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
    final crusts = all.where((o) => o['group'] == 'crust');
    final selected = crusts
        .where((c) => line.ids.contains(c['id']))
        .firstOrNull;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      backgroundColor: const Color(0xfffff0df),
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
                        fontFamily: "DMSerif",
                        fontSize: 28,
                        color: Color(0xff154732),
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
                      photo(widget.pizza, height: 135),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          "${widget.pizza['description']} · ${money(widget.pizza['price'])}",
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
