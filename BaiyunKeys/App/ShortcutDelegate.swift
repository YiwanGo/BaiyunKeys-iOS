import UIKit

/// 处理桌面长按快捷方式的点击（冷启动 + 热启动两条路径）。
///
/// 不直接执行开锁 —— 只把 door id 写进 `pendingUnlockDoor`，
/// 跟 URL scheme / App Intent 走同一条通路，由 RootView 在场景 active 时接管。
/// 这样避开 SwiftUI App 拿不到窗口/蓝牙上下文的问题。
final class ShortcutDelegate: NSObject, UIApplicationDelegate {

    private static let shortcutType = "unlock"
    private static let doorKey = "door"

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 冷启动：从启动参数里取快捷方式
        if let item = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
            handle(item)
        }
        return true
    }

    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        // 热启动：App 已在后台，系统直接回调
        handle(shortcutItem)
        completionHandler(true)
    }

    private func handle(_ item: UIApplicationShortcutItem) {
        guard item.type == Self.shortcutType else { return }
        let doorID = item.userInfo?[Self.doorKey] as? String ?? ""
        // key 与 AppStore.Keys.pendingUnlockDoor 一致（那边是 private，这里照字面量）
        UserDefaults.standard.set(doorID, forKey: "pendingUnlockDoor")
        // App 已在前台时 scenePhase 不会变化，必须主动通知 RootView 去消费，
        // 否则这次点击写了 pending 却没人执行。
        NotificationCenter.default.post(name: .shortcutUnlockRequested, object: nil)
    }
}
