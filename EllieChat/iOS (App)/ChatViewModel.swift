//
//  ChatViewModel.swift
//  EllieChat
//
//  Business logic and managers for chat functionality
//

import Foundation
import Combine
import UIKit
import AuthenticationServices
import Security

// MARK: - Configuration Manager

class ConfigurationManager: ObservableObject {
    static let shared = ConfigurationManager()

    private let defaults = UserDefaults.standard
    private let serverDomainKey = "serverDomain"
    private let ssoEnabledKey = "ssoEnabled"
    private let defaultDomainKey = "DefaultServerDomain"
    private let defaultSSOKey = "DefaultSSOEnabled"

    @Published var serverDomain: String {
        didSet {
            defaults.set(serverDomain, forKey: serverDomainKey)
        }
    }

    @Published var ssoEnabled: Bool {
        didSet {
            defaults.set(ssoEnabled, forKey: ssoEnabledKey)
        }
    }

    var isConfigured: Bool {
        !serverDomain.isEmpty
    }

    var fullServerURL: String {
        "https://\(serverDomain)"
    }

    private init() {
        let infoPlistDomain = Bundle.main.object(forInfoDictionaryKey: defaultDomainKey) as? String
        let infoPlistSSO = Bundle.main.object(forInfoDictionaryKey: defaultSSOKey) as? Bool

        let storedDomain = defaults.string(forKey: serverDomainKey)
        self.serverDomain = storedDomain ?? infoPlistDomain ?? ""
        self.ssoEnabled = defaults.object(forKey: ssoEnabledKey) as? Bool ?? infoPlistSSO ?? true
    }

    func resetConfiguration() {
        serverDomain = ""
        ssoEnabled = true
        AuthenticationManager.shared.signOut()
        PersistenceManager.shared.clearAll()
    }
}

// MARK: - Authentication Manager (EntraID SSO)

class AuthenticationManager: ObservableObject {
    static let shared = AuthenticationManager()

    @Published var isAuthenticated = false
    @Published var userEmail: String?
    @Published var accessToken: String?

    private var clientId: String {
        Bundle.main.object(forInfoDictionaryKey: "EntraIDClientID") as? String ?? ""
    }

    private var tenantId: String {
        Bundle.main.object(forInfoDictionaryKey: "EntraIDTenantID") as? String ?? "common"
    }

    private var redirectURI: String {
        let bundleId = Bundle.main.bundleIdentifier ?? "elab.EllieChat"
        return "msauth.\(bundleId)://auth"
    }

    private let scopes = "openid profile email User.Read"

    private let accessTokenKey = "com.elliechat.accessToken"
    private let refreshTokenKey = "com.elliechat.refreshToken"
    private let userEmailKey = "com.elliechat.userEmail"
    private let tokenExpiryKey = "com.elliechat.tokenExpiry"

    private init() {
        loadStoredCredentials()
    }

    @MainActor
    func signInWithEntraID() async throws {
        guard !clientId.isEmpty else {
            throw AuthError.configurationMissing("EntraID Client ID not configured")
        }

        let authURL = buildAuthorizationURL()

        guard let url = URL(string: authURL) else {
            throw AuthError.invalidURL
        }

        let callbackURL = try await performWebAuthentication(url: url)

        guard let code = extractAuthorizationCode(from: callbackURL) else {
            throw AuthError.noAuthorizationCode
        }

        try await exchangeCodeForTokens(code: code)
    }

    func signOut() {
        deleteFromKeychain(key: accessTokenKey)
        deleteFromKeychain(key: refreshTokenKey)
        deleteFromKeychain(key: userEmailKey)
        UserDefaults.standard.removeObject(forKey: tokenExpiryKey)

        DispatchQueue.main.async {
            self.isAuthenticated = false
            self.accessToken = nil
            self.userEmail = nil
        }
    }

    @MainActor
    func refreshTokenIfNeeded() async {
        guard isAuthenticated else { return }

        if let expiryDate = UserDefaults.standard.object(forKey: tokenExpiryKey) as? Date {
            let fiveMinutesFromNow = Date().addingTimeInterval(300)
            if expiryDate < fiveMinutesFromNow {
                await refreshToken()
            }
        }
    }

    func getAuthorizationHeader() -> String? {
        guard let token = accessToken else { return nil }
        return "Bearer \(token)"
    }

    private func buildAuthorizationURL() -> String {
        let baseURL = "https://login.microsoftonline.com/\(tenantId)/oauth2/v2.0/authorize"
        let params = [
            "client_id": clientId,
            "response_type": "code",
            "redirect_uri": redirectURI,
            "scope": scopes,
            "response_mode": "query",
            "prompt": "select_account"
        ]

        let queryString = params.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }.joined(separator: "&")

        return "\(baseURL)?\(queryString)"
    }

    @MainActor
    private func performWebAuthentication(url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let session = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: "msauth.\(Bundle.main.bundleIdentifier ?? "elab.EllieChat")"
            ) { callbackURL, error in
                if let error = error {
                    if (error as NSError).code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                        continuation.resume(throwing: AuthError.userCancelled)
                    } else {
                        continuation.resume(throwing: AuthError.webAuthError(error.localizedDescription))
                    }
                    return
                }

                guard let callbackURL = callbackURL else {
                    continuation.resume(throwing: AuthError.noCallbackURL)
                    return
                }

                continuation.resume(returning: callbackURL)
            }

            session.presentationContextProvider = WebAuthContextProvider.shared
            session.prefersEphemeralWebBrowserSession = false

            if !session.start() {
                continuation.resume(throwing: AuthError.sessionStartFailed)
            }
        }
    }

    private func extractAuthorizationCode(from url: URL) -> String? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else {
            return nil
        }

        return queryItems.first(where: { $0.name == "code" })?.value
    }

    @MainActor
    private func exchangeCodeForTokens(code: String) async throws {
        let tokenURL = "https://login.microsoftonline.com/\(tenantId)/oauth2/v2.0/token"

        guard let url = URL(string: tokenURL) else {
            throw AuthError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let params = [
            "client_id": clientId,
            "scope": scopes,
            "code": code,
            "redirect_uri": redirectURI,
            "grant_type": "authorization_code"
        ]

        let body = params.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }.joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw AuthError.tokenExchangeFailed
        }

        let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)

        saveToKeychain(key: accessTokenKey, value: tokenResponse.accessToken)
        if let refreshToken = tokenResponse.refreshToken {
            saveToKeychain(key: refreshTokenKey, value: refreshToken)
        }

        let expiryDate = Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn))
        UserDefaults.standard.set(expiryDate, forKey: tokenExpiryKey)

        if let idToken = tokenResponse.idToken {
            decodeAndStoreUserInfo(from: idToken)
        }

        self.accessToken = tokenResponse.accessToken
        self.isAuthenticated = true
    }

    @MainActor
    private func refreshToken() async {
        guard let refreshToken = loadFromKeychain(key: refreshTokenKey) else {
            signOut()
            return
        }

        let tokenURL = "https://login.microsoftonline.com/\(tenantId)/oauth2/v2.0/token"

        guard let url = URL(string: tokenURL) else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let params = [
            "client_id": clientId,
            "scope": scopes,
            "refresh_token": refreshToken,
            "grant_type": "refresh_token"
        ]

        let body = params.map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.value)" }.joined(separator: "&")
        request.httpBody = body.data(using: .utf8)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
                signOut()
                return
            }

            let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)

            saveToKeychain(key: accessTokenKey, value: tokenResponse.accessToken)
            if let newRefreshToken = tokenResponse.refreshToken {
                saveToKeychain(key: refreshTokenKey, value: newRefreshToken)
            }

            let expiryDate = Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn))
            UserDefaults.standard.set(expiryDate, forKey: tokenExpiryKey)

            self.accessToken = tokenResponse.accessToken

        } catch {
            signOut()
        }
    }

    private func loadStoredCredentials() {
        if let token = loadFromKeychain(key: accessTokenKey),
           let email = loadFromKeychain(key: userEmailKey) {
            self.accessToken = token
            self.userEmail = email
            self.isAuthenticated = true
        }
    }

    private func decodeAndStoreUserInfo(from idToken: String) {
        let parts = idToken.split(separator: ".")
        guard parts.count >= 2 else { return }

        var base64 = String(parts[1])
        while base64.count % 4 != 0 {
            base64 += "="
        }

        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let email = json["preferred_username"] as? String ?? json["email"] as? String else {
            return
        }

        saveToKeychain(key: userEmailKey, value: email)
        DispatchQueue.main.async {
            self.userEmail = email
        }
    }

    private func saveToKeychain(key: String, value: String) {
        let data = value.data(using: .utf8)!

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]

        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    private func loadFromKeychain(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }

        return value
    }

    private func deleteFromKeychain(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - Web Auth Context Provider

class WebAuthContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = WebAuthContextProvider()

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            return ASPresentationAnchor()
        }
        return window
    }
}

// MARK: - Persistence Manager

class PersistenceManager {
    static let shared = PersistenceManager()

    private let defaults = UserDefaults.standard
    private let messagesKey = "chatMessages"
    private let conversationIdKey = "conversationId"
    private let parentMessageIdKey = "parentMessageId"

    private init() {}

    func saveMessages(_ messages: [ChatMessage]) {
        do {
            let data = try JSONEncoder().encode(messages)
            defaults.set(data, forKey: messagesKey)
        } catch {
            print("Failed to save messages: \(error)")
        }
    }

    func loadMessages() -> [ChatMessage] {
        guard let data = defaults.data(forKey: messagesKey) else {
            return []
        }

        do {
            return try JSONDecoder().decode([ChatMessage].self, from: data)
        } catch {
            print("Failed to load messages: \(error)")
            return []
        }
    }

    func clearMessages() {
        defaults.removeObject(forKey: messagesKey)
        defaults.removeObject(forKey: conversationIdKey)
        defaults.removeObject(forKey: parentMessageIdKey)
    }

    func saveConversationState(conversationId: String?, parentMessageId: String?) {
        if let convId = conversationId {
            defaults.set(convId, forKey: conversationIdKey)
        } else {
            defaults.removeObject(forKey: conversationIdKey)
        }

        if let parentId = parentMessageId {
            defaults.set(parentId, forKey: parentMessageIdKey)
        } else {
            defaults.removeObject(forKey: parentMessageIdKey)
        }
    }

    func loadConversationId() -> String? {
        defaults.string(forKey: conversationIdKey)
    }

    func loadParentMessageId() -> String? {
        defaults.string(forKey: parentMessageIdKey)
    }

    func saveState() {
        defaults.synchronize()
    }

    func loadState() {
        // State is loaded when managers are initialized
    }

    func clearAll() {
        clearMessages()
    }
}

// MARK: - Chat View Model

@MainActor
class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private var baseURL = ""
    private var authManager: AuthenticationManager?
    private var conversationId: String?
    private var parentMessageId: String?

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 120
        return URLSession(configuration: config)
    }()

    init() {
        messages = PersistenceManager.shared.loadMessages()
        conversationId = PersistenceManager.shared.loadConversationId()
        parentMessageId = PersistenceManager.shared.loadParentMessageId()
    }

    func configure(baseURL: String, authManager: AuthenticationManager) {
        self.baseURL = baseURL
        self.authManager = authManager
    }

    func connect() async {
        print("Connected to EllieChat server at \(baseURL)")
    }

    func sendMessage(_ text: String) async {
        let userMessage = ChatMessage(content: text, isUser: true)
        messages.append(userMessage)
        saveState()

        isLoading = true
        errorMessage = nil

        do {
            guard let url = URL(string: "\(baseURL)/api/ask") else {
                throw ChatError.invalidURL
            }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")

            if let authHeader = authManager?.getAuthorizationHeader() {
                request.setValue(authHeader, forHTTPHeaderField: "Authorization")
            }

            let chatRequest = ChatRequest(
                message: text,
                conversationId: conversationId,
                parentMessageId: parentMessageId
            )

            request.httpBody = try JSONEncoder().encode(chatRequest)

            let (data, response) = try await session.data(for: request)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw ChatError.invalidResponse
            }

            if httpResponse.statusCode == 401 {
                authManager?.signOut()
                throw ChatError.unauthorized
            }

            guard httpResponse.statusCode == 200 else {
                throw ChatError.serverError(statusCode: httpResponse.statusCode)
            }

            let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)

            if let error = chatResponse.error {
                throw ChatError.serverMessage(error)
            }

            if let convId = chatResponse.conversationId {
                conversationId = convId
            }
            if let msgId = chatResponse.messageId {
                parentMessageId = msgId
            }

            let assistantMessage = ChatMessage(
                content: chatResponse.message,
                isUser: false
            )
            messages.append(assistantMessage)
            saveState()

        } catch {
            errorMessage = error.localizedDescription
            let errorMsg = ChatMessage(
                content: "Sorry, I encountered an error: \(error.localizedDescription)",
                isUser: false
            )
            messages.append(errorMsg)
            saveState()
            print("Error sending message: \(error)")
        }

        isLoading = false
    }

    func clearChat() {
        messages.removeAll()
        conversationId = nil
        parentMessageId = nil
        PersistenceManager.shared.clearMessages()
    }

    private func saveState() {
        PersistenceManager.shared.saveMessages(messages)
        PersistenceManager.shared.saveConversationState(
            conversationId: conversationId,
            parentMessageId: parentMessageId
        )
    }
}
