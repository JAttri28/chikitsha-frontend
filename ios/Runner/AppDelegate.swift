import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let storageChannel = FlutterMethodChannel(
        name: "swasthyasetu/storage",
        binaryMessenger: controller.binaryMessenger
      )
      storageChannel.setMethodCallHandler { call, result in
        guard call.method == "availableBytes" else {
          result(FlutterMethodNotImplemented)
          return
        }
        do {
          let attributes = try FileManager.default.attributesOfFileSystem(
            forPath: NSHomeDirectory()
          )
          guard let availableBytes = attributes[.systemFreeSize] as? NSNumber else {
            result(FlutterError(
              code: "storage_unavailable",
              message: "Available storage could not be determined.",
              details: nil
            ))
            return
          }
          result(availableBytes.int64Value)
        } catch {
          result(FlutterError(
            code: "storage_unavailable",
            message: "Available storage could not be determined.",
            details: nil
          ))
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
