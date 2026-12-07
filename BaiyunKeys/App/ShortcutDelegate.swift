import UIKit

/// 处理桌面长按快捷方式的点击（冷启动 + 热启动两条路径）。
///
/// 不直接执行开锁 —— 只把 door id 写进 `pendingUnlockDoor`，
/// 跟 URL scheme / App Intent 走同一条通路，由 RootView 在场景 active 时接管。
/// 这样避开 SwiftUI App 拿不到窗口/蓝牙上下文的问题。
final class ShortcutDelegate: NSObject, UIApplicationDelegate {

    private static let shortcutType = "unlock"
    private static let doorKey = "door"

    /// 本次启动/回前台是桌面长按快捷方式触发的。RootView 的「打开即开锁 /
    /// 切回也开锁」看到它就永久跳过——不靠时间赛跑，确定性避免抢开默认门。
    /// 在 didFinishLaunching / performActionFor 一进来就设，不受回调顺序影响。
    private(set) static var shortcutLaunchActive = false
    private(set) static var shortcutDoorID: String?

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

        // 第一时间设标记：此后 RootView 的自动开锁路径一律跳过。
        Self.shortcutDoorID = doorID
        Self.shortcutLaunchActive = true
        // 时间戳落盘：RootView 的自动开锁闭包执行时查「最近 2 秒有没有 shortcut 点击」，
        // 这个窗口远大于系统回调延迟，确定性能挡住自动开锁，不靠定时器赛跑。
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "shortcutUnlockAt")

        // 一份写 UserDefaults 给冷启动兜底（RootView 还没注册通知时，靠
        // scenePhase.active 的 handlePendingIntent 读）；一份直接放通知 object
        // 给热启动精确传递——避免只走 UserDefaults 时和 handlePendingIntent 抢时序。
        UserDefaults.standard.set(doorID, forKey: "pendingUnlockDoor")
        NotificationCenter.default.post(name: .shortcutUnlockRequested, object: doorID)
    }
}
