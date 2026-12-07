import AVFoundation
import CoreBluetooth
import LocalAuthentication
import SwiftUI
import UIKit

enum PermissionState: String, Equatable {
    case granted
    case notDetermined
    case denied
    case restricted
    case unavailable

    var label: String {
        switch self {
        case .granted:       return "已授权"
        case .notDetermined: return "未请求"
        case .denied:        return "未授权"
        case .restricted:    return "受限"
        case .unavailable:   return "不可用"
        }
    }

    /// 未请求可以弹系统授权框；已拒绝只能跳系统设置。
    var canRequest: Bool { self == .notDetermined }
    var canOpenSettings: Bool { self == .denied }
}

/// 启动统一检查并申请本 App 需要的权限，同时给「关于」页展示实时状态。
final class PermissionManager: NSObject, ObservableObject {
    static let shared = PermissionManager()

    @Published private(set) var bluetooth: PermissionState = .notDetermined
    @Published private(set) var camera: PermissionState = .notDetermined
    @Published private(set) var biometric: PermissionState = .unavailable

    /// 必须强持有，否则 CBCentralManager 释放后不会回调授权状态。
    private var central: CBCentralManager?

    private override init() {
        super.init()
        refresh()
    }

    /// 只读系统当前状态，不会弹授权框。
    func refresh() {
        let bt = Self.mapBluetooth(CBManager.authorization)
        let cam = Self.mapCamera(AVCaptureDevice.authorizationStatus(for: .video))

        var error: NSError?
        let bio: PermissionState = LAContext().canEvaluatePolicy(
            .deviceOwnerAuthentication, error: &error
        ) ? .granted : .unavailable

        DispatchQueue.main.async {
            self.bluetooth = bt
            self.camera = cam
            self.biometric = bio
        }
    }

    /// 启动时检查所有权限；未决定的立刻申请。
    func requestAllIfNeeded() async {
        refresh()
        requestBluetoothIfNeeded()
        await requestCameraIfNeeded()
        // Face ID / Touch ID 没有独立的授权状态 API。
        // 开启「启用生物识别」后，RootView 冷启动时会调用 evaluatePolicy，那时系统弹框授权。
    }

    /// 创建 CBCentralManager 是触发蓝牙授权框的唯一方式。
    func requestBluetoothIfNeeded() {
        guard CBManager.authorization == .notDetermined else {
            refresh()
            return
        }
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main)
        }
    }

    func requestCameraIfNeeded() async {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined else {
            refresh()
            return
        }
        let granted = await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .video) { allowed in
                continuation.resume(returning: allowed)
            }
        }
        _ = granted
        refresh()
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private static func mapBluetooth(_ value: CBManagerAuthorization) -> PermissionState {
        switch value {
        case .allowedAlways: return .granted
        case .notDetermined: return .notDetermined
        case .denied:        return .denied
        case .restricted:    return .restricted
        @unknown default:    return .unavailable
        }
    }

    private static func mapCamera(_ value: AVAuthorizationStatus) -> PermissionState {
        switch value {
        case .authorized:      return .granted
        case .notDetermined:   return .notDetermined
        case .denied:          return .denied
        case .restricted:      return .restricted
        @unknown default:      return .unavailable
        }
    }
}

extension PermissionManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        refresh()
    }
}
