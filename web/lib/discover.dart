import 'package:flutter/material.dart';
import 'cart.dart';
import 'pizza.dart';
import 'theme.dart';

class Discovery extends StatefulWidget {
  final List<RowData> menu;
  final void Function(RowData, Line?, int) onChoice;
  final VoidCallback checkout;
  const Discovery(this.menu, this.onChoice, this.checkout, {super.key});
  @override
  State<Discovery> createState() => _Discovery();
}

class _Discovery extends State<Discovery> {
  int index = 0;
  final watch = Stopwatch()..start();
  void next(RowData item, Line? line) {
    widget.onChoice(item, line, watch.elapsedMilliseconds);
    watch.reset();
    setState(() => index++);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.menu.elementAtOrNull(index);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          children: [
            if (item != null) ...[
              const Text('Deslize para escolher ou toque para personalizar.'),
              const SizedBox(height: 16),
              Dismissible(
                key: ValueKey(item['id']),
                direction: DismissDirection.horizontal,
                background: ColoredBox(
                  color: Theme.of(context).colorScheme.secondary,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(Icons.add_shopping_cart, color: Colors.white),
                  ),
                ),
                secondaryBackground: ColoredBox(
                  color: Theme.of(context).colorScheme.primary,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Icon(Icons.close, color: Colors.white),
                  ),
                ),
                onDismissed: (d) => next(
                  item,
                  d == DismissDirection.startToEnd
                      ? Line(item['id'], {}, 1)
                      : null,
                ),
                child: Material(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  clipBehavior: Clip.antiAlias,
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    onTap: () async {
                      final line = await showDialog<Line>(
                        context: context,
                        builder: (_) => Customize(item),
                      );
                      if (mounted && line != null) next(item, line);
                    },
                    child: Column(
                      children: [
                        photo(item, height: 220),
                        Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              Text(
                                item['name'],
                                style: const TextStyle(
                                  fontSize: 34,
                                  fontFamily: condensed,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                item['description'],
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                money(item['price']),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 22,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 20,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => next(item, null),
                    icon: const Icon(Icons.west),
                    label: const Text('Passar'),
                  ),
                  FilledButton.icon(
                    onPressed: () => next(item, Line(item['id'], {}, 1)),
                    icon: const Icon(Icons.east),
                    label: const Text('Adicionar'),
                  ),
                ],
              ),
            ] else
              TextButton(
                onPressed: () {
                  watch.reset();
                  setState(() => index = 0);
                },
                child: const Text('Rever sabores'),
              ),
            TextButton(
              onPressed: widget.checkout,
              child: const Text('Ver comanda'),
            ),
          ],
        ),
      ),
    );
  }
}
