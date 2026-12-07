import UIKit

/// 桌面长按快捷方式的处理。
///
/// 根因：App 是 scene-based（SwiftUI WindowGroup + Info.plist 的 SceneManifest），
/// Apple 明确说明 `application(_:performActionFor:)` 对 scene-based App **不会被调用**，
/// 必须用 SceneDelegate 的 `windowScene(_:performActionFor:)`。这就是
/// 「App 打开了但不开锁」的原因——回调根本没触发，前面几轮全改在没用的回调上。
///
/// 两条路径都直接开锁（像 UnlockInBackgroundIntent 那样用独立实例），不经过
/// 「写 pending → 通知 → RootView 消费」那条时序脆弱的链。
enum ShortcutAction {

    private static let shortcutType = "unlock"
    private static let doorKey = "door"

    /// 处理快捷方式：把 door id 落盘 + 发通知，交给 RootView 用 UI 上的 unlocker 执行。
    ///
    /// 不再在 delegate 里用独立 UnlockService 静默开锁 —— 那样失败了用户什么都看不到，
    /// 而且冷启动时权限/状态没就绪会直接失败。改为走 RootView 的正常开锁通路：
    /// scenePhase.active 一定会触发 handlePendingIntent 读 pending 开锁，且 UI 有可见状态。
    @discardableResult
    static func perform(_ item: UIApplicationShortcutItem?) -> Bool {
        guard let item, item.type == shortcutType else { return false }
        guard let doorID = item.userInfo?[doorKey] as? String, !doorID.isEmpty else { return false }

        // 落盘：scenePhase.active 的 handlePendingIntent 会读它
        UserDefaults.standard.set(doorID, forKey: "pendingUnlockDoor")
        // 通知：App 已在前台时 scenePhase 不变，靠通知触发消费
        NotificationCenter.default.post(name: .shortcutUnlockRequested, object: doorID)
        return true
    }
}

/// SceneDelegate：scene-based App 处理 Home screen quick action 的唯一正确入口。
/// 冷启动走 scene(_:willConnectTo:options:)，热启动走 windowScene(_:performActionFor:)。
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        _ = ShortcutAction.perform(connectionOptions.shortcutItem)
    }

    func windowScene(_ windowScene: UIWindowScene,
                     performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        completionHandler(ShortcutAction.perform(shortcutItem))
    }
}

/// AppDelegate：把 scene 配置指向我们的 SceneDelegate，让系统回调它。
/// SwiftUI 的 WindowGroup 仍负责建 window，我们只在 delegate 层处理 shortcut。
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}
