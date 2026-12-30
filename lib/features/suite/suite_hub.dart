import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Enganche de NB Books Mobile con NB Hub Mobile (contrato de integración de la suite 1.1).
///
/// El vínculo de dispositivos de NB Mesh 1.1 es uno solo para toda la suite y lo hace
/// NB Hub Mobile con el código QR de NB Hub (`nbmesh:v1:…`). NB Books Mobile no aloja un
/// nodo propio ni ve claves: reconoce ese código, explica dónde se usa y abre NB Hub
/// Mobile si está instalado. La sincronización con NB Books del PC sigue por su
/// emparejamiento propio (docs/architecture/pc-contract.md).

/// Prefijo de las invitaciones de NB Mesh (contrato `mesh.md` de NB Hub).
const String prefijoNbMesh = 'nbmesh:v1:';

/// Paquete de Android de NB Hub Mobile.
const String paqueteNbHubMobile = 'com.nbhub.nb_hub_mobile';

/// Si el texto leído es una invitación de NB Mesh y no un código de NB Books.
bool esInvitacionNbMesh(String raw) {
  final String t = raw.trim();
  return t.length > prefijoNbMesh.length &&
      t.length <= 4096 &&
      t.toLowerCase().startsWith(prefijoNbMesh);
}

/// Acceso a NB Hub Mobile desde el sistema.
class NbHubMobile {
  const NbHubMobile([MethodChannel? canal])
    : _canal = canal ?? const MethodChannel('com.nbbooks/sistema');

  final MethodChannel _canal;

  /// Si NB Hub Mobile está instalado. En iOS no se puede saber sin un esquema
  /// registrado, así que responde falso y la interfaz lo explica sin botón.
  Future<bool> instalado() async {
    try {
      return await _canal.invokeMethod<bool>('hubInstalado') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Abre NB Hub Mobile. Con [invitacion] (`nbmesh:v1:…`), NB Hub Mobile la
  /// recoge y vincula el teléfono sin volver a escanear.
  Future<bool> abrir({String? invitacion}) async {
    try {
      return await _canal.invokeMethod<bool>('abrirHub', <String, Object?>{
            if (invitacion != null && esInvitacionNbMesh(invitacion))
              'uri': invitacion.trim(),
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Las rutas que se aceptan de fuera: las de NB Hub Mobile (`/libro/<id>`) y las de los
/// widgets.
final RegExp _rutaDeFuera = RegExp(
  r'^/(?:(?:libro|leer)/[A-Za-z0-9_-]{1,128}|escucha|audiolibros|biblioteca)$',
);

/// Ruta que pidió NB Hub Mobile o un widget al abrir NB Books, una sola vez.
Future<String?> rutaPendiente([MethodChannel? canal]) async {
  try {
    final String? r =
        await (canal ?? const MethodChannel('com.nbbooks/sistema'))
            .invokeMethod<String>('rutaPendiente');
    return r != null && _rutaDeFuera.hasMatch(r) ? r : null;
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}

final Provider<NbHubMobile> nbHubMobileProvider = Provider<NbHubMobile>(
  (Ref ref) => const NbHubMobile(),
);

/// Si NB Hub Mobile está instalado; se vuelve a preguntar al invalidarlo.
final FutureProvider<bool> nbHubInstaladoProvider = FutureProvider<bool>(
  (Ref ref) => ref.watch(nbHubMobileProvider).instalado(),
);
