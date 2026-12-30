import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_estilo.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/chip_pill.dart';
import '../../shared/widgets/sheet.dart';
import 'elenco.dart';
import 'escenario.dart';
import 'narrador_en_pantalla.dart';

/// Los nombres propios no se traducen.
const Map<String, String> _nombres = <String, String>{
  'ines': 'Inés',
  'bruno': 'Bruno',
  'amara': 'Amara',
  'teo': 'Teo',
  'yuki': 'Yuki',
  'dario': 'Darío',
  'vera': 'Vera',
  'otto': 'Otto',
};

String nombreDeNarrador(String quien) => _nombres[quien] ?? quien;

String _sala(String s) => switch (s) {
  'biblioteca' => tr('Biblioteca'),
  'estudio' => tr('Estudio de pódcast'),
  'cabana' => tr('Cabaña con lluvia'),
  'jardin' => tr('Jardín'),
  'azotea' => tr('Azotea de noche'),
  'cafe' => tr('Café'),
  _ => s,
};

String _asiento(String a) => switch (a) {
  'sillon' => tr('Sillón'),
  'sofa' => tr('Sofá'),
  'mecedora' => tr('Mecedora'),
  'estudio' => tr('Silla de estudio'),
  'puf' => tr('Puf'),
  _ => a,
};

String _esquina(String e) => switch (e) {
  'arriba-izquierda' => tr('Arriba a la izquierda'),
  'arriba-derecha' => tr('Arriba a la derecha'),
  'abajo-izquierda' => tr('Abajo a la izquierda'),
  _ => tr('Abajo a la derecha'),
};

String _tamano(String t) => switch (t) {
  'pequeno' => tr('Pequeño'),
  'grande' => tr('Grande'),
  _ => tr('Mediano'),
};

/// La hoja para elegir quién lee, dónde y cómo es, con él mismo arriba para ver cada
/// cambio según se elige.
Future<void> ajustarNarrador(BuildContext context) => mostrarHojaMenu<void>(
  context,
  cabecera: (BuildContext _) => const _VistaPrevia(),
  builder: (BuildContext _) => const AjustesDelNarrador(),
);

class _VistaPrevia extends ConsumerWidget {
  const _VistaPrevia();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Escenario e = ref.watch(escenarioProvider).value ?? const Escenario();
    if (!e.visible) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.estilo.radioTarjeta),
        child: SizedBox(
          height: math.min(210, MediaQuery.sizeOf(context).height * 0.34),
          child: NarradorEnPantalla(
            escenario: e,
            sonando: true,
            frase: tr('Así te voy a leer.'),
            conAjustes: false,
          ),
        ),
      ),
    );
  }
}

class AjustesDelNarrador extends ConsumerWidget {
  const AjustesDelNarrador({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final Escenario e = ref.watch(escenarioProvider).value ?? const Escenario();
    void cambiar(Escenario nuevo) => unawaited(
      ref.read(databaseProvider).fijarAjuste(kEscenario, nuevo.guardado),
    );
    void retocar(String clave, Object valor) =>
        cambiar(e.con(retoque: <String, Object>{...e.retoque, clave: valor}));

    final TextStyle rotulo = TextStyle(
      fontFamily: NbFonts.ui,
      fontSize: 13,
      fontWeight: FontWeight.w700,
      color: c.text2,
    );
    Widget grupo(String titulo, List<Widget> opciones) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(titulo, style: rotulo),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: opciones),
        ],
      ),
    );
    Widget colores(String titulo, String clave, List<String> lista) =>
        grupo(titulo, <Widget>[
          for (final (int i, String color) in lista.indexed)
            _Color(
              color: Color(
                0xff000000 | int.parse(color.substring(1), radix: 16),
              ),
              nombre: '$titulo ${i + 1}',
              elegido: e.rasgo(clave) == color,
              alTocar: () => retocar(clave, color),
            ),
        ]);
    Widget numero(String titulo, String clave, int cuantos) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 0),
      child: Row(
        children: <Widget>[
          SizedBox(width: 80, child: Text(titulo, style: rotulo)),
          Expanded(
            child: Slider(
              value: (e.rasgo(clave) as int).toDouble(),
              max: cuantos - 1,
              divisions: cuantos - 1,
              label: '${(e.rasgo(clave) as int) + 1}',
              semanticFormatterCallback: (double v) =>
                  '$titulo ${v.round() + 1}',
              onChanged: (double v) {
                if (v.round() != e.rasgo(clave)) retocar(clave, v.round());
              },
            ),
          ),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SwitchListTile(
          title: Text(tr('Narrador en pantalla')),
          subtitle: Text(
            tr('Un personaje te lee el libro mientras suena la voz.'),
          ),
          value: e.visible,
          onChanged: (bool v) => cambiar(e.con(visible: v)),
        ),
        if (e.visible) ...<Widget>[
          grupo(tr('Quién lee'), <Widget>[
            for (final String q in kElenco.keys)
              ChipPill(
                label: nombreDeNarrador(q),
                active: q == e.quien,
                onTap: () => cambiar(e.con(quien: q)),
              ),
          ]),
          grupo(tr('Dónde'), <Widget>[
            for (final (String cual, String nombre) in <(String, String)>[
              ('derecha', tr('Con el libro')),
              ('cuadro', tr('En una esquina')),
              ('completa', tr('Pantalla completa')),
            ])
              ChipPill(
                label: nombre,
                active: e.colocacion == cual,
                onTap: () => cambiar(e.con(colocacion: cual)),
              ),
          ]),
          if (e.enEsquina) ...<Widget>[
            grupo(tr('Esquina'), <Widget>[
              for (final String s in kEsquinas)
                ChipPill(
                  label: _esquina(s),
                  active: s == e.esquina,
                  onTap: () => cambiar(e.con(esquina: s)),
                ),
            ]),
            grupo(tr('Tamaño'), <Widget>[
              for (final String t in kTamanos)
                ChipPill(
                  label: _tamano(t),
                  active: t == e.tamano,
                  onTap: () => cambiar(e.con(tamano: t)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
              child: Text(
                tr(
                  'El texto lo rodea. También puedes arrastrarlo a otra esquina. En un PDF va con el libro, para no tapar la página.',
                ),
                style: rotulo.copyWith(fontWeight: FontWeight.w400),
              ),
            ),
          ],
          grupo(tr('Sala'), <Widget>[
            for (final String s in kSalas)
              ChipPill(
                label: _sala(s),
                active: s == e.sala,
                onTap: () => cambiar(e.con(sala: s)),
              ),
          ]),
          grupo(tr('Asiento'), <Widget>[
            for (final String a in kAsientos)
              ChipPill(
                label: _asiento(a),
                active: a == e.asiento,
                onTap: () => cambiar(e.con(asiento: a)),
              ),
          ]),
          SwitchListTile(
            title: Text(tr('Globo con lo que lee')),
            value: e.globo,
            onChanged: (bool v) => cambiar(e.con(globo: v)),
          ),
          ExpansionTile(
            title: Text(tr('Cambiar su aspecto')),
            shape: const Border(),
            children: <Widget>[
              colores(tr('Piel'), 'piel', kPieles),
              colores(tr('Pelo'), 'pelo', kPelos),
              colores(tr('Ropa'), 'arriba', kRopas),
              numero(tr('Peinado'), 'peinado', kPeinados),
              numero(tr('Prenda'), 'prenda', kPrendas),
              numero(tr('Gafas'), 'gafas', kGafas),
            ],
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

class _Color extends StatelessWidget {
  const _Color({
    required this.color,
    required this.nombre,
    required this.elegido,
    required this.alTocar,
  });
  final Color color;
  final String nombre;
  final bool elegido;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    return Semantics(
      button: true,
      selected: elegido,
      label: nombre,
      child: InkResponse(
        radius: 24,
        onTap: alTocar,
        child: Container(
          width: 40,
          height: 40,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: elegido ? c.accent : Colors.transparent,
              width: 2,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: c.line2),
            ),
          ),
        ),
      ),
    );
  }
}
