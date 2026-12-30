import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/di/providers.dart';
import '../../core/i18n/i18n.dart';
import '../../shared/theme/nb_colors.dart';
import '../../shared/theme/nb_theme.dart';
import '../../shared/widgets/app_icons.dart';
import '../../shared/widgets/sheet.dart';
import 'ajustes_del_narrador.dart';
import 'voz_del_telefono.dart';

/// Con qué voz lee el teléfono y a qué ritmo. Cada una se oye antes de elegirla.
///
/// `idioma` es el del libro abierto: sus voces van primero. `alOir` calla lo que estuviera
/// leyendo, que usa el mismo sintetizador.
Future<void> ajustarVoz(
  BuildContext context, {
  String? idioma,
  Future<void> Function()? alOir,
}) => mostrarHojaMenu<void>(
  context,
  builder: (BuildContext _) => AjustesDeVoz(idioma: idioma, alOir: alOir),
);

/// De dónde es la voz, si se sabe decir; si no, su código.
String _region(String locale) =>
    switch (locale.replaceAll('_', '-').split('-').last.toUpperCase()) {
      'ES' => tr('España'),
      'MX' => tr('México'),
      'US' => tr('Estados Unidos'),
      'GB' => tr('Reino Unido'),
      'AU' => tr('Australia'),
      'IN' => tr('India'),
      'BR' => tr('Brasil'),
      'PT' => tr('Portugal'),
      _ => locale,
    };

String _frase(String lengua) => switch (lengua) {
  'en' => 'Today we open a new book. I will read, and you imagine.',
  'pt' => 'Hoje abrimos um livro novo. Eu leio, e você imagina.',
  'fr' => 'Aujourd’hui, nous ouvrons un nouveau livre.',
  'it' => 'Oggi apriamo un libro nuovo.',
  'de' => 'Heute öffnen wir ein neues Buch.',
  _ => 'Hoy abrimos un libro nuevo. Yo leo, y tú imaginas.',
};

class AjustesDeVoz extends ConsumerStatefulWidget {
  const AjustesDeVoz({super.key, this.idioma, this.alOir});

  final String? idioma;
  final Future<void> Function()? alOir;

  @override
  ConsumerState<AjustesDeVoz> createState() => _AjustesDeVozState();
}

class _AjustesDeVozState extends ConsumerState<AjustesDeVoz> {
  late final FlutterTts _tts;
  List<VozDelTelefono>? _voces;

  /// La que suena, y cuál de las veces: una que se pisa con otra no apaga su botón.
  String? _suena;
  int _turno = 0;
  double? _arrastrando;

  @override
  void initState() {
    super.initState();
    _tts = ref.read(ttsProvider);
    unawaited(_cargar());
  }

  @override
  void dispose() {
    if (_suena != null) unawaited(_tts.stop());
    super.dispose();
  }

  Future<void> _cargar() async {
    List<VozDelTelefono> voces = const <VozDelTelefono>[];
    try {
      voces = await vocesDelTelefono(_tts);
    } on PlatformException {
      // Sin sintetizador no hay voces, y eso ya se dice.
    }
    if (mounted) setState(() => _voces = voces);
  }

  Future<void> _oir(VozDelTelefono voz, double ritmo) async {
    final int turno = ++_turno;
    setState(() => _suena = voz.id);
    try {
      await widget.alOir?.call();
      await _tts.stop();
      if (!mounted || turno != _turno) return;
      _tts.setProgressHandler((_, _, _, _) {});
      await _tts.setVoice(voz.pedido);
      await _tts.setSpeechRate(ritmo);
      await _tts.awaitSpeakCompletion(true);
      if (!mounted || turno != _turno) return;
      await _tts.speak(_frase(voz.lengua));
    } on PlatformException {
      if (mounted && turno == _turno) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(tr('Esta voz no ha podido sonar.'))),
        );
      }
    } finally {
      if (mounted && turno == _turno) setState(() => _suena = null);
    }
  }

  Future<void> _callar() async {
    _turno++;
    setState(() => _suena = null);
    await _tts.stop();
  }

  void _guardar(PreferenciaDeVoz p) => unawaited(
    ref.read(databaseProvider).fijarAjuste(kVozDelTelefono, p.guardado),
  );

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final PreferenciaDeVoz p =
        ref.watch(preferenciaDeVozProvider).value ?? const PreferenciaDeVoz();
    final List<VozDelTelefono>? voces = _voces;
    final VozDelTelefono? lee = voces == null
        ? null
        : p.para(widget.idioma, voces);
    final double ritmo = _arrastrando ?? p.ritmo;

    // Primero las del idioma del libro, y detrás las de los demás.
    final Map<String, List<VozDelTelefono>> porLengua =
        <String, List<VozDelTelefono>>{};
    for (final VozDelTelefono v in voces ?? const <VozDelTelefono>[]) {
      (porLengua[v.lengua] ??= <VozDelTelefono>[]).add(v);
    }
    final List<VozDelTelefono> suyas =
        porLengua.remove(lee?.lengua) ?? const <VozDelTelefono>[];

    Widget fila(VozDelTelefono v, int n) {
      final bool elegida = p.para(v.lengua, voces!)?.id == v.id;
      final bool suena = _suena == v.id;
      final String nombre = tr('Voz {n}', <String, Object?>{'n': n});
      return ListTile(
        selected: elegida,
        leading: Icon(
          elegida ? AppIcons.check : AppIcons.narrator,
          color: elegida ? c.accent : c.text3,
        ),
        title: Text(nombre),
        subtitle: Text(_region(v.locale)),
        trailing: TextButton.icon(
          icon: Icon(suena ? AppIcons.stopVoice : AppIcons.play, size: 18),
          label: Text(suena ? tr('Parar') : tr('Oír')),
          onPressed: () => unawaited(suena ? _callar() : _oir(v, ritmo)),
        ),
        // Elegirla también la hace sonar.
        onTap: () {
          _guardar(
            p.con(porIdioma: <String, String>{...p.porIdioma, v.lengua: v.id}),
          );
          unawaited(_oir(v, ritmo));
        },
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ListTile(
          leading: const Icon(AppIcons.narrator),
          title: Text(tr('Narrador en pantalla')),
          subtitle: Text(
            tr('Un personaje te lee el libro mientras suena la voz.'),
          ),
          trailing: const Icon(AppIcons.chevronRight),
          onTap: () {
            final NavigatorState n = Navigator.of(context);
            n.pop();
            unawaited(ajustarNarrador(n.context));
          },
        ),
        ListTile(
          title: Text(tr('Velocidad de lectura en voz alta')),
          trailing: Text(
            '${(ritmo * 200).round()} %',
            style: TextStyle(fontFamily: NbFonts.ui, color: c.text2),
          ),
        ),
        Slider(
          value: ritmo,
          min: kRitmoMinimo,
          max: kRitmoMaximo,
          divisions: 10,
          label: '${(ritmo * 200).round()} %',
          onChanged: (double v) => setState(() => _arrastrando = v),
          onChangeEnd: (double v) {
            _guardar(p.con(ritmo: v));
            setState(() => _arrastrando = null);
            if (lee != null) unawaited(_oir(lee, v));
          },
        ),
        if (voces == null)
          const Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (voces.isEmpty)
          ListTile(title: Text(tr('No hay voces locales disponibles.')))
        else ...<Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
            child: Text(
              tr(
                'Toca una voz para que lea tus libros en este idioma. Suena al momento.',
              ),
              style: TextStyle(
                fontFamily: NbFonts.ui,
                fontSize: 13,
                color: c.text2,
              ),
            ),
          ),
          for (final (int i, VozDelTelefono v) in suyas.indexed) fila(v, i + 1),
          if (porLengua.isNotEmpty)
            ExpansionTile(
              title: Text(tr('Otros idiomas')),
              shape: const Border(),
              children: <Widget>[
                for (final MapEntry<String, List<VozDelTelefono>> g
                    in porLengua.entries)
                  ExpansionTile(
                    title: Text(_lengua(g.key)),
                    shape: const Border(),
                    children: <Widget>[
                      for (final (int i, VozDelTelefono v) in g.value.indexed)
                        fila(v, i + 1),
                    ],
                  ),
              ],
            ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// En su propia lengua, que es como la busca quien la habla.
String _lengua(String codigo) => switch (codigo) {
  'es' => 'Español',
  'en' => 'English',
  'pt' => 'Português',
  'fr' => 'Français',
  'it' => 'Italiano',
  'de' => 'Deutsch',
  'ca' => 'Català',
  _ => codigo.toUpperCase(),
};
