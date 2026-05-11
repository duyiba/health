import Foundation
import LocalAuthentication
import CryptoKit
import Security

// MARK: - Security Manager

/// Manages app-level security: FaceID/TouchID authentication and local data encryption
final class SecurityManager: ObservableObject {
    static let shared = SecurityManager()

    @Published var isUnlocked = false
    @Published var isBiometricsEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isBiometricsEnabled, forKey: "security.biometrics_enabled")
        }
    }

    private let context = LAContext()
    private let keychainService = "com.healtharchive.keychain"
    private var encryptionKey: SymmetricKey?

    private init() {
        self.isBiometricsEnabled = UserDefaults.standard.bool(forKey: "security.biometrics_enabled")
        loadOrGenerateEncryptionKey()
    }

    private func loadOrGenerateEncryptionKey() {
        if let keyData = try? readFromKeychain(key: "encryption_key") {
            encryptionKey = SymmetricKey(data: keyData)
        } else {
            let key = SymmetricKey(size: .bits256)
            encryptionKey = key
            key.withUnsafeBytes { raw in
                let data = Data(raw.bindMemory(to: UInt8.self))
                try? saveToKeychain(key: "encryption_key", data: data)
            }
        }
    }

    // MARK: - Biometric Authentication

    var biometricType: LABiometryType {
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        return context.biometryType
    }

    var biometricTypeName: String {
        switch biometricType {
        case .faceID: return "面容 ID"
        case .touchID: return "触控 ID"
        case .none: return "无"
        case .opticID: return "视控 ID"
        @unknown default: return "未知"
        }
    }

    func authenticate(reason: String = "解锁以查看健康数据") async -> Bool {
        guard isBiometricsEnabled else {
            await MainActor.run { isUnlocked = true }
            return true
        }

        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return false
        }

        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: reason
            )
            await MainActor.run { isUnlocked = success }
            return success
        } catch {
            await MainActor.run { isUnlocked = false }
            return false
        }
    }

    func lock() {
        isUnlocked = false
    }

    // MARK: - Encryption

    func generateEncryptionKey() -> SymmetricKey {
        let key = SymmetricKey(size: .bits256)
        encryptionKey = key
        return key
    }

    func encrypt(_ data: Data) throws -> Data {
        let key = encryptionKey ?? generateEncryptionKey()
        let sealed = try AES.GCM.seal(data, using: key)
        guard let combined = sealed.combined else {
            throw SecurityError.encryptionFailed
        }
        return combined
    }

    func decrypt(_ data: Data) throws -> Data {
        guard let key = encryptionKey else {
            throw SecurityError.noEncryptionKey
        }
        let sealedBox = try AES.GCM.SealedBox(combined: data)
        return try AES.GCM.open(sealedBox, using: key)
    }

    func encryptString(_ string: String) throws -> Data {
        guard let data = string.data(using: .utf8) else {
            throw SecurityError.encodingError
        }
        return try encrypt(data)
    }

    func decryptString(_ data: Data) throws -> String {
        let decrypted = try decrypt(data)
        guard let string = String(data: decrypted, encoding: .utf8) else {
            throw SecurityError.decodingError
        }
        return string
    }

    // MARK: - Keychain

    func saveToKeychain(key: String, data: Data) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw SecurityError.keychainError(status)
        }
    }

    func readFromKeychain(key: String) throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw SecurityError.keychainError(status)
        }
        return data
    }

    func deleteFromKeychain(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum SecurityError: LocalizedError {
    case noEncryptionKey
    case encodingError
    case decodingError
    case encryptionFailed
    case keychainError(OSStatus)

    var errorDescription: String? {
        switch self {
        case .noEncryptionKey: return "加密密钥未生成"
        case .encodingError: return "数据编码失败"
        case .decodingError: return "数据解码失败"
        case .encryptionFailed: return "数据加密失败"
        case .keychainError(let status): return "钥匙串操作失败 (OSStatus: \(status))"
        }
    }
}
