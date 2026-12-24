import 'package:flutter/material.dart';

const condensed = 'BarlowCondensed';
const crustColor = Color(0xffd99a4e);

/// Cores do modelo: vermelho no cabeçalho, verde no que já foi feito e no
/// botão de pagar. `surfaceContainer` é a faixa dos passos e do rodapé.
ThemeData pizzaTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final bg = Color(dark ? 0xff161211 : 0xffffffff);
  final band = Color(dark ? 0xff241e1c : 0xfff3f0ec);
  final ink = Color(dark ? 0xfff6efea : 0xff211a17);
  final muted = Color(dark ? 0xffab9d95 : 0xff6e635d);
  final red = Color(dark ? 0xffe8324c : 0xffc8102e);
  final green = Color(dark ? 0xff2fa673 : 0xff0d6b45);
  const pill = StadiumBorder();
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
  );
  const bold = TextStyle(
    fontFamily: 'Barlow',
    fontWeight: FontWeight.w700,
    fontSize: 16,
  );
  return ThemeData(
    brightness: brightness,
    fontFamily: 'Barlow',
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: red,
      onPrimary: Colors.white,
      secondary: green,
      onSecondary: dark ? const Color(0xff07130d) : Colors.white,
      error: red,
      onError: Colors.white,
      surface: bg,
      onSurface: ink,
      onSurfaceVariant: muted,
      surfaceContainer: band,
      surfaceContainerHighest: band,
      outline: muted,
      outlineVariant: band,
    ),
    scaffoldBackgroundColor: bg,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: pill,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        textStyle: bold,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: rounded,
        foregroundColor: red,
        side: BorderSide(color: red, width: 2),
        textStyle: bold,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: bold),
    ),
    dialogTheme: DialogThemeData(backgroundColor: bg, shape: rounded),
    cardTheme: CardThemeData(
      color: band,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 16),
      shape: rounded,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      contentTextStyle: TextStyle(
        fontFamily: 'Barlow',
        color: bg,
        fontSize: 15,
      ),
    ),
    dividerTheme: DividerThemeData(color: band, thickness: 1),
  );
}

Widget heading(BuildContext context, String text, [double size = 26]) => Text(
  text,
  style: TextStyle(
    fontFamily: condensed,
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.05,
    color: Theme.of(context).colorScheme.onSurface,
  ),
);
