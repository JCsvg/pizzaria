import 'package:flutter/material.dart';

/// Endereço de cada tela, para o "voltar" do navegador e links diretos.
const paths = {
  'Cardápio': '',
  'Pagamento': 'comanda',
  'Pedidos': 'pedidos',
  'Fidelidade': 'fidelidade',
  'Descobrir': 'descobrir',
  'Cozinha': 'cozinha',
  'Entregador': 'entregador',
  'Indicadores': 'indicadores',
  'Favoritos': 'favoritos',
  'Pizzas': 'pizzas',
  'Horários': 'horarios',
  'Equipe': 'equipe',
};

String pageFor(Uri uri) {
  final path = uri.pathSegments.firstOrNull ?? '';
  return paths.entries.where((e) => e.value == path).firstOrNull?.key ??
      'Cardápio';
}

class PageParser extends RouteInformationParser<String> {
  @override
  Future<String> parseRouteInformation(
    RouteInformation routeInformation,
  ) async => pageFor(routeInformation.uri);
  @override
  RouteInformation restoreRouteInformation(String configuration) =>
      RouteInformation(uri: Uri(path: '/${paths[configuration] ?? ''}'));
}

class PageRouter extends RouterDelegate<String>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<String> {
  final ValueNotifier<String> page = ValueNotifier('Cardápio');
  final WidgetBuilder home;
  PageRouter(this.home) {
    page.addListener(notifyListeners);
  }
  @override
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  @override
  String get currentConfiguration => page.value;
  @override
  Future<void> setNewRoutePath(String configuration) async {
    if (configuration == page.value) return;
    // Uma janela aberta não acompanha a tela nova.
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    page.value = configuration;
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [MaterialPage(child: Builder(builder: home))],
    onDidRemovePage: (_) {},
  );

  @override
  void dispose() {
    page.dispose();
    super.dispose();
  }
}
