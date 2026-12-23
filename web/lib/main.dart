import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'cart.dart';
import 'cantina.dart';
import 'pizza.dart';
import 'discover.dart';
import 'delivery.dart';

const stages = {
  'confirmed': 'Confirmado',
  'preparing': 'Em preparo',
  'ready': 'Pronto',
  'picked_up': 'Retirado',
  'cancelled': 'Cancelado',
};

const base = String.fromEnvironment(
  'API',
  defaultValue: 'http://localhost:3101/api/v1',
);
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: houseTheme(),
    home: Store(http.Client()),
  ),
);

class Store extends StatefulWidget {
  final http.Client client;
  const Store(this.client, {super.key});
  @override
  State<Store> createState() => _Store();
}

class _Store extends State<Store> {
  final cart = Cart();
  final shop = DemoShop();
  String token = '', page = 'Cardápio', filter = '', email = '';
  RowData? user;
  List<RowData> menu = [], slots = [], rows = [];
  int? slot;
  Timer? timer;
  bool loading = true, busy = false;
  String? failure;
  bool get team => ['staff', 'admin'].contains(user?['role']);
  bool get admin => user?['role'] == 'admin';
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!demo && ['Cozinha', 'Pedidos'].contains(page) && !busy) refresh();
      if (demo && ['Cozinha', 'Entregador'].contains(page) && mounted)
        setState(() {});
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void tell(String s) {
    if (mounted)
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(s)));
  }

  Future<dynamic> api(
    String path, [
    String method = 'GET',
    RowData? data,
  ]) async {
    final req = http.Request(method, Uri.parse('$base/$path'));
    req.headers['Content-Type'] = 'application/json';
    if (token.isNotEmpty) req.headers['Authorization'] = 'Bearer $token';
    if (data != null) req.body = jsonEncode(data);
    final res = await http.Response.fromStream(
      await widget.client.send(req).timeout(const Duration(seconds: 10)),
    );
    if (res.statusCode == 204) return null;
    final value = jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode >= 400) {
      if (res.statusCode == 401) {
        token = '';
        user = null;
        page = 'Cardápio';
      }
      if (res.statusCode == 409) slot = null;
      throw value['error']['message'];
    }
    return value;
  }

  Future<List<RowData>> list(String path) async =>
      List<RowData>.from(await api(path));
  Future<void> refresh() async {
    if (demo) {
      setState(() {
        menu = demoMenu;
        loading = false;
      });
      return;
    }
    final current = page;
    try {
      final result = await list(switch (current) {
        'Pedidos' => 'me/orders',
        'Favoritos' => 'me/favorites',
        'Cozinha' => 'staff/orders?status=$filter',
        'Pizzas' => 'admin/pizzas',
        'Equipe' => 'admin/users',
        'Horários' => 'admin/pickup_slots',
        _ => 'pizzas',
      });
      if (page != current) return;
      if (current == 'Cardápio') {
        menu = result;
        final count = cart.lines.length;
        cart.lines.removeWhere((line) => !cart.available(line, menu));
        if (cart.lines.length < count)
          tell('Um sabor ou adicional indisponível foi removido.');
        slots = await list('pickup_slots');
        if (!slots.any((s) => s['id'] == slot && s['remaining'] > 0))
          slot = null;
      } else {
        rows = result;
      }
      failure = null;
    } catch (e) {
      failure = e.toString();
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> act(Future<void> Function() action) async {
    if (busy) return;
    busy = true;
    try {
      await action();
    } catch (e) {
      tell(e.toString());
    }
    await refresh();
    busy = false;
  }

  void go(String target) {
    if (!demo && !['Cardápio', 'Descobrir'].contains(target) && user == null) {
      login();
      return;
    }
    setState(() {
      if (demo && target == 'Cardápio') shop.visit();
      page = target;
      rows = [];
      loading = true;
    });
    refresh();
  }

  Future<RowData?> form(
    String title,
    Map<String, String> fields, [
    RowData initial = const {},
  ]) async {
    final key = GlobalKey<FormState>();
    final data = <String, dynamic>{};
    return showDialog<RowData>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in fields.entries)
                  TextFormField(
                    initialValue: initial[f.key]?.toString() ?? '',
                    decoration: InputDecoration(labelText: f.value),
                    obscureText: f.key == 'password',
                    validator: (s) => s!.trim().isEmpty && f.key != 'nickname'
                        ? 'Preencha este campo'
                        : f.key == 'password' && s.length < 8
                        ? 'Mínimo de 8 caracteres'
                        : null,
                    onSaved: (v) => data[f.key] = v,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                key.currentState!.save();
                Navigator.pop(ctx, data);
              }
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  Future<void> login([bool signup = false]) async {
    final data = await form(
      signup ? 'Criar conta' : 'Entrar',
      {
        if (signup) ...{'name': 'Nome', 'phone': 'Telefone'},
        'email': 'E-mail',
        'password': 'Senha',
      },
      {'email': email},
    );
    if (data == null) return;
    email = data['email'];
    await act(() async {
      if (signup) await api('auth/signup', 'POST', data);
      final result = await api('auth/login', 'POST', {
        'email': email,
        'password': data['password'],
      });
      token = result['token'];
      user = result['user'];
      page = team ? 'Cozinha' : 'Cardápio';
    });
    if (user != null && user!['confirmed_at'] == null) confirm();
  }

  Future<void> confirm() async {
    final data = await form('Confira seu e-mail', {
      'code': 'Código de 6 dígitos',
    });
    if (data != null)
      act(() async {
        user = await api('auth/confirmation', 'POST', {
          ...data,
          'email': email,
        });
      });
  }

  Widget title(String s, [double size = 26]) => Text(
    s,
    style: TextStyle(
      fontFamily: "DMSerif",
      color: basil,
      fontSize: size,
      fontWeight: FontWeight.normal,
      letterSpacing: -.6,
    ),
  );
  Widget box(Widget child) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: cream,
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: basil, width: 1.4),
      boxShadow: const [BoxShadow(color: basil, offset: Offset(5, 5))],
    ),
    child: child,
  );
  final ticket = GlobalKey();
  Widget menuBoard(bool wide) {
    final special = menu
        .where(
          (item) =>
              item['name'] ==
              (demo && shop.variant == 1 ? 'Margherita' : 'Calabresa'),
        )
        .firstOrNull;
    final dishes = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              title('Cardápio', 32),
              const Text('Todas com 8 fatias', style: TextStyle(color: basil)),
            ],
          ),
        ),
        const Text(
          'Massa de longa fermentação',
          style: TextStyle(color: basil),
        ),
        const SizedBox(height: 12),
        const Divider(color: basil, thickness: 2, height: 2),
        if (menu.isEmpty) const Text('Cardápio vazio'),
        for (final item in menu)
          MenuItemRow(pizza: item, onTap: team ? null : () => customize(item)),
      ],
    );
    final order = KeyedSubtree(key: ticket, child: basket());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (special != null) ...[
          HouseSpecial(
            pizza: special,
            onTap: team
                ? null
                : () {
                    if (demo) shop.conversions[shop.variant]++;
                    customize(special);
                  },
          ),
          checks(),
          const SizedBox(height: 25),
        ],
        if (team)
          dishes
        else if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: dishes),
              const SizedBox(width: 44),
              SizedBox(width: 336, child: order),
            ],
          )
        else ...[
          dishes,
          const SizedBox(height: 20),
          order,
        ],
      ],
    );
  }

  String time(String s) {
    final d = DateTime.parse(s).toUtc().subtract(const Duration(hours: 3));
    return '${d.day}/${d.month} · ${d.toString().substring(11, 16)}';
  }

  Future<void> customize(RowData pizza, [Line? previous]) async {
    final line = await showDialog<Line>(
      context: context,
      builder: (_) => Customize(pizza, initial: previous),
    );
    if (!mounted || line == null) return;
    setState(() {
      if (previous != null) cart.lines.remove(previous);
      cart.add(line);
    });
    tell(previous == null ? 'Pizza adicionada ao pedido' : 'Pedido atualizado');
  }

  Widget cartRow(Line line) {
    final p = menu.firstWhere((p) => p['id'] == line.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: title(p['name'], 16)),
            IconButton(
              tooltip: 'Editar',
              onPressed: () => customize(p, line),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        for (final o in line.extras(p)) Text("+ ${o['name']}"),
        Row(
          children: [
            for (final n in [-1, 1]) ...[
              IconButton(
                onPressed: () => setState(() => cart.change(line, n)),
                icon: Icon(n == 1 ? Icons.add : Icons.remove),
              ),
              if (n < 0) Text('${line.quantity}'),
            ],
            const Spacer(),
            Text(money(line.unit(p) * line.quantity)),
          ],
        ),
        const Divider(),
      ],
    );
  }

  Widget basket() => Receipt(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title('Sua comanda', 29),
        const Divider(height: 32),
        if (cart.lines.isEmpty) const Text('Escolha uma pizza para começar.'),
        for (final line in cart.lines) cartRow(line),
        const SizedBox(height: 24),
        if (demo) ...[
          title('Entrega simulada', 19),
          DropdownButton<int>(
            isExpanded: true,
            value: shop.zone,
            items: [
              for (final (i, z) in zones.indexed)
                DropdownMenuItem(value: i, child: Text('Região · $z')),
            ],
            onChanged: (v) => setState(() => shop.zone = v!),
          ),
          Text('Fidelidade · ${shop.points} pontos · 1 por pizza'),
          if (shop.points >= 10)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: shop.redeem,
              onChanged: (v) => setState(() => shop.redeem = v!),
              title: const Text('Usar 10 pontos por R\$ 10 de desconto'),
            ),
          DropdownButton<int>(
            value: shop.traffic,
            isExpanded: true,
            items: [
              for (final item in [
                (20, 'Livre'),
                (40, 'Moderado'),
                (60, 'Intenso'),
              ])
                DropdownMenuItem(
                  value: item.$1,
                  child: Text('${item.$2} · ${item.$1 ~/ 2} min'),
                ),
            ],
            onChanged: (v) => setState(() => shop.traffic = v!),
          ),
        ] else ...[
          title('Horário de retirada', 19),
          DropdownButton<int>(
            value: slot,
            hint: const Text('Selecione o horário'),
            isExpanded: true,
            items: [
              for (final s in slots)
                DropdownMenuItem<int>(
                  value: s['id'],
                  enabled: s['remaining'] > 0,
                  child: Text(
                    "${time(s['starts_at'])}   •   ${s['remaining']} vagas",
                  ),
                ),
            ],
            onChanged: (v) => setState(() => slot = v),
          ),
        ],
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            title('Subtotal', 17),
            title(money(cart.total(menu) - shop.discount(cart)), 20),
          ],
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: demo
              ? (cart.lines.isEmpty
                    ? null
                    : () {
                        shop.checkout(cart);
                        go('Pedidos');
                      })
              : cart.lines.isEmpty || slot == null
              ? null
              : () => user == null
                    ? login()
                    : act(() async {
                        await api('orders', 'POST', {
                          'pickup_slot_id': slot,
                          'items': cart.items,
                        });
                        cart.lines.clear();
                        page = 'Pedidos';
                        tell('Pedido confirmado!');
                      }),
          child: Text(
            demo
                ? 'Simular entrega'
                : user == null
                ? 'Entrar para pedir'
                : 'Confirmar pedido',
          ),
        ),
      ],
    ),
  );
  Future<void> manage([RowData? row]) async {
    final path = switch (page) {
      'Pizzas' => 'pizzas',
      'Equipe' => 'users',
      _ => 'pickup_slots',
    };
    final data = await form(page, switch (page) {
      'Pizzas' => {
        'name': 'Nome',
        'description': 'Ingredientes',
        'price': 'Preço em centavos',
      },
      'Equipe' =>
        row == null
            ? {
                'name': 'Nome',
                'email': 'E-mail',
                'phone': 'Telefone',
                'password': 'Senha',
              }
            : {'role': 'client, staff ou admin'},
      _ => {'starts_at': 'Data e hora (AAAA-MM-DD HH:MM)', 'capacity': 'Vagas'},
    }, row ?? {});
    if (data != null)
      act(() async {
        await api(
          'admin/$path${row == null ? "" : "/${row['id']}"}',
          row == null ? 'POST' : 'PATCH',
          data,
        );
      });
  }

  Widget record(RowData row) {
    if (['Equipe', 'Pizzas', 'Horários'].contains(page)) {
      final userPage = page == 'Equipe';
      final flag = userPage ? 'active' : 'available';
      final path =
          "admin/${userPage
              ? 'users'
              : page == 'Pizzas'
              ? 'pizzas'
              : 'pickup_slots'}/${row['id']}";
      return box(
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              userPage
                  ? "${row['email']} · ${row['role']}"
                  : page == 'Pizzas'
                  ? "${row['name']} · ${money(row['price'])}"
                  : "${time(row['starts_at'])} · ${row['capacity']} vagas",
            ),
            IconButton(
              onPressed: () => manage(row),
              icon: const Icon(Icons.edit),
            ),
            if (page != 'Horários')
              Switch(
                value: row[flag],
                onChanged: (v) => act(() async {
                  await api(path, 'PATCH', {flag: v});
                }),
              ),
            if (!userPage)
              IconButton(
                onPressed: () => act(() async {
                  await api(path, 'DELETE');
                }),
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
      );
    }
    final o = row['order'] ?? row;
    const flow = ['confirmed', 'preparing', 'ready', 'picked_up'];
    final index = flow.indexOf(o['status']);
    return box(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(
            "${row['nickname'] ?? time(o['slot']['starts_at'])} · ${stages[o['status']] ?? o['status']}",
            18,
          ),
          Text(o['code']),
          for (final i in o['items'])
            Text(
              "${i['quantity']} × ${i['name']} · ${money(i['price'])}${options(i).isEmpty ? '' : '\n+ ${additions(i)}'}",
            ),
          title(money(o['total']), 18),
          Wrap(
            children: [
              if (team && index >= 0 && index < 3)
                for (final state in [flow[index + 1], 'cancelled'])
                  TextButton(
                    onPressed: () => act(() async {
                      await api("staff/orders/${o['code']}/status", 'PATCH', {
                        'status': state,
                      });
                    }),
                    child: Text(state == 'cancelled' ? 'Cancelar' : 'Avançar'),
                  ),
              if (page == 'Pedidos')
                TextButton(
                  onPressed: () async {
                    final data = await form('Favoritar', {
                      'nickname': 'Apelido opcional',
                    });
                    if (data != null)
                      act(() async {
                        await api('me/favorites', 'POST', {
                          ...data,
                          'order_id': o['id'],
                        });
                        tell('Favorito salvo');
                      });
                  },
                  child: const Text('Favoritar'),
                ),
              if (page == 'Favoritos') ...[
                TextButton(
                  onPressed: () => act(() async {
                    menu = await list('pizzas');
                    if (cart.repeat(o['items'], menu))
                      tell('Combinações indisponíveis foram ignoradas');
                    page = 'Cardápio';
                  }),
                  child: const Text('Repetir'),
                ),
                TextButton(
                  onPressed: () => act(() async {
                    await api("me/favorites/${row['id']}", 'DELETE');
                  }),
                  child: const Text('Remover'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar:
        page == 'Cardápio' &&
            !team &&
            cart.lines.isNotEmpty &&
            MediaQuery.sizeOf(context).width < 940
        ? SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: FilledButton.icon(
                onPressed: () {
                  final target = ticket.currentContext;
                  if (target != null)
                    Scrollable.ensureVisible(
                      target,
                      duration: const Duration(milliseconds: 300),
                    );
                },
                icon: const Icon(Icons.receipt_long),
                label: Text('Ver comanda  ·  ${money(cart.total(menu))}'),
              ),
            ),
          )
        : null,
    body: SafeArea(
      child: SingleChildScrollView(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 1240),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                checks(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          "Papa's Pizza",
                          style: TextStyle(
                            color: tomato,
                            fontFamily: 'Lobster',
                            fontSize: 44,
                          ),
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            for (final p in [
                              'Cardápio',
                              if (!team) 'Descobrir',
                              if (demo) ...[
                                'Pedidos',
                                'Cozinha',
                                'Entregador',
                                'Indicadores',
                              ],
                              if (team) 'Cozinha',
                              if (admin) ...['Pizzas', 'Horários', 'Equipe'],
                              if (!team && user != null) ...[
                                'Pedidos',
                                'Favoritos',
                              ],
                            ])
                              // aba atual marcada como item escolhido
                              TextButton(
                                onPressed: () => go(p),
                                style: p == page
                                    ? TextButton.styleFrom(
                                        backgroundColor: basil,
                                        foregroundColor: paper,
                                      )
                                    : null,
                                child: Text(
                                  p,
                                  style: const TextStyle(
                                    fontFamily: 'DMSerif',
                                    fontSize: 17,
                                  ),
                                ),
                              ),
                            if (demo)
                              const Text(
                                'demonstração',
                                style: TextStyle(color: basil),
                              )
                            else if (user == null) ...[
                              OutlinedButton(
                                onPressed: () => login(true),
                                child: const Text('Criar conta'),
                              ),
                              FilledButton(
                                onPressed: login,
                                child: const Text('Entrar'),
                              ),
                            ] else ...[
                              if (user!['confirmed_at'] == null) ...[
                                TextButton(
                                  onPressed: confirm,
                                  child: const Text('Confirmar e-mail'),
                                ),
                                TextButton(
                                  onPressed: () => act(() async {
                                    await api(
                                      'auth/confirmation/resend',
                                      'POST',
                                      {'email': email},
                                    );
                                    tell('Confira o e-mail');
                                  }),
                                  child: const Text('Reenviar'),
                                ),
                              ],
                              TextButton(
                                onPressed: () => act(() async {
                                  await api('auth/logout', 'DELETE');
                                  user = null;
                                  token = '';
                                  page = 'Cardápio';
                                }),
                                child: const Text('Sair'),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (page != 'Cardápio')
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: title(page, 36),
                  ),
                if (loading)
                  const LinearProgressIndicator()
                else if (failure != null)
                  TextButton(
                    onPressed: refresh,
                    child: Text('$failure · Tentar novamente'),
                  )
                else if (page == 'Descobrir')
                  Discovery(
                    menu,
                    (pizza, line, ms) {
                      shop.viewMs += ms;
                      if (line == null) {
                        shop.skipped++;
                        return;
                      }
                      cart.add(line);
                      shop.added++;
                      tell('Pizza adicionada ao pedido');
                    },
                    () {
                      go('Cardápio');
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        final target = ticket.currentContext;
                        if (target != null) Scrollable.ensureVisible(target);
                      });
                    },
                  )
                else if (demo && (page == 'Cozinha' || page == 'Entregador'))
                  shop.operations(page == 'Cozinha', () => setState(() {}))
                else if (demo && page == 'Indicadores')
                  shop.report()
                else if (demo && page == 'Pedidos') ...[
                  if (shop.orders.isEmpty)
                    const Text('Nenhum pedido nesta sessão.'),
                  for (final order in shop.orders)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 32),
                      child: Tracking(order, key: ObjectKey(order)),
                    ),
                ] else if (page == 'Cardápio')
                  LayoutBuilder(builder: (_, c) => menuBoard(c.maxWidth >= 900))
                else ...[
                  if (page == 'Cozinha')
                    DropdownButton<String>(
                      value: filter,
                      items: [
                        for (final s in [
                          '',
                          'confirmed',
                          'preparing',
                          'ready',
                          'picked_up',
                          'cancelled',
                        ])
                          DropdownMenuItem(
                            value: s,
                            child: Text(s.isEmpty ? 'Todos' : stages[s]!),
                          ),
                      ],
                      onChanged: (s) {
                        filter = s!;
                        refresh();
                      },
                    ),
                  if (admin && page != 'Cozinha')
                    FilledButton(
                      onPressed: () => manage(),
                      child: const Text('Cadastrar'),
                    ),
                  if (rows.isEmpty) const Text('Nenhum registro'),
                  for (final row in rows)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: record(row),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
