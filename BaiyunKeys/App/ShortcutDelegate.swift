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
        guard let doorID = item.userInfo?[Self.doorKey] as? String, !doorID.isEmpty else { return }

        // 一份写 UserDefaults 给冷启动兜底（RootView 还没注册通知时，靠
        // scenePhase.active 的 handlePendingIntent 读）；一份直接放通知 object
        // 给热启动精确传递——避免只走 UserDefaults 时和 handlePendingIntent 抢时序。
        UserDefaults.standard.set(doorID, forKey: "pendingUnlockDoor")
        NotificationCenter.default.post(name: .shortcutUnlockRequested, object: doorID)
    }
}
