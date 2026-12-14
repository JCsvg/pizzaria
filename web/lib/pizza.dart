import 'dart:math';
import 'package:flutter/material.dart';

/// As posições são estáveis entre reconstruções do carrinho.
class PizzaArt extends CustomPainter {
  final int flavor;
  PizzaArt(this.flavor);
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(r, r);
    final paint = Paint();
    void disc(double x, double y, double radius, int color) =>
        canvas.drawCircle(
          Offset(x * r, y * r),
          radius * r,
          paint..color = Color(color),
        );
    disc(0, .04, .96, 0x22a35219);
    disc(0, 0, .96, 0xffd77a30);
    disc(0, 0, .91, 0xfff5af56);
    disc(0, 0, .81, 0xffba371c);
    disc(0, 0, .74, 0xffffd677);
    final random = Random(flavor);
    for (int i = 0; i < 90; i++) {
      canvas.rotate(2.4);
      disc(
        random.nextDouble() * .89,
        0,
        .015 + random.nextDouble() * .035,
        0x88ab4f14,
      );
    }
    for (int i = 0; i < 13; i++) {
      canvas.rotate(2.4);
      final d = sqrt(i / 13) * .7;
      disc(
        d,
        0,
        .13,
        [
          0xffe44b2e,
          0xfffef1bc,
          0xffab331c,
          0xfff9edcc,
          0xffcd6151,
          0xff866040,
        ][flavor % 6],
      );
      disc(d, .02, .07, 0x66ffa64b);
      if (i % 2 == 0)
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(d * r, .15 * r),
            width: .10 * r,
            height: .22 * r,
          ),
          paint..color = const Color(0xff3a763c),
        );
    }
  }

  @override
  bool shouldRepaint(PizzaArt old) => flavor != old.flavor;
}
