typedef RowData = Map<String, dynamic>;
String money(int cents) =>
    'R\$ ${(cents / 100).toStringAsFixed(2).replaceAll(".", ",")}';

List<RowData> options(RowData item) => List<RowData>.from(item['extras'] ?? []);
String additions(RowData item) =>
    options(item).map((o) => o['name']).join(' + ');

// A mesma pizza com outra borda ocupa uma linha independente.
class Line {
  final int id;
  final Set<String> ids;
  int quantity;
  Line(this.id, this.ids, this.quantity);
  factory Line.fromJson(Map json) => Line(json['pizza_id'], {
    ...List<String>.from(json['extra_ids']),
  }, json['quantity']);

  List<RowData> extras(RowData pizza) =>
      options(pizza).where((o) => ids.contains(o['id'])).toList();
  int unit(RowData pizza) => extras(
    pizza,
  ).fold<int>(pizza['price'], (sum, o) => sum + (o['price'] as int));
  RowData get json => {
    'pizza_id': id,
    'quantity': quantity,
    'extra_ids': ids.toList(),
  };
}

class Cart {
  final lines = <Line>[];
  void add(Line line) {
    for (final existing in lines) {
      if (existing.id == line.id &&
          existing.ids.length == line.ids.length &&
          existing.ids.containsAll(line.ids)) {
        existing.quantity += line.quantity;
        return;
      }
    }
    lines.add(line);
  }

  void change(Line line, int delta) {
    line.quantity += delta;
    if (line.quantity <= 0) lines.remove(line);
  }

  int total(List<RowData> menu) => lines.fold<int>(0, (sum, line) {
    final pizza = menu.firstWhere((p) => p['id'] == line.id);
    return sum + line.unit(pizza) * line.quantity;
  });
  List<RowData> get items => lines.map((line) => line.json).toList();
  bool repeat(List items, List<RowData> menu) {
    lines.clear();
    var skipped = false;
    for (final i in items) {
      final line = Line(
        i['pizza_id'],
        options(i).map<String>((e) => e['id']).toSet(),
        i['quantity'],
      );
      if (available(line, menu)) {
        add(line);
      } else {
        skipped = true;
      }
    }
    return skipped;
  }

  bool available(Line line, List<RowData> menu) => menu.any(
    (p) => p['id'] == line.id && line.extras(p).length == line.ids.length,
  );
}
