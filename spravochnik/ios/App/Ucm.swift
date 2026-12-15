import Foundation
import CryptoKit

struct PbxAccount {
    let ext: String
    let name: String
    let status: String
}

enum UcmError: LocalizedError {
    case api(String, Int)
    case bad
    var errorDescription: String? {
        switch self {
        case .api(let step, let code):
            if step == "login" || step == "challenge" {
                return "АТС не пустила: неверный логин или пароль API (код \(code))."
            }
            return "АТС ответила ошибкой \(code)."
        case .bad: return "АТС прислала непонятный ответ."
        }
    }
}

/// Самоподписанный сертификат АТС принимаем — она в локальной сети
private final class TrustLocal: NSObject, URLSessionDelegate {
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

/// Клиент нового HTTPS API Grandstream UCM (тот же, что у компьютерного справочника)
actor UcmClient {
    let key: String
    private let url: URL
    private let user: String
    private let pass: String
    private var cookie: String?
    private let session: URLSession

    init?(host: String, port: Int, user: String, pass: String) {
        let h = host.trimmingCharacters(in: .whitespaces)
        guard !h.isEmpty, let u = URL(string: "https://\(h):\(port)/api") else { return nil }
        url = u; self.user = user; self.pass = pass
        key = "\(h)|\(port)|\(user)|\(pass)"
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 8
        cfg.timeoutIntervalForResource = 15
        cfg.waitsForConnectivity = false
        session = URLSession(configuration: cfg, delegate: TrustLocal(), delegateQueue: nil)
    }

    private func post(_ request: [String: Any]) async throws -> [String: Any] {
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.setValue("application/json;charset=UTF-8", forHTTPHeaderField: "Content-Type")
        r.httpBody = try JSONSerialization.data(withJSONObject: ["request": request])
        let (data, _) = try await session.data(for: r)
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw UcmError.bad }
        return obj
    }

    private static func status(_ o: [String: Any]) -> Int {
        if let i = o["status"] as? Int { return i }
        if let s = o["status"] as? String, let i = Int(s) { return i }
        return -1
    }

    private static func md5(_ s: String) -> String {
        Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private func login() async throws {
        let ch = try await post(["action": "challenge", "user": user, "version": "1.0"])
        guard Self.status(ch) == 0, let challenge = (ch["response"] as? [String: Any])?["challenge"] as? String else {
            throw UcmError.api("challenge", Self.status(ch))
        }
        let lg = try await post(["action": "login", "user": user, "token": Self.md5(challenge + pass)])
        guard Self.status(lg) == 0, let c = (lg["response"] as? [String: Any])?["cookie"] as? String, !c.isEmpty else {
            throw UcmError.api("login", Self.status(lg))
        }
        cookie = c
    }

    private func call(_ request: [String: Any]) async throws -> [String: Any] {
        for attempt in 0..<2 {
            if cookie == nil { try await login() }
            var q = request
            q["cookie"] = cookie
            let r = try await post(q)
            let st = Self.status(r)
            if st == 0 { return r }
            cookie = nil                       // сессия истекла — войти заново и повторить один раз
            if attempt == 1 { throw UcmError.api(request["action"] as? String ?? "", st) }
        }
        throw UcmError.bad
    }

    func listAccounts() async throws -> [PbxAccount] {
        var out: [PbxAccount] = []
        var page = 1, total = 1
        repeat {
            let r = try await call(["action": "listAccount", "item_num": "1000", "page": String(page),
                                    "sidx": "extension", "sord": "asc",
                                    "options": "extension,account_type,fullname,status,addr,out_of_service"])
            let resp = r["response"] as? [String: Any] ?? [:]
            for a in resp["account"] as? [[String: Any]] ?? [] {
                let ext = "\(a["extension"] ?? "")".trimmingCharacters(in: .whitespaces)
                if ext.isEmpty { continue }
                out.append(PbxAccount(ext: ext,
                                      name: "\(a["fullname"] ?? "")".trimmingCharacters(in: .whitespaces),
                                      status: "\(a["status"] ?? "")".trimmingCharacters(in: .whitespaces)))
            }
            if let t = resp["total_page"] as? Int { total = t } else if let t = resp["total_page"] as? String, let i = Int(t) { total = i }
            page += 1
        } while page <= total && page < 50
        return out
    }

    /// Звонок с рабочего телефона: сначала зазвонит мой аппарат, после ответа АТС наберёт номер
    func dial(from caller: String, to number: String) async throws {
        let digits = number.filter { $0.isNumber || $0 == "+" }
        if digits.count <= 5 {
            _ = try await call(["action": "dialExtension", "caller": caller, "callee": digits])
        } else {
            _ = try await call(["action": "dialOutbound", "caller": caller, "outbound": digits.replacingOccurrences(of: "+", with: "")])
        }
    }

    static func describe(_ error: Error) -> String {
        if let e = error as? UcmError { return e.errorDescription ?? "Ошибка АТС" }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorTimedOut, NSURLErrorCannotConnectToHost, NSURLErrorCannotFindHost, NSURLErrorNetworkConnectionLost, NSURLErrorNotConnectedToInternet:
                return "Нет связи с АТС. Телефон должен быть в офисной сети Wi-Fi (или по VPN)."
            default: break
            }
        }
        return error.localizedDescription
    }
}

enum Keychain {
    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "uz.gpspravochnik.app",
         kSecAttrAccount as String: key]
    }

    static func set(_ value: String, for key: String) {
        SecItemDelete(base(key) as CFDictionary)
        guard !value.isEmpty else { return }
        var q = base(key)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(q as CFDictionary, nil)
    }

    static func get(_ key: String) -> String {
        var q = base(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return "" }
        return String(decoding: d, as: UTF8.self)
    }
}
