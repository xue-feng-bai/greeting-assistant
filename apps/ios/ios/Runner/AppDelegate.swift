import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "GreetingIosBridge") else {
      return
    }
    let channel = FlutterMethodChannel(
      name: "dev.feng.greeting/ios_bridge",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return }
      switch call.method {
      case "recognizeText":
        guard
          let arguments = call.arguments as? [String: Any],
          let path = arguments["path"] as? String,
          !path.isEmpty
        else {
          result(FlutterError(code: "BAD_PATH", message: "图片路径无效", details: nil))
          return
        }
        self.recognizeText(at: path, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func recognizeText(at rawPath: String, result: @escaping FlutterResult) {
    let imageUrl: URL
    if rawPath.hasPrefix("file://"), let url = URL(string: rawPath) {
      imageUrl = url
    } else {
      imageUrl = URL(fileURLWithPath: rawPath)
    }

    DispatchQueue.global(qos: .userInitiated).async {
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .accurate
      request.usesLanguageCorrection = true
      request.recognitionLanguages = ["zh-Hans", "en-US"]
      request.minimumTextHeight = 0.008

      do {
        let handler = VNImageRequestHandler(url: imageUrl, options: [:])
        try handler.perform([request])
        let observations = (request.results ?? []).sorted { left, right in
          let verticalDelta = left.boundingBox.midY - right.boundingBox.midY
          if abs(verticalDelta) > 0.012 { return verticalDelta > 0 }
          return left.boundingBox.minX < right.boundingBox.minX
        }
        let text = observations.compactMap { $0.topCandidates(1).first?.string }
          .joined(separator: "\n")
        DispatchQueue.main.async { result(text) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(
            code: "VISION_OCR_FAILED",
            message: "Vision 识别失败：\(error.localizedDescription)",
            details: nil
          ))
        }
      }
    }
  }
}
