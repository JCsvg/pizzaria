import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'cart.dart';
import 'builder.dart';
import 'theme.dart';
import 'pizza.dart';
import 'discover.dart';
import 'delivery.dart';
import 'routes.dart';

const stages = {
  'confirmed': 'Confirmado',
  'preparing': 'Em preparo',
  'ready': 'Pronto',
  'picked_up': 'Retirado',
  'cancelled': 'Cancelado',
};

/// Onde a demo guarda comanda, pedidos e pontos no navegador.
const saveKey = 'papas.demo.v1';

const base = String.fromEnvironment(
  'API',
  defaultValue: 'http://localhost:3101/api/v1',
);
void main() => runApp(PizzaApp(http.Client()));

class PizzaApp extends StatefulWidget {
  final http.Client client;
  const PizzaApp(this.client, {super.key});
  @override
  State<PizzaApp> createState() => _PizzaApp();
}

class _PizzaApp extends State<PizzaApp> {
  // `?t=dark` e `?t=light` fixam o tema, como no modelo.
  ThemeMode mode = switch (Uri.base.queryParameters['t']) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.system,
  };
  late final PageRouter router = PageRouter(
    (context) => Store(
      widget.client,
      route: router.page,
      onTheme: () => setState(
        () => mode = Theme.of(context).brightness == Brightness.dark
            ? ThemeMode.light
            : ThemeMode.dark,
      ),
    ),
  );
  @override
  void dispose() {
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: "Papa's Pizza",
    debugShowCheckedModeBanner: false,
    theme: pizzaTheme(Brightness.light),
    darkTheme: pizzaTheme(Brightness.dark),
    themeMode: mode,
    routerDelegate: router,
    routeInformationParser: PageParser(),
  );
}

class Store extends StatefulWidget {
  final http.Client client;
  final VoidCallback? onTheme;
  final ValueNotifier<String>? route;
  final bool isDemo;
  final Future<SharedPreferences> Function() storage;
  const Store(
    this.client, {
    super.key,
    this.onTheme,
    this.route,
    this.isDemo = demo,
    this.storage = SharedPreferences.getInstance,
  });
  @override
  State<Store> createState() => _Store();
}

class _Store extends State<Store> {
  final cart = Cart();
  final shop = DemoShop();
  final draft = Draft();
  bool seeded = false;
  String token = '', page = 'Cardápio', filter = '', email = '';
  RowData? user;
  List<RowData> menu = [], slots = [], rows = [];
  int? slot;
  Timer? timer;
  bool loading = true, busy = false;
  String? failure;
  SharedPreferences? memory;

  /// A demo só desenha depois de ler o que o navegador guardou.
  bool restored = false;
  bool get demo => widget.isDemo;
  bool get team => ['staff', 'admin'].contains(user?['role']);
  bool get admin => user?['role'] == 'admin';
  @override
  void initState() {
    super.initState();
    page = allowed(widget.route?.value ?? page);
    widget.route?.addListener(routed);
    demo ? restore() : refresh();
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!demo &&
          t.tick % 8 == 0 &&
          ['Cozinha', 'Pedidos'].contains(page) &&
          !busy) {
        refresh();
      }
      if (demo && ['Cozinha', 'Entregador'].contains(page) && mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.route?.removeListener(routed);
    super.dispose();
  }

  /// Um link direto só abre telas que existem neste modo e sem login.
  String allowed(String target) {
    final open = demo
        ? const [
            'Cardápio',
            'Pagamento',
            'Pedidos',
            'Fidelidade',
            'Descobrir',
            'Cozinha',
            'Entregador',
            'Indicadores',
          ]
        : const ['Cardápio', 'Pagamento', 'Descobrir'];
    return open.contains(target) ? target : 'Cardápio';
  }

  /// O navegador mudou o endereço (voltar, avançar ou link direto).
  void routed() {
    final target = widget.route!.value;
    if (target != page) go(target);
  }

  Future<void> restore() async {
    try {
      memory = await widget.storage();
      final saved = memory!.getString(saveKey);
      if (saved != null) {
        final data = jsonDecode(saved);
        shop.load(data['shop']);
        final halves = List<int>.from(data['draft']['halves']);
        draft.clear();
        draft.halves.addAll(halves.where((id) => id <= demoMenu.length));
        draft.extras.addAll(List<String>.from(data['draft']['extras']));
        draft.quantity = data['draft']['quantity'];
        for (final line in data['cart']) {
          final restored = Line.fromJson(line);
          if (cart.available(restored, demoMenu)) cart.add(restored);
        }
        seeded = true;
      }
    } catch (_) {
      // Dado antigo ou armazenamento bloqueado: começa do zero.
    }
    restored = true;
    if (mounted) refresh();
  }

  void save() {
    memory?.setString(
      saveKey,
      jsonEncode({
        'shop': shop.json,
        'cart': cart.items,
        'draft': {
          'halves': draft.halves,
          'extras': draft.extras.toList(),
          'quantity': draft.quantity,
        },
      }),
    );
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    if (demo && restored && !loading) save();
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
    // Fora da montagem: o endereço redesenha quem está acima desta tela.
    if (widget.route != null && widget.route!.value != page) {
      scheduleMicrotask(() {
        if (mounted) widget.route!.value = page;
      });
    }
    if (demo) {
      if (!restored) return;
      setState(() {
        menu = demoMenu;
        loading = false;
        seed();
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
        seed();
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
    if (!demo &&
        !['Cardápio', 'Descobrir', 'Pagamento'].contains(target) &&
        user == null) {
      widget.route?.value = page;
      login();
      return;
    }
    setState(() {
      if (demo && target == 'Cardápio') shop.visit();
      // Qualquer caminho até a comanda leva junto a pizza que está na tábua.
      if (target == 'Pagamento') addDraft();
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

  /// A primeira visita já abre com a meio a meio do modelo na tábua.
  void seed() {
    if (seeded || menu.isEmpty) return;
    seeded = true;
    final wanted = [
      for (final name in ['Margherita', 'Calabresa'])
        ?menu.where((p) => p['name'] == name).firstOrNull,
    ];
    for (final p in wanted.isEmpty ? [menu.first] : wanted) {
      draft.toggle(menu, p['id']);
    }
  }

  Widget title(String s, [double size = 26]) => heading(context, s, size);
  Widget box(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: child,
  );

  String get suggestion =>
      demo && shop.variant == 1 ? 'Margherita' : 'Calabresa';

  void addDraft() {
    final line = draft.line(menu);
    if (line == null) return;
    cart.add(line);
    draft.clear();
  }

  Widget builder() => HalfBuilder(
    menu: menu,
    draft: draft,
    locked: team,
    suggestion: suggestion,
    onFlavor: (id) => setState(() {
      final chosen = Draft.byId(menu, id);
      if (demo && !draft.halves.contains(id) && chosen?['name'] == suggestion) {
        shop.conversions[shop.variant]++;
      }
      draft.toggle(menu, id);
    }),
    onSize: (id) => setState(() => draft.resize(id)),
    onExtras: () async {
      final line = draft.line(menu)!;
      final picked = await showDialog<Line>(
        context: context,
        builder: (_) => Customize(Draft.byId(menu, line.id)!, initial: line),
      );
      if (mounted && picked != null) setState(() => draft.load(menu, picked));
    },
    onAdd: () {
      setState(addDraft);
      tell('Pizza adicionada à comanda');
    },
  );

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
        for (final o in line.extras(p))
          Text("${o['group'] == 'size' ? '' : '+ '}${o['name']}"),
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

  /// Copia o pedido para a comanda sem apagar o que já está nela.
  void orderAgain(DemoOrder order) {
    var skipped = false;
    for (final old in order.lines) {
      final line = Line.fromJson(old.json);
      if (cart.available(line, menu)) {
        cart.add(line);
      } else {
        skipped = true;
      }
    }
    go('Pagamento');
    tell(
      skipped
          ? 'Combinações indisponíveis foram ignoradas'
          : 'Pedido copiado para a comanda',
    );
  }

  List<Widget> delivery(void Function(VoidCallback) update) => [
    if (demo) ...[
      title('Entrega simulada', 22),
      DropdownButton<int>(
        isExpanded: true,
        value: shop.zone,
        items: [
          for (final (i, z) in zones.indexed)
            DropdownMenuItem(value: i, child: Text('Região · $z')),
        ],
        onChanged: (v) => update(() => shop.zone = v!),
      ),
      DropdownButton<int>(
        value: shop.traffic,
        isExpanded: true,
        items: [
          for (final item in [(20, 'Livre'), (40, 'Moderado'), (60, 'Intenso')])
            DropdownMenuItem(
              value: item.$1,
              child: Text('${item.$2} · ${item.$1 ~/ 2} min'),
            ),
        ],
        onChanged: (v) => update(() => shop.traffic = v!),
      ),
    ] else ...[
      title('Horário de retirada', 22),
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
        onChanged: (v) => update(() => slot = v),
      ),
    ],
  ];

  Future<void> chooseDelivery() => showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, redraw) => AlertDialog(
        content: SizedBox(
          width: 340,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: delivery((change) {
              setState(change);
              redraw(() {});
            }),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Pronto'),
          ),
        ],
      ),
    ),
  );

  List<Widget> loyalty() => [
    Text('Fidelidade · ${shop.points} pontos · 1 por pizza'),
    if (shop.points >= 10)
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: shop.redeem,
        onChanged: (v) => setState(() => shop.redeem = v!),
        title: const Text('Usar 10 pontos por R\$ 10 de desconto'),
      ),
  ];

  Widget payment() => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title('Sua comanda', 42),
          const Divider(height: 24),
          if (cart.lines.isEmpty) const Text('Escolha uma pizza para começar.'),
          for (final line in cart.lines) cartRow(line),
          TextButton.icon(
            onPressed: () => go('Cardápio'),
            icon: const Icon(Icons.add),
            label: const Text('Montar outra pizza'),
          ),
          const SizedBox(height: 16),
          ...delivery(setState),
          if (demo) ...loyalty(),
          const SizedBox(height: 12),
          Text(
            demo
                ? 'Pagamento na entrega. Nada é cobrado na demonstração.'
                : 'Pagamento no balcão, na retirada.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );

  VoidCallback? get confirmOrder {
    if (cart.lines.isEmpty) return null;
    if (demo) {
      return () {
        shop.checkout(cart);
        go('Pedidos');
      };
    }
    if (user == null) return login;
    if (slot == null) return null;
    return () => act(() async {
      await api('orders', 'POST', {
        'pickup_slot_id': slot,
        'items': cart.items,
      });
      cart.lines.clear();
      page = 'Pedidos';
      tell('Pedido confirmado!');
    });
  }

  /// Rodapé fixo: o que está sendo pedido, o total e o próximo passo.
  Widget footer() {
    final colors = Theme.of(context).colorScheme;
    final paying = page == 'Pagamento';
    final pending = paying ? null : draft.line(menu);
    final count =
        cart.lines.fold<int>(0, (n, l) => n + l.quantity) +
        (pending?.quantity ?? 0);
    var total = cart.total(menu) - (demo ? shop.discount(cart) : 0);
    if (pending != null) {
      total += pending.unit(Draft.byId(menu, pending.id)!) * pending.quantity;
    }
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final summary = count == 0
        ? 'Nenhuma pizza ainda'
        : count == 1 && pending != null
        ? '1 ${draft.describe()}'
        : '$count ${count == 1 ? 'pizza' : 'pizzas'} na comanda';
    return Material(
      color: colors.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: wide ? 90 : 16,
            vertical: wide ? 16 : 10,
          ),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 30,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(summary),
                    Text(
                      money(total),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colors.secondary,
                  foregroundColor: colors.onSecondary,
                  padding: EdgeInsets.symmetric(
                    horizontal: wide ? 44 : 18,
                    vertical: 18,
                  ),
                ),
                onPressed: paying
                    ? confirmOrder
                    : count == 0
                    ? null
                    : () => go('Pagamento'),
                child: Text(
                  paying
                      ? demo
                            ? 'Simular entrega'
                            : user == null
                            ? 'Entrar para pedir'
                            : 'Confirmar pedido'
                      : wide
                      ? 'Ir para o pagamento'
                      : 'Pagar',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget header() {
    final colors = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final white = TextButton.styleFrom(foregroundColor: Colors.white);
    const brand = Text(
      "PAPA'S PIZZA",
      style: TextStyle(
        fontFamily: condensed,
        fontWeight: FontWeight.w800,
        fontSize: 30,
        color: Colors.white,
      ),
    );
    final links = [
      for (final (key, label) in [
        ('Cardápio', 'Cardápio'),
        if (demo || user != null && !team) ('Pedidos', 'Meus pedidos'),
        if (demo) ('Fidelidade', 'Fidelidade'),
        if (!team) ('Descobrir', 'Descobrir'),
        if (demo || team) ('Cozinha', 'Cozinha'),
        if (demo) ...[
          ('Entregador', 'Entregador'),
          ('Indicadores', 'Indicadores'),
        ],
        if (admin) ...[
          ('Pizzas', 'Pizzas'),
          ('Horários', 'Horários'),
          ('Equipe', 'Equipe'),
        ],
        if (!team && user != null) ('Favoritos', 'Favoritos'),
      ])
        TextButton(
          onPressed: () => go(key),
          style: white.copyWith(
            padding: wide
                ? null
                : const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 8),
                  ),
            minimumSize: wide
                ? null
                : const WidgetStatePropertyAll(Size(0, 40)),
            textStyle: WidgetStatePropertyAll(
              TextStyle(
                fontFamily: 'Barlow',
                fontSize: 15,
                fontWeight: key == page ? FontWeight.w700 : FontWeight.w500,
                decoration: key == page ? TextDecoration.underline : null,
                decorationColor: Colors.white,
                decorationThickness: 2,
              ),
            ),
          ),
          child: Text(label),
        ),
    ];
    final account = [
      if (!demo && user == null) ...[
        TextButton(
          style: white,
          onPressed: () => login(true),
          child: const Text('Criar conta'),
        ),
        TextButton(style: white, onPressed: login, child: const Text('Entrar')),
      ] else if (user != null) ...[
        if (user!['confirmed_at'] == null) ...[
          TextButton(
            style: white,
            onPressed: confirm,
            child: const Text('Confirmar e-mail'),
          ),
          TextButton(
            style: white,
            onPressed: () => act(() async {
              await api('auth/confirmation/resend', 'POST', {'email': email});
              tell('Confira o e-mail');
            }),
            child: const Text('Reenviar'),
          ),
        ],
        TextButton(
          style: white,
          onPressed: () => act(() async {
            await api('auth/logout', 'DELETE');
            user = null;
            token = '';
            page = 'Cardápio';
          }),
          child: const Text('Sair'),
        ),
      ],
    ];
    final picked = slots.where((s) => s['id'] == slot).firstOrNull;
    final where = team
        ? null
        : FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xff222222),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              textStyle: const TextStyle(fontFamily: 'Barlow', fontSize: 15),
            ),
            onPressed: chooseDelivery,
            child: Text(
              demo
                  ? 'Entregar em ${zones[shop.zone]}, ${shop.traffic ~/ 2} min'
                  : picked == null
                  ? 'Retirar no balcão'
                  : 'Retirar ${time(picked['starts_at'])}',
              overflow: TextOverflow.ellipsis,
            ),
          );
    final theme = OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white54),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontFamily: 'Barlow', fontSize: 15),
      ),
      onPressed: widget.onTheme,
      child: const Text('Claro / escuro'),
    );
    return Material(
      color: colors.primary,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 40 : 14, vertical: 8),
        child: wide
            ? Row(
                children: [
                  brand,
                  const SizedBox(width: 18),
                  Expanded(child: Wrap(children: [...links, ...account])),
                  ?where,
                  const SizedBox(width: 18),
                  theme,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: FittedBox(fit: BoxFit.scaleDown, child: brand),
                      ),
                      theme,
                    ],
                  ),
                  Wrap(children: [...links, ...account]),
                  ?where,
                ],
              ),
      ),
    );
  }

  Widget steps() {
    final colors = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final current = page == 'Pagamento' ? 4 : 3;
    final done = [
      demo || slot != null,
      true,
      cart.lines.isNotEmpty || !draft.empty,
      false,
    ];
    return Material(
      color: colors.surfaceContainer,
      child: Row(
        children: [
          for (final (i, label, short) in [
            (1, 'Entrega ou retirada', 'Entrega'),
            (2, 'Tamanho', 'Tamanho'),
            (3, 'Sabores', 'Sabores'),
            (4, 'Pagamento', 'Pagar'),
          ])
            Expanded(
              child: InkWell(
                onTap: () => i == 1
                    ? chooseDelivery()
                    : go(i == 4 ? 'Pagamento' : 'Cardápio'),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 4,
                        color: i == current
                            ? colors.primary
                            : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Text(
                    '$i ${wide ? label : short}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: i == current
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: i == current
                          ? colors.onSurface
                          : i < current && done[i - 1]
                          ? colors.secondary
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void credits() => showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Fotos'),
      content: SelectableText(
        'Fotos ilustrativas do Pexels, licença livre (pexels.com/license).\n\n'
        '${photos.entries.map((e) => '${e.key}: pexels.com/photo/${e.value}').join('\n')}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Fechar'),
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
  Widget build(BuildContext context) {
    final ordering = !team && ['Cardápio', 'Pagamento'].contains(page);
    final wide = MediaQuery.sizeOf(context).width >= 1100;
    return Scaffold(
      bottomNavigationBar: ordering && !loading && failure == null
          ? footer()
          : null,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            header(),
            if (ordering) steps(),
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(page),
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 1280),
                    padding: EdgeInsets.symmetric(
                      horizontal: wide ? 90 : 16,
                      vertical: 22,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!['Cardápio', 'Pagamento'].contains(page))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: title(
                              page == 'Pedidos' ? 'Meus pedidos' : page,
                              42,
                            ),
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
                                save();
                                return;
                              }
                              cart.add(line);
                              shop.added++;
                              save();
                              tell('Pizza adicionada ao pedido');
                            },
                            () {
                              go('Pagamento');
                            },
                          )
                        else if (demo &&
                            (page == 'Cozinha' || page == 'Entregador'))
                          shop.operations(
                            page == 'Cozinha',
                            () => setState(() {}),
                          )
                        else if (demo && page == 'Indicadores')
                          shop.report()
                        else if (demo && page == 'Pedidos') ...[
                          if (shop.orders.isEmpty)
                            const Text('Nenhum pedido nesta sessão.'),
                          for (final order in shop.orders)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 32),
                              child: Tracking(
                                order,
                                key: ObjectKey(order),
                                onChange: save,
                                onKitchen: () => go('Cozinha'),
                                onAgain: order.lines.isEmpty
                                    ? null
                                    : () => orderAgain(order),
                              ),
                            ),
                        ] else if (page == 'Fidelidade') ...[
                          title('${shop.points} pontos', 64),
                          const SizedBox(height: 8),
                          const Text(
                            'Cada pizza vale 1 ponto. Com 10 pontos, R\$ 10 de desconto.',
                          ),
                          const SizedBox(height: 16),
                          ...loyalty(),
                        ] else if (page == 'Pagamento')
                          payment()
                        else if (page == 'Cardápio') ...[
                          builder(),
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: credits,
                            child: const Text('Fotos: Pexels'),
                          ),
                        ] else ...[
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
                                    child: Text(
                                      s.isEmpty ? 'Todos' : stages[s]!,
                                    ),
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
          ],
        ),
      ),
    );
  }
}
