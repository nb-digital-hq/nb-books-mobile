import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Camino a los ajustes de la app cuando se negó un permiso (cámara del QR).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NBSistema") {
      let canal = FlutterMethodChannel(name: "com.nbbooks/sistema", binaryMessenger: registrar.messenger())
      canal.setMethodCallHandler { call, result in
        switch call.method {
        case "abrirAjustes":
          guard let url = URL(string: UIApplication.openSettingsURLString) else {
            result(false)
            return
          }
          UIApplication.shared.open(url) { ok in result(ok) }
        // iOS no deja saber si otra app está instalada sin un esquema propio
        // registrado por ella; NB Hub Mobile no publica ninguno. Se responde que
        // no, y la interfaz lo explica sin ofrecer un botón que fallaría.
        case "hubInstalado", "abrirHub":
          result(false)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}
