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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiquidGlassNavigation") {
      registrar.register(LiquidGlassViewFactory(), withId: "surprising/liquid-glass")
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "GoogleLoginConfiguration") {
      let channel = FlutterMethodChannel(name: "surprising/google-login", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "isConfigured", let clientId = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        let expected = clientId.split(separator: ".").reversed().joined(separator: ".")
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]] ?? []
        let schemes = types.flatMap { $0["CFBundleURLSchemes"] as? [String] ?? [] }
        result(schemes.contains(expected))
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeviceInfo") {
      let channel = FlutterMethodChannel(name: "surprising/device-info", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { call, result in
        guard call.method == "getDeviceName" else {
          result(FlutterMethodNotImplemented)
          return
        }
        result(Self.resolveAppleDeviceName())
      }
    }
  }

  private static func resolveAppleDeviceName() -> String {
    var systemInfo = utsname()
    uname(&systemInfo)
    let rawId = withUnsafePointer(to: &systemInfo.machine) {
      $0.withMemoryRebound(to: CChar.self, capacity: 1) {
        String(validatingUTF8: $0) ?? ""
      }
    }
    let identifier: String
    if rawId == "i386" || rawId == "x86_64" || rawId == "arm64" {
      identifier = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? rawId
    } else {
      identifier = rawId
    }
    let model = mapAppleModel(identifier)
    let osLabel = UIDevice.current.userInterfaceIdiom == .pad ? "iPadOS" : "iOS"
    let version = UIDevice.current.systemVersion
    return version.isEmpty ? model : "\(model) · \(osLabel) \(version)"
  }

  private static func mapAppleModel(_ identifier: String) -> String {
    switch identifier {
    case "iPhone14,2": return "iPhone 13 Pro"
    case "iPhone14,3": return "iPhone 13 Pro Max"
    case "iPhone14,4": return "iPhone 13 mini"
    case "iPhone14,5": return "iPhone 13"
    case "iPhone14,6": return "iPhone SE"
    case "iPhone14,7": return "iPhone 14"
    case "iPhone14,8": return "iPhone 14 Plus"
    case "iPhone15,2": return "iPhone 14 Pro"
    case "iPhone15,3": return "iPhone 14 Pro Max"
    case "iPhone15,4": return "iPhone 15"
    case "iPhone15,5": return "iPhone 15 Plus"
    case "iPhone16,1": return "iPhone 15 Pro"
    case "iPhone16,2": return "iPhone 15 Pro Max"
    case "iPhone17,1": return "iPhone 16 Pro"
    case "iPhone17,2": return "iPhone 16 Pro Max"
    case "iPhone17,3": return "iPhone 16"
    case "iPhone17,4": return "iPhone 16 Plus"
    case "iPhone17,5": return "iPhone 16e"
    case "iPhone18,1": return "iPhone 17 Pro"
    case "iPhone18,2": return "iPhone 17 Pro Max"
    case "iPhone18,3": return "iPhone 17"
    case "iPhone18,4": return "iPhone Air"
    case let id where id.hasPrefix("iPad16,") || id.hasPrefix("iPad14,3") || id.hasPrefix("iPad14,4") || id.hasPrefix("iPad14,5") || id.hasPrefix("iPad14,6"):
      return "iPad Pro"
    case let id where id.hasPrefix("iPad14,8") || id.hasPrefix("iPad14,9") || id.hasPrefix("iPad14,10") || id.hasPrefix("iPad14,11") || id.hasPrefix("iPad13,16") || id.hasPrefix("iPad13,17"):
      return "iPad Air"
    case let id where id.hasPrefix("iPad14,1") || id.hasPrefix("iPad14,2") || id.hasPrefix("iPad16,1") || id.hasPrefix("iPad16,2"):
      return "iPad mini"
    case let id where id.hasPrefix("iPad"):
      return "iPad"
    case let id where id.hasPrefix("iPhone"):
      return "iPhone"
    default:
      return UIDevice.current.model
    }
  }
}
