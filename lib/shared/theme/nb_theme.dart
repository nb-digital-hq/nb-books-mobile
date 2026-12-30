import 'package:material_ui/material_ui.dart';

import 'nb_colors.dart';
import 'nb_estilo.dart';

part 'temas_suite.dart';

/// Familias tipográficas bundleadas (ver `pubspec.yaml`).
abstract final class NbFonts {
  /// Titulares y cifras destacadas.
  static const String display = 'SpaceGrotesk';

  /// Texto de interfaz.
  static const String ui = 'Manrope';
}

/// Definición de un tema NB Books: clave estable (espejo del PC, para
/// persistencia), nombre legible, brillo (derivado del fondo) y paleta [NbColors].
@immutable
class NbThemeDef {
  const NbThemeDef({
    required this.key,
    required this.label,
    required this.brightness,
    required this.colors,
    required this.grupo,
    this.papel = false,
  });

  /// Grupo del catálogo de la suite (`nb_sound`, `nb_hub`… o `personal`).
  final String grupo;

  /// Modo Papel: bordes nítidos, sin halos ni transiciones (lectura en tinta).
  final bool papel;

  /// Clave estable (snake_case, espejo del escritorio) usada al persistir.
  final String key;

  /// Nombre legible para la UI de selección de tema.
  final String label;

  /// Claridad de la paleta (afecta ColorScheme y overlays del sistema). Se deriva
  /// de la luminancia del fondo en [_def].
  final Brightness brightness;

  /// Paleta de tokens resuelta.
  final NbColors colors;
}

/// Construye una [NbColors] desde los tokens del escritorio, derivando
/// line/line2 del borde y soft/ambient/ink del acento.
NbColors _buildColors({
  required int fondo,
  required int fondoElevado,
  required int superficieAlt,
  required int borde,
  required int texto,
  required int textoSec,
  required int textoMuted,
  required int acento,
  required int acentoFuerte,
  bool plano = false,
}) {
  final Color accent = Color(acento);
  final Color bordeC = Color(borde);
  // Sobre el acento, la tinta que mejor se lee: en 0,18 contrastan igual las dos.
  final Color ink = accent.computeLuminance() > 0.18
      ? const Color(0xFF0A0A0A)
      : const Color(0xFFFFFFFF);
  return NbColors(
    bg: Color(fondo),
    bg2: Color(fondoElevado),
    bg3: Color(superficieAlt),
    line: bordeC.withValues(alpha: 0.5),
    line2: bordeC,
    text: Color(texto),
    text2: Color(textoSec),
    text3: Color(textoMuted),
    accent: accent,
    accent2: Color(acentoFuerte),
    ink: ink,
    // En papel, el acento es tinta: un tinte apenas y sin halo, que en una
    // pantalla de tinta se vería como una mancha.
    soft: accent.withValues(alpha: plano ? 0.08 : 0.14),
    ambient: accent.withValues(alpha: plano ? 0.0 : 0.22),
  );
}

/// Crea una definición de tema, derivando el brillo de la luminancia del fondo
/// (claro si la luminancia > 0.5).
NbThemeDef _def(
  String key,
  String label, {
  required String grupo,
  bool papel = false,
  required int fondo,
  required int fondoElevado,
  required int superficieAlt,
  required int borde,
  required int texto,
  required int textoSec,
  required int textoMuted,
  required int acento,
  required int acentoFuerte,
}) {
  final Brightness brightness = Color(fondo).computeLuminance() > 0.5
      ? Brightness.light
      : Brightness.dark;
  return NbThemeDef(
    key: key,
    label: label,
    grupo: grupo,
    papel: papel,
    brightness: brightness,
    colors: _buildColors(
      fondo: fondo,
      fondoElevado: fondoElevado,
      superficieAlt: superficieAlt,
      borde: borde,
      texto: texto,
      textoSec: textoSec,
      textoMuted: textoMuted,
      acento: acento,
      acentoFuerte: acentoFuerte,
      plano: papel,
    ),
  );
}

final Map<String, NbThemeDef> _porKey = <String, NbThemeDef>{
  for (final NbThemeDef t in kNbThemes) t.key: t,
};

/// Resuelve una clave de tema persistida: las del catálogo de la suite se usan tal
/// cual; las del catálogo anterior (y las camelCase de las primeras versiones)
/// abren con su equivalente. Respaldo al tema predeterminado de la app.
String nbThemeKeyFromStored(String? v) {
  if (v == null) return kNbThemes.first.key;
  if (_porKey.containsKey(v)) return v;
  const Map<String, String> camel = <String, String>{
    'negroPuro': 'negro_puro',
    'arcillaNocturna': 'arcilla_nocturna',
    'hieloOled': 'hielo_oled',
    'arcillaCalida': 'arcilla_calida',
    'blancoEditorial': 'blanco_editorial',
    'marfilGrafito': 'marfil_grafito',
  };
  final String? nueva = kTemasAnteriores[camel[v] ?? v];
  if (nueva != null && _porKey.containsKey(nueva)) return nueva;
  return kNbThemes.first.key;
}

/// Definición de un tema por su clave (respaldo al primero).
NbThemeDef nbThemeByKey(String key) =>
    _porKey[key] ?? _porKey[nbThemeKeyFromStored(key)]!;

/// Construye el [ThemeData] de la app a partir de la clave de tema [key].
abstract final class NbTheme {
  static ThemeData build(String key, [NbLenguaje lenguaje = NbLenguaje.tonal]) {
    final NbThemeDef def = nbThemeByKey(key);
    final NbColors c = def.colors;
    final NbEstilo e = NbEstilo.de(lenguaje, papel: def.papel);
    final Brightness brightness = def.brightness;
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: c.accent,
      brightness: brightness,
      surface: c.bg,
      onSurface: c.text,
      primary: c.accent,
      onPrimary: c.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      fontFamily: NbFonts.ui,
      splashFactory: InkSparkle.splashFactory,
      extensions: <ThemeExtension<dynamic>>[c, e],
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: _formaBoton(e)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: _formaBoton(e),
          side: BorderSide(color: c.line2),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: _formaBoton(e)),
      ),
      inputDecorationTheme: _campos(c, e),
      switchTheme: _interruptores(c, e),
      tabBarTheme: _pestanas(c, e),
      chipTheme: ChipThemeData(
        shape: e.formaChip(side: BorderSide(color: c.line2)),
        side: BorderSide(color: c.line2),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.bg2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(e.radioHoja),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.bg2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(e.radioHoja),
          side: e.bordeTarjeta ? BorderSide(color: c.line) : BorderSide.none,
        ),
      ),
      textTheme: _textTheme(c),
      iconTheme: IconThemeData(color: c.text, size: 22),
      dividerColor: c.line,
      cardTheme: CardThemeData(
        color: c.bg2,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(e.radioTarjeta),
          side: e.bordeTarjeta ? BorderSide(color: c.line) : BorderSide.none,
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> st) => st.contains(WidgetState.dragged)
              ? c.accent
              : c.text3.withValues(alpha: 0.7),
        ),
      ),
      // Avisos breves: flotantes, redondeados y en contraste
      // invertido (claro sobre temas oscuros y viceversa).
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.text,
        contentTextStyle: TextStyle(
          fontFamily: NbFonts.ui,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: c.bg,
        ),
        // Sobre el color del texto el acento no se lee: la acción usa el fondo.
        actionTextColor: c.bg,
        shape: e.formaControl(),
        insetPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        elevation: 4,
      ),
    );
  }

  /// Tonal usa cápsulas; Suave y Nítido, esquinas de control contenidas.
  static OutlinedBorder _formaBoton(NbEstilo e) =>
      e.lenguaje == NbLenguaje.tonal ? const StadiumBorder() : e.formaControl();

  /// Las pestañas señalan la activa como la barra de abajo: subrayado tonal, cápsula en
  /// Suave y trazo corto en Nítido.
  static TabBarThemeData _pestanas(NbColors c, NbEstilo e) => TabBarThemeData(
    labelColor: c.accent,
    unselectedLabelColor: c.text2,
    dividerColor: c.line,
    indicatorSize: e.lenguaje == NbLenguaje.suave
        ? TabBarIndicatorSize.tab
        : TabBarIndicatorSize.label,
    indicator: switch (e.lenguaje) {
      NbLenguaje.tonal => UnderlineTabIndicator(
        borderSide: BorderSide(color: c.accent, width: 3),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
      NbLenguaje.suave => ShapeDecoration(
        color: c.soft,
        shape: const _CapsulaDePestana(),
      ),
      NbLenguaje.nitido => UnderlineTabIndicator(
        borderSide: BorderSide(color: c.accent, width: 2),
        insets: const EdgeInsets.symmetric(horizontal: 6),
      ),
    },
  );

  /// El relleno es el tono más alto, para que se vea también en hojas y diálogos.
  /// Tonal y Suave rellenan el campo; Nítido lo marca con un trazo inferior
  /// que se refuerza con el acento al enfocarlo.
  static InputDecorationTheme _campos(NbColors c, NbEstilo e) {
    if (e.campoSubrayado) {
      final BorderRadius arriba = BorderRadius.vertical(
        top: Radius.circular(e.radioControl),
      );
      return InputDecorationTheme(
        filled: true,
        fillColor: c.bg3,
        border: UnderlineInputBorder(
          borderRadius: arriba,
          borderSide: BorderSide(color: c.line2),
        ),
        enabledBorder: UnderlineInputBorder(
          borderRadius: arriba,
          borderSide: BorderSide(color: c.line2),
        ),
        focusedBorder: UnderlineInputBorder(
          borderRadius: arriba,
          borderSide: BorderSide(color: c.accent, width: 2),
        ),
      );
    }
    final OutlineInputBorder sinBorde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(
        e.lenguaje == NbLenguaje.tonal ? 14 : e.radioControl,
      ),
      borderSide: e.papel ? BorderSide(color: c.line2) : BorderSide.none,
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: c.bg3,
      border: sinBorde,
      enabledBorder: sinBorde,
      focusedBorder: sinBorde.copyWith(
        borderSide: BorderSide(color: c.accent, width: 1.5),
      ),
    );
  }

  /// Tonal: pista con contorno y pulsador que crece. Suave: pista limpia sin
  /// contorno. Nítido: contorno visible también encendido.
  static SwitchThemeData _interruptores(NbColors c, NbEstilo e) {
    return SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) => s.contains(WidgetState.selected)
            ? c.ink
            : (e.lenguaje == NbLenguaje.suave ? c.text : c.text3),
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) =>
            s.contains(WidgetState.selected) ? c.accent : c.bg3,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (Set<WidgetState> s) => switch (e.lenguaje) {
          NbLenguaje.suave => Colors.transparent,
          NbLenguaje.nitido =>
            s.contains(WidgetState.selected) ? c.accent : c.text3,
          NbLenguaje.tonal =>
            s.contains(WidgetState.selected) ? Colors.transparent : c.text3,
        },
      ),
      trackOutlineWidth: WidgetStatePropertyAll<double>(
        e.lenguaje == NbLenguaje.nitido ? 1.5 : 2,
      ),
    );
  }

  static TextTheme _textTheme(NbColors c) {
    TextStyle display(double size, FontWeight w) => TextStyle(
      fontFamily: NbFonts.display,
      fontSize: size,
      fontWeight: w,
      letterSpacing: -0.02 * size,
      color: c.text,
      height: 1.1,
    );
    TextStyle ui(double size, FontWeight w, Color color) => TextStyle(
      fontFamily: NbFonts.ui,
      fontSize: size,
      fontWeight: w,
      color: color,
    );

    return TextTheme(
      displaySmall: display(24, FontWeight.w800),
      headlineMedium: display(22, FontWeight.w800),
      headlineSmall: display(19, FontWeight.w800),
      titleLarge: display(18, FontWeight.w700),
      titleMedium: ui(15, FontWeight.w600, c.text),
      titleSmall: ui(13.5, FontWeight.w600, c.text),
      bodyLarge: ui(15, FontWeight.w500, c.text),
      bodyMedium: ui(13.5, FontWeight.w500, c.text2),
      bodySmall: ui(12.5, FontWeight.w500, c.text3),
      labelLarge: ui(13.5, FontWeight.w600, c.text),
      labelMedium: ui(12, FontWeight.w600, c.text2),
      labelSmall: ui(11, FontWeight.w600, c.text3),
    );
  }
}

/// La cápsula de la pestaña activa, con aire alrededor para no tocar las vecinas.
class _CapsulaDePestana extends StadiumBorder {
  const _CapsulaDePestana();

  static Rect _dentro(Rect r) =>
      Rect.fromLTRB(r.left + 3, r.top + 7, r.right - 3, r.bottom - 7);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      super.getOuterPath(_dentro(rect), textDirection: textDirection);

  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => super.paintInterior(
    canvas,
    _dentro(rect),
    paint,
    textDirection: textDirection,
  );
}
