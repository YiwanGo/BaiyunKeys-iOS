import Foundation
import UIKit

extension Notification.Name {
    /// 桌面长按快捷方式被点击（ShortcutDelegate 写入 pendingUnlockDoor 后发出）。
    static let shortcutUnlockRequested = Notification.Name("shortcutUnlockRequested")
}

/// 桌面图标长按弹出的快捷方式，每套可用门禁一条，点一下直接开那扇门。
/// 点击由 ShortcutDelegate 接收，写 pendingUnlockDoor 后通知 RootView 开锁——
/// 和 URL scheme / App Intent 走同一条通路（同一个 pending key）。
///
/// 只放前几条：系统对动态快捷方式的数量有上限，放太多反而挤掉别的。
/// iOS 动态 shortcut 的图标只能用系统类型，不能像安卓那样用 App 图标。
enum AppShortcuts {

    private static let maxShortcuts = 4

    static func sync(doors: [DoorConfig]) {
        let usable = doors.filter { $0.isUsable }.prefix(maxShortcuts)

        let items = usable.map { door in
            UIApplicationShortcutItem(
                type: "unlock",
                localizedTitle: door.displayName,
                localizedSubtitle: "开锁",
                icon: UIApplicationShortcutIcon(type: .favorite),
                userInfo: ["door": door.id as any NSSecureCoding]
            )
        }

        // 系统对快捷方式的写入偶发失败（比如后台限制），不该影响主流程
        UIApplication.shared.shortcutItems = Array(items)
    }
}
