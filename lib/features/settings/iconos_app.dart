import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/i18n.dart';

/// Los íconos para elegir: clave, nombre y color del disco. Los mismos que en NB Sound
/// Mobile, con el logotipo de NB Books. Cada uno es un `activity-alias` del manifiesto que
/// escribe `tool/generar_iconos.py`; una prueba comprueba que las tres listas coinciden.
/// Getter: los nombres se traducen en cada uso.
List<(String, String, Color)> get kIconosApp => <(String, String, Color)>[
  ('negro_puro', tr('Negro Puro (OLED)'), const Color(0xFF03C0E0)),
  ('arcilla_nocturna', tr('Arcilla Nocturna'), const Color(0xFFC35733)),
  ('arcilla_calida', tr('Arcilla Cálida'), const Color(0xFFA23F21)),
  ('oro_liquido', tr('Oro Líquido'), const Color(0xFFF2A10A)),
  ('oscuro_profundo', tr('Abismo Profundo'), const Color(0xFF29ACF6)),
  ('electrico_voltaje', tr('Voltaje Azul'), const Color(0xFF04CDE5)),
  ('lima_suave', tr('Lima Láser'), const Color(0xFF62DD56)),
  ('carmesi_nocturno', tr('Carmesí Nocturno'), const Color(0xFFE72C54)),
  ('aurora_boreal', tr('Aurora Boreal'), const Color(0xFF2498F5)),
  ('selva_neon', tr('Selva Neón'), const Color(0xFF46DC9F)),
  ('crepusculo_violeta', tr('Crepúsculo Violeta'), const Color(0xFFB14EE1)),
  ('cobalto_night', tr('Cobalto Nocturno'), const Color(0xFF4F90F9)),
  ('menta_fresh', tr('Menta Fresh'), const Color(0xFF149687)),
  ('carbono', tr('Carbono Frío'), const Color(0xFF8F9CB3)),
  ('vampiro_royal', tr('Vampiro Royal'), const Color(0xFFAD7FFA)),
  ('ambar_calido', tr('Ámbar Cálido'), const Color(0xFFFB8A4C)),
  ('nieve', tr('Nieve'), const Color(0xFF0296E9)),
  ('ocean_profundo', tr('Océano Abisal'), const Color(0xFF03A2BB)),
  ('galaxia', tr('Galaxia Púrpura'), const Color(0xFFAF58F5)),
  ('desierto_dorado', tr('Desierto Dorado'), const Color(0xFFFBC313)),
  ('bosque_mistico', tr('Bosque Místico'), const Color(0xFF6CB4A1)),
  ('fuego_solar', tr('Fuego Solar'), const Color(0xFFE67202)),
  ('sakura_nocturno', tr('Sakura Nocturno'), const Color(0xFFF85690)),
  ('glacial', tr('Glaciar Azul'), const Color(0xFF0270A4)),
  ('terminal_verde', tr('Terminal Verde'), const Color(0xFF2EDC0F)),
  ('sangre_dragon', tr('Sangre de Dragón'), const Color(0xFFDC0101)),
  ('prisma', tr('Prisma'), const Color(0xFF03C6B1)),
  ('lava', tr('Lava Negra'), const Color(0xFFE55102)),
  ('sepia', tr('Sepia Imperial'), const Color(0xFF6C4220)),
  ('medianoche', tr('Medianoche Azul'), const Color(0xFF2670AA)),
  ('esmeralda', tr('Esmeralda'), const Color(0xFF05B167)),
  ('titanio', tr('Titanio'), const Color(0xFF75A0B6)),
  ('coral_sunrise', tr('Coral Amanecer'), const Color(0xFFD0321E)),
  ('indigo_profundo', tr('Índigo Profundo'), const Color(0xFF5F68EA)),
  ('aurora_rosa', tr('Aurora Rosa'), const Color(0xFFEA15CD)),
  ('cafe_nocturno', tr('Café Nocturno'), const Color(0xFFCF7729)),
  ('obsidiana_neon', tr('Obsidiana Neón'), const Color(0xFF05C1D8)),
  ('hielo_oled', tr('Hielo OLED'), const Color(0xFF5CD2F9)),
  ('blanco_editorial', tr('Blanco Editorial'), const Color(0xFF0A5AC2)),
  ('oro_negro', tr('Oro Negro'), const Color(0xFFDFA70E)),
  ('jade_nocturno', tr('Jade Nocturno'), const Color(0xFF15BE72)),
  ('plasma_morado', tr('Plasma Morado'), const Color(0xFFB82CE8)),
  ('amanecer_sintetico', tr('Amanecer Sintético'), const Color(0xFFFA472B)),
  ('tinta_marina', tr('Tinta Marina'), const Color(0xFF237FDF)),
  ('frambuesa_dark', tr('Frambuesa Dark'), const Color(0xFFE61E62)),
  ('cielo_coral', tr('Cielo Coral'), const Color(0xFFD84533)),
  ('violeta_laser', tr('Violeta Láser'), const Color(0xFF7857FA)),
  ('acero_azul', tr('Acero Azul'), const Color(0xFF5994BC)),
  ('rosa_polar', tr('Rosa Polar'), const Color(0xFFA73A99)),
  ('circuito_verde', tr('Circuito Verde'), const Color(0xFF1AD544)),
  ('ultra_violeta', tr('Ultra Violeta'), const Color(0xFFAA35E9)),
  ('marfil_grafito', tr('Marfil Grafito'), const Color(0xFF19556A)),
  ('noche_arcade', tr('Noche Arcade'), const Color(0xFFF83FB5)),
  ('neon_citrico', tr('Neón Cítrico'), const Color(0xFFB4DC15)),
  ('cosmic_latte', tr('Latte Cósmico'), const Color(0xFFBF8B56)),
  ('turquesa_electrica', tr('Turquesa Eléctrica'), const Color(0xFF05BAC9)),
  ('magma_violeta', tr('Magma Violeta'), const Color(0xFFE01A82)),
  ('bruma_artica', tr('Bruma Ártica'), const Color(0xFF54A4B4)),
  ('cobre_oxidado', tr('Cobre Oxidado'), const Color(0xFFB86224)),
  ('sombra_lima', tr('Sombra Lima'), const Color(0xFF98C52D)),
  ('zafiro_medianoche', tr('Zafiro Medianoche'), const Color(0xFF2D67C4)),
  ('rosa_quimera', tr('Rosa Quimera'), const Color(0xFFE32571)),
  ('grafito_radioactivo', tr('Grafito Radioactivo'), const Color(0xFF7AC033)),
];

/// El disco del ícono de fábrica (`assets/images/logo.svg`).
const Color kDiscoDeFabrica = Color(0xFFFEB61A);

/// El ícono puesto, o el que se pondrá al salir de la app; vacío para el de fábrica. Lo sabe
/// el sistema: aquí no se guarda.
class IconoDeLaApp extends AsyncNotifier<String> {
  static const MethodChannel _canal = MethodChannel('com.nbbooks/inicio');

  @override
  Future<String> build() async {
    try {
      return await _canal.invokeMethod<String>('icono') ?? '';
    } on PlatformException {
      return '';
    } on MissingPluginException {
      return '';
    }
  }

  /// Devuelve si se pudo pedir.
  Future<bool> elegir(String clave) async {
    try {
      await _canal.invokeMethod<void>('ponerIcono', clave);
      state = AsyncData<String>(clave);
      return true;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

final AsyncNotifierProvider<IconoDeLaApp, String> iconoDeLaAppProvider =
    AsyncNotifierProvider<IconoDeLaApp, String>(IconoDeLaApp.new);
