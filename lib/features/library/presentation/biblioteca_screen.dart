import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/barra_raiz.dart';
import '../../../app/tab_reselect.dart';
import '../../../shared/widgets/fila_horizontal.dart';
import '../../../shared/widgets/scroll_persistido.dart';
import '../../../core/di/providers.dart';
import '../../../core/i18n/i18n.dart';
import '../../../data/db/database.dart';
import '../../../shared/theme/nb_colors.dart';
import '../../../shared/theme/nb_theme.dart';
import '../../../shared/util/responsive.dart';
import '../../../shared/widgets/app_icons.dart';
import '../../../shared/widgets/chip_pill.dart';
import '../../../shared/widgets/sheet.dart';
import '../../offline/descargas.dart';
import '../../local_books/libros_del_telefono.dart';
import '../../sync/application/sync_controller.dart';
import '../application/biblioteca.dart';
import '../application/estantes.dart';
import '../application/librero.dart';
import 'catalogo_pc.dart';
import 'librero.dart';
import 'libro_widgets.dart';

const String kSubpestanaBiblioteca = 'navegacion.biblioteca';
final subpestanaBibliotecaProvider = Provider<int>((Ref ref) => 0);

/// Biblioteca: los libros y sus estanterías (autores, series, colecciones y
/// materias). Leer, terminar, descargar o del teléfono son filtros, no
/// secciones. Con el PC emparejado, una pestaña más enseña su catálogo entero.
class BibliotecaScreen extends ConsumerWidget {
  const BibliotecaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool conPc =
        ref.watch(syncProvider.select((EstadoSync s) => s.pc)) != null;
    final List<Widget> pestanas = <Widget>[
      Tab(text: tr('Libros')),
      for (final Estante e in Estante.values) Tab(text: e.plural),
      if (conPc) Tab(text: tr('Todo el PC')),
    ];
    ref.listen(colaDescargasProvider, (EstadoCola? antes, EstadoCola ahora) {
      if (!(antes?.activa ?? false) || ahora.activa) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_comoVa(ahora))));
    });
    return DefaultTabController(
      length: pestanas.length,
      initialIndex: ref
          .read(subpestanaBibliotecaProvider)
          .clamp(0, pestanas.length - 1),
      child: Column(
        children: <Widget>[
          BarraRaiz(titulo: tr('Biblioteca'), trailing: const _Menu()),
          if (ref.watch(
            colaDescargasProvider.select((EstadoCola q) => q.activa),
          ))
            const _DescargaMasiva(),
          TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            dividerColor: context.nb.line,
            tabs: pestanas,
          ),
          Expanded(
            child: _GuardarSubpestana(
              child: TabBarView(
                children: <Widget>[
                  const ScrollPersistido(
                    clave: 'biblioteca.libros',
                    child: ScrollArribaAlReseleccionar(
                      tab: 1,
                      child: _Libros(),
                    ),
                  ),
                  for (final Estante e in Estante.values)
                    ScrollPersistido(
                      clave: 'biblioteca.${e.name}',
                      child: _Estantes(estante: e),
                    ),
                  if (conPc) const CatalogoDelPc(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _comoVa(EstadoCola cola) => tr(
  '{hechos} completados · {fallos} fallidos · {total} en total',
  <String, Object?>{
    'hechos': cola.hechos,
    'fallos': cola.fallos,
    'total': cola.total,
  },
);

class _Menu extends ConsumerWidget {
  const _Menu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppDatabase db = ref.read(databaseProvider);
    final bool ocultar = ref.watch(ocultarTelefonoProvider).value ?? false;
    final bool conPc =
        ref.watch(syncProvider.select((EstadoSync s) => s.pc)) != null;
    final List<Edicion> porDescargar =
        (ref.watch(edicionesProvider).value ?? const <Edicion>[])
            .where(
              (Edicion e) =>
                  e.origen == 'pc' && e.huella != null && e.ruta == null,
            )
            .toList();
    final bool descargando = ref.watch(
      colaDescargasProvider.select((EstadoCola q) => q.activa),
    );
    return PopupMenuButton<String>(
      icon: const Icon(AppIcons.more),
      onSelected: (String v) async {
        switch (v) {
          case 'anadir':
            final r = await anadirLibrosDelTelefono(
              db,
              ref.read(documentosProvider),
              formatoNoAdmitido: () {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        tr(
                          'Este formato no se puede abrir en este dispositivo.',
                        ),
                      ),
                    ),
                  );
                }
              },
            );
            final String? aviso = avisoDeAnadidos(r, ocultos: ocultar);
            if (context.mounted && aviso != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(aviso),
                  persist: false,
                  action: ocultar
                      ? SnackBarAction(
                          label: tr('Mostrarlos'),
                          onPressed: () =>
                              db.fijarAjuste(kOcultarTelefono, '0'),
                        )
                      : null,
                ),
              );
            }
          case 'ocultar':
            await db.fijarAjuste(kOcultarTelefono, ocultar ? '0' : '1');
          case 'descargar':
            await ref
                .read(colaDescargasProvider.notifier)
                .iniciar(porDescargar);
          case 'elegir':
            await context.push(conPc ? '/seleccion' : '/emparejar');
        }
      },
      itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
        PopupMenuItem<String>(
          value: 'elegir',
          child: Text(
            conPc ? tr('Elegir libros del PC') : tr('Emparejar con el PC'),
          ),
        ),
        if (conPc)
          PopupMenuItem<String>(
            value: 'descargar',
            enabled: porDescargar.isNotEmpty && !descargando,
            child: Text(tr('Descargar todo')),
          ),
        PopupMenuItem<String>(
          value: 'anadir',
          child: Text(tr('Añadir libros del teléfono')),
        ),
        PopupMenuItem<String>(
          value: 'ocultar',
          child: Text(
            ocultar
                ? tr('Mostrar los libros del teléfono')
                : tr('Ocultar los libros del teléfono'),
          ),
        ),
      ],
    );
  }
}

class _Libros extends ConsumerWidget {
  const _Libros();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final AppDatabase db = ref.read(databaseProvider);
    final Filtro filtro = ref.watch(filtroProvider).value ?? Filtro.todos;
    final Orden orden = ref.watch(ordenProvider).value ?? Orden.recientes;
    final ModoDeVer modo =
        ref.watch(modoDeVerProvider).value ?? ModoDeVer.cuadricula;
    final List<Edicion> todos = ref.watch(librosVisiblesProvider);
    final bool hayTelefono = todos.any((Edicion e) => e.origen == 'telefono');
    final List<Edicion> lista = filtrarYOrdenar(
      todos,
      ref.watch(avanceProvider),
      filtro,
      orden,
    );

    final Widget chips = FilaHorizontal(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
      children: <Widget>[
        for (final Filtro f in Filtro.values)
          if (f != Filtro.telefono || hayTelefono || filtro == f)
            ChipPill(
              label: f.nombre,
              active: f == filtro,
              onTap: () => db.fijarAjuste(kFiltro, f.name),
            ),
      ],
    );

    final Widget cabecera = Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 8, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              lista.length == 1
                  ? tr('1 libro')
                  : tr('{n} libros', <String, Object?>{'n': lista.length}),
              style: TextStyle(
                fontFamily: NbFonts.ui,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: c.text3,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              final Orden? o = await mostrarHojaMenu<Orden>(
                context,
                builder: (BuildContext ctx) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final Orden x in Orden.values)
                      ListTile(
                        title: Text(x.nombre),
                        trailing: x == orden
                            ? const Icon(AppIcons.check)
                            : null,
                        onTap: () => Navigator.pop(ctx, x),
                      ),
                  ],
                ),
              );
              if (o != null) {
                await db.fijarAjuste(kOrden, o.name);
              }
            },
            icon: const Icon(AppIcons.sort, size: 18),
            label: Text(orden.nombre),
          ),
          IconButton(
            tooltip: tr('Cómo ver los libros'),
            icon: Icon(modo.icono, size: 20),
            onPressed: () => mostrarHojaMenu<void>(
              context,
              builder: (BuildContext _) => const _ComoVerlos(),
            ),
          ),
        ],
      ),
    );

    final Widget cuerpo;
    if (lista.isEmpty) {
      cuerpo = SliverFillRemaining(
        hasScrollBody: false,
        child: _Vacio(filtro: filtro, nada: todos.isEmpty),
      );
    } else if (modo == ModoDeVer.librero) {
      cuerpo = SliverPadding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 24),
        sliver: SliverLibrero(
          libros: lista,
          aspecto:
              ref.watch(aspectoDelLibreroProvider).value ??
              const AspectoDelLibrero(),
        ),
      );
    } else if (modo == ModoDeVer.cuadricula) {
      final int columnas = gridColumns(MediaQuery.sizeOf(context).width) + 1;
      cuerpo = SliverPadding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
        sliver: SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columnas,
            mainAxisSpacing: 18,
            crossAxisSpacing: 14,
            childAspectRatio: 0.48,
          ),
          itemCount: lista.length,
          itemBuilder: (BuildContext ctx, int i) =>
              TarjetaDeLibro(edicion: lista[i]),
        ),
      );
    } else {
      cuerpo = SliverList.builder(
        itemCount: lista.length,
        itemBuilder: (BuildContext ctx, int i) =>
            FilaDeLibro(edicion: lista[i]),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(syncProvider.notifier).sincronizar(),
      child: CustomScrollView(
        primary: true,
        slivers: <Widget>[
          SliverToBoxAdapter(child: chips),
          SliverToBoxAdapter(child: cabecera),
          cuerpo,
        ],
      ),
    );
  }
}

extension on ModoDeVer {
  IconData get icono => switch (this) {
    ModoDeVer.cuadricula => AppIcons.grid,
    ModoDeVer.lista => AppIcons.list,
    ModoDeVer.librero => AppIcons.shelves,
  };
}

/// Los tres modos y, con el librero puesto, su madera y su decoración. Los cambios se
/// ven detrás según se eligen.
class _ComoVerlos extends ConsumerWidget {
  const _ComoVerlos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppDatabase db = ref.read(databaseProvider);
    final ModoDeVer modo =
        ref.watch(modoDeVerProvider).value ?? ModoDeVer.cuadricula;
    final AspectoDelLibrero aspecto =
        ref.watch(aspectoDelLibreroProvider).value ?? const AspectoDelLibrero();

    Widget grupo(String titulo, List<Widget> opciones) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            titulo,
            style: TextStyle(
              fontFamily: NbFonts.ui,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: context.nb.text2,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: opciones),
        ],
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final ModoDeVer m in ModoDeVer.values)
          ListTile(
            leading: Icon(m.icono),
            title: Text(m.nombre),
            selected: m == modo,
            trailing: m == modo ? const Icon(AppIcons.check) : null,
            onTap: () {
              db.fijarAjuste(kModo, m.guardado);
              // El librero deja la hoja abierta: debajo se elige cómo es.
              if (m != ModoDeVer.librero) {
                Navigator.pop(context);
              }
            },
          ),
        if (modo == ModoDeVer.librero) ...<Widget>[
          grupo(tr('Madera'), <Widget>[
            for (final Madera m in Madera.values)
              ChipPill(
                label: switch (m) {
                  Madera.nogal => tr('Nogal'),
                  Madera.roble => tr('Roble'),
                  Madera.cerezo => tr('Cerezo'),
                  Madera.pino => tr('Pino'),
                  Madera.ebano => tr('Ébano'),
                  Madera.blanca => tr('Blanca'),
                },
                active: m == aspecto.madera,
                onTap: () => db.fijarAjuste(
                  kLibrero,
                  AspectoDelLibrero(m, aspecto.decoracion).guardado,
                ),
              ),
          ]),
          grupo(tr('Decoración'), <Widget>[
            for (final Decoracion d in Decoracion.values)
              ChipPill(
                label: switch (d) {
                  Decoracion.mixta => tr('Mixta'),
                  Decoracion.plantas => tr('Plantas'),
                  Decoracion.clasica => tr('Clásica'),
                  Decoracion.acogedora => tr('Acogedora'),
                  Decoracion.ninguna => tr('Ninguna'),
                },
                active: d == aspecto.decoracion,
                onTap: () => db.fijarAjuste(
                  kLibrero,
                  AspectoDelLibrero(aspecto.madera, d).guardado,
                ),
              ),
          ]),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

class _Vacio extends StatelessWidget {
  const _Vacio({required this.filtro, required this.nada});
  final Filtro filtro;
  final bool nada;

  @override
  Widget build(BuildContext context) {
    final NbColors c = context.nb;
    final String texto = nada
        ? tr('No hay libros. Elige del PC o añade del teléfono.')
        : switch (filtro) {
            Filtro.enCurso => tr('No estás leyendo nada ahora mismo.'),
            Filtro.sinEmpezar => tr('Ya empezaste todos tus libros.'),
            Filtro.terminados => tr('Todavía no has terminado ningún libro.'),
            Filtro.descargados => tr(
              'No hay libros descargados. Descarga uno desde su ficha.',
            ),
            _ => tr('No hay libros aquí.'),
          };
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(AppIcons.library, size: 40, color: c.text3),
          const SizedBox(height: 12),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.text2, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _Estantes extends ConsumerWidget {
  const _Estantes({required this.estante});
  final Estante estante;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final NbColors c = context.nb;
    final List<Grupo> grupos = agrupar(
      ref.watch(librosVisiblesProvider),
      estante,
      colecciones: ref.watch(coleccionesProvider).value ?? const <Coleccion>[],
    );
    if (grupos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            switch (estante) {
              Estante.autor => tr('Tus libros no tienen autoría todavía.'),
              Estante.serie => tr(
                'Ninguno de tus libros es parte de una serie.',
              ),
              Estante.coleccion => tr(
                'Las colecciones se crean en NB Books, en el PC, y llegan aquí con sus libros.',
              ),
              Estante.materia => tr('Tus libros no tienen materias todavía.'),
            },
            textAlign: TextAlign.center,
            style: TextStyle(color: c.text2, height: 1.4),
          ),
        ),
      );
    }
    return ListView.builder(
      primary: true,
      padding: const EdgeInsets.only(top: 6, bottom: 24),
      itemCount: grupos.length,
      itemBuilder: (BuildContext ctx, int i) =>
          FilaDeGrupo(grupo: grupos[i], estante: estante),
    );
  }
}

/// Cómo va la descarga de todos los libros, con su pausa y su cancelación. Solo está
/// mientras dura: se empieza desde el menú.
class _DescargaMasiva extends ConsumerWidget {
  const _DescargaMasiva();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EstadoCola cola = ref.watch(colaDescargasProvider);
    final ColaDescargas control = ref.read(colaDescargasProvider.notifier);
    final String? actual = cola.actual;
    final double avance = actual == null
        ? 0
        : ref.watch(descargaDe(actual)) ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: <Widget>[
          LinearProgressIndicator(
            value: ((cola.hechos + cola.fallos + avance) / cola.total).clamp(
              0.0,
              1.0,
            ),
          ),
          const SizedBox(height: 8),
          Text(_comoVa(cola)),
          Wrap(
            children: <Widget>[
              TextButton(
                onPressed: cola.pausada ? control.reanudar : control.pausar,
                child: Text(cola.pausada ? tr('Reanudar') : tr('Pausar')),
              ),
              TextButton(
                onPressed: control.cancelar,
                child: Text(tr('Cancelar')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuardarSubpestana extends ConsumerStatefulWidget {
  const _GuardarSubpestana({required this.child});
  final Widget child;

  @override
  ConsumerState<_GuardarSubpestana> createState() => _GuardarSubpestanaState();
}

class _GuardarSubpestanaState extends ConsumerState<_GuardarSubpestana> {
  TabController? _control;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _control?.removeListener(_guardar);
    _control = DefaultTabController.of(context)..addListener(_guardar);
  }

  void _guardar() {
    if (_control!.indexIsChanging) return;
    unawaited(
      ref
          .read(databaseProvider)
          .fijarAjuste(kSubpestanaBiblioteca, _control!.index.toString()),
    );
  }

  @override
  void dispose() {
    _control?.removeListener(_guardar);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
