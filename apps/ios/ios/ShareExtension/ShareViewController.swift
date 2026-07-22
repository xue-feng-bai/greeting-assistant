import UIKit
import UniformTypeIdentifiers

final class ShareViewController: UIViewController {
  private let appGroupId = "group.dev.feng.greeting.greetingAssistantIos"
  private let pendingImagesKey = "pending_shared_images"
  private let legacyPendingImageKey = "pending_shared_image"

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground

    let spinner = UIActivityIndicatorView(style: .large)
    spinner.translatesAutoresizingMaskIntoConstraints = false
    spinner.startAnimating()
    let label = UILabel()
    label.translatesAutoresizingMaskIntoConstraints = false
    label.text = "正在发送截图到打招呼助手…"
    label.textColor = .secondaryLabel
    label.font = .preferredFont(forTextStyle: .body)
    view.addSubview(spinner)
    view.addSubview(label)
    NSLayoutConstraint.activate([
      spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -18),
      label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      label.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 16),
    ])

    importImages()
  }

  private func importImages() {
    let providers = extensionContext?.inputItems
      .compactMap { $0 as? NSExtensionItem }
      .flatMap { $0.attachments ?? [] }
      .filter { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
      .prefix(10) ?? []
    guard !providers.isEmpty,
          let container = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupId
          ) else {
      finish()
      return
    }

    removePreviousSharedImages(in: container)
    let group = DispatchGroup()
    let lock = NSLock()
    var copiedPaths = Array<String?>(repeating: nil, count: providers.count)

    for (index, provider) in providers.enumerated() {
      group.enter()
      provider.loadFileRepresentation(forTypeIdentifier: UTType.image.identifier) {
        [weak self] sourceUrl, _ in
        defer { group.leave() }
        guard self != nil, let sourceUrl else { return }
        do {
          let extensionName = sourceUrl.pathExtension.isEmpty ? "png" : sourceUrl.pathExtension
          let destination = container.appendingPathComponent(
            "shared_\(UUID().uuidString).\(extensionName)"
          )
          try FileManager.default.copyItem(at: sourceUrl, to: destination)
          lock.lock()
          copiedPaths[index] = destination.path
          lock.unlock()
        } catch {
          return
        }
      }
    }

    group.notify(queue: .main) { [weak self] in
      guard let self else { return }
      let paths = copiedPaths.compactMap { $0 }
      guard !paths.isEmpty else {
        self.finish()
        return
      }
      let defaults = UserDefaults(suiteName: self.appGroupId)
      defaults?.removeObject(forKey: self.legacyPendingImageKey)
      defaults?.set(paths, forKey: self.pendingImagesKey)
      defaults?.synchronize()
      self.openHostApp()
    }
  }

  private func removePreviousSharedImages(in container: URL) {
    guard let urls = try? FileManager.default.contentsOfDirectory(
      at: container,
      includingPropertiesForKeys: nil
    ) else { return }
    for url in urls where url.lastPathComponent.hasPrefix("shared_") {
      try? FileManager.default.removeItem(at: url)
    }
  }

  private func openHostApp() {
    guard let url = URL(string: "greeting-assistant-ios://shared-image") else {
      finish()
      return
    }
    let selector = sel_registerName("openURL:")
    var responder: UIResponder? = self
    while let current = responder {
      if current.responds(to: selector) {
        current.perform(selector, with: url)
        finish(after: 0.35)
        return
      }
      responder = current.next
    }
    finish()
  }

  private func finish(after delay: TimeInterval = 0) {
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
      self?.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }
  }
}
