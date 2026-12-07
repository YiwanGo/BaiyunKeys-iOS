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

    /// 持有开锁实例：unlock 是异步流程（蓝牙扫描/连接回调），局部变量会被
    /// ARC 释放导致回调中断，必须静态持有。
    private static var activeUnlocker: UnlockService?

    /// 处理快捷方式，返回是否识别并处理。
    @discardableResult
    static func perform(_ item: UIApplicationShortcutItem?) -> Bool {
        guard let item, item.type == shortcutType else { return false }
        guard let doorID = item.userInfo?[doorKey] as? String, !doorID.isEmpty else { return false }

        let store = AppStore()
        let target: DoorConfig? = store.doors.first(where: { $0.id == doorID }).flatMap { $0.isUsable ? $0 : nil }
            ?? (store.current?.isUsable == true ? store.current : nil)
        guard let target else { return false }

        let unlocker = UnlockService()
        activeUnlocker = unlocker
        unlocker.unlock(target, store: store)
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
