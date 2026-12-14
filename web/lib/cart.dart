typedef RowData = Map<String, dynamic>;
String money(int cents) =>
    'R\$ ${(cents / 100).toStringAsFixed(2).replaceAll(".", ",")}';

class Cart {
  final counts = <int, int>{};
  void change(int id, int delta) {
    counts[id] = (counts[id] ?? 0) + delta;
    if (counts[id]! <= 0) counts.remove(id);
  }

  int total(List<RowData> menu) => menu.fold<int>(
    0,
    (sum, p) => sum + (p['price'] as int) * (counts[p['id']] ?? 0),
  );
  List<RowData> get items => [
    for (final e in counts.entries) {'pizza_id': e.key, 'quantity': e.value},
  ];
  bool repeat(List items, List<RowData> menu) {
    counts.clear();
    var skipped = false;
    for (final i in items) {
      if (menu.any((p) => p['id'] == i['pizza_id'])) {
        change(i['pizza_id'], i['quantity']);
      } else {
        skipped = true;
      }
    }
    return skipped;
  }
}
