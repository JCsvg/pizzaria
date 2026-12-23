import 'package:flutter/material.dart';
import 'cart.dart';
import 'pizza.dart';

const tomato = Color(0xffb32419),
    basil = Color(0xff154732),
    paper = Color(0xffffefd5),
    cream = Color(0xfffff5dc);
const labelStyle = TextStyle(
  fontWeight: FontWeight.w900,
  letterSpacing: 2,
  fontSize: 11,
);

const corner = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(3)),
);

/// Tema da casa: nada de pílula do Material, tudo recortado como a comanda.
ThemeData houseTheme() {
  const card = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(3)),
    side: BorderSide(color: basil, width: 1.4),
  );
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: tomato,
      primary: tomato,
      secondary: basil,
      surface: cream,
    ),
    scaffoldBackgroundColor: paper,
    textTheme: Typography.blackMountainView.apply(
      bodyColor: const Color(0xff30251f),
      displayColor: const Color(0xff30251f),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            shape: corner,
            shadowColor: basil,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            textStyle: const TextStyle(fontFamily: 'DMSerif', fontSize: 17),
          ).copyWith(
            // botão desligado fica chapado, sem sombra
            elevation: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled) ? 0 : 3,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: corner,
        foregroundColor: basil,
        side: const BorderSide(color: basil, width: 1.4),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: corner),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(shape: corner),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: cream, shape: card),
    cardTheme: const CardThemeData(
      color: cream,
      elevation: 5,
      shadowColor: basil,
      margin: EdgeInsets.only(bottom: 18),
      shape: card,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: basil,
      contentTextStyle: TextStyle(color: paper, fontSize: 15),
      shape: corner,
    ),
    dividerTheme: const DividerThemeData(color: Color(0xffd7af84)),
  );
}

class Checks extends CustomPainter {
  const Checks();
  @override
  void paint(Canvas canvas, Size size) {
    final side = size.height / 2;
    final paint = Paint()..color = tomato;
    for (int i = 0; i * side < size.width; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * side, (i % 2) * side, side, side),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(Checks old) => false;
}

Widget checks() => const SizedBox(
  height: 18,
  width: double.infinity,
  child: ClipRect(child: CustomPaint(painter: Checks())),
);

class HouseSpecial extends StatelessWidget {
  final RowData pizza;
  final VoidCallback? onTap;
  const HouseSpecial({super.key, required this.pizza, this.onTap});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final narrow = box.maxWidth < 640;
      final image = Image.asset(
        "assets/${photos[pizza['name']] ?? 31450870}.jpg",
        fit: BoxFit.cover,
        excludeFromSemantics: true,
      );
      final copy = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: narrow ? 18 : 38,
          vertical: narrow ? 16 : 28,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '★ Sugestão da casa',
              style: const TextStyle(
                fontFamily: 'Lobster',
                fontSize: 22,
                color: Color(0xffffcf64),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                pizza['name'],
                style: TextStyle(
                  fontFamily: 'DMSerif',
                  fontSize: narrow ? 40 : 66,
                  color: paper,
                  height: 1.2,
                ),
              ),
            ),
            Text(
              pizza['description'],
              style: TextStyle(fontSize: narrow ? 14 : 17, color: paper),
            ),
            const SizedBox(height: 18),
            if (onTap != null)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xffffce63),
                  foregroundColor: basil,
                ),
                onPressed: onTap,
                icon: const Icon(Icons.add),
                label: Text("Montar por ${money(pizza['price'])}"),
              ),
          ],
        ),
      );
      return ColoredBox(
        color: basil,
        child: narrow
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 142, child: image),
                  copy,
                ],
              )
            : Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FractionallySizedBox(
                        widthFactor: .6,
                        heightFactor: 1,
                        child: ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Colors.transparent, Colors.black],
                            stops: [0, .28],
                          ).createShader(bounds),
                          blendMode: BlendMode.dstIn,
                          child: image,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: box.maxWidth * .5, child: copy),
                ],
              ),
      );
    },
  );
}

class MenuItemRow extends StatelessWidget {
  final RowData pizza;
  final VoidCallback? onTap;
  const MenuItemRow({super.key, required this.pizza, this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xffd7af84))),
        ),
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: LayoutBuilder(
          builder: (_, c) {
            final small = c.maxWidth < 475;
            return Row(
              children: [
                SizedBox(
                  width: small ? 90 : 174,
                  child: photo(pizza, height: small ? 98 : 116),
                ),
                SizedBox(width: small ? 12 : 22),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pizza['name'],
                        style: TextStyle(
                          fontFamily: 'DMSerif',
                          color: basil,
                          fontSize: small ? 21 : 29,
                        ),
                      ),
                      Text(
                        pizza['description'],
                        style: TextStyle(
                          height: 1.4,
                          fontSize: small ? 13 : 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        money(pizza['price']),
                        style: const TextStyle(
                          color: tomato,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  IconButton.filled(
                    tooltip: "Montar ${pizza['name']}",
                    onPressed: onTap,
                    icon: const Icon(Icons.add),
                  ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

class Receipt extends StatelessWidget {
  final Widget child;
  const Receipt(this.child, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: cream,
      border: Border.all(color: basil, width: 1.4),
      boxShadow: const [BoxShadow(color: basil, offset: Offset(5, 5))],
    ),
    child: Column(
      children: [
        Container(
          color: basil,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
            const bool.fromEnvironment('DEMO')
                ? "PAPA'S PIZZA    •    ENTREGA"
                : "PAPA'S PIZZA    •    RETIRADA",
            textAlign: TextAlign.center,
            style: labelStyle.copyWith(color: paper),
          ),
        ),
        Padding(padding: const EdgeInsets.all(20), child: child),
      ],
    ),
  );
}
