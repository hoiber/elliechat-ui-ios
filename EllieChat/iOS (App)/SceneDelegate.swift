//
//  SceneDelegate.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import UIKit
import SwiftUI
import AuthenticationServices
import Security

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        // Load persisted state on launch
        PersistenceManager.shared.loadState()

        // Create the SwiftUI view
        let contentView = RootView()

        // Create a hosting controller to wrap the SwiftUI view
        let hostingController = UIHostingController(rootView: contentView)

        // Create and configure the window
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = hostingController
        window.makeKeyAndVisible()

        self.window = window
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Save state when entering background
        PersistenceManager.shared.saveState()
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Save state when resigning active
        PersistenceManager.shared.saveState()
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Refresh auth state when returning to foreground
        Task {
            await AuthenticationManager.shared.refreshTokenIfNeeded()
        }
    }
}

// MARK: - Root View (Handles Setup Flow)

struct RootView: View {
    @StateObject private var configManager = ConfigurationManager.shared
    @StateObject private var authManager = AuthenticationManager.shared

    var body: some View {
        Group {
            if !configManager.isConfigured {
                DomainSetupView()
            } else if configManager.ssoEnabled && !authManager.isAuthenticated {
                LoginView()
            } else {
                ChatContentView()
            }
        }
        .environmentObject(configManager)
        .environmentObject(authManager)
    }
}

// MARK: - Domain Setup View

struct DomainSetupView: View {
    @EnvironmentObject var configManager: ConfigurationManager
    @State private var domainInput = ""
    @State private var enableSSO = true
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isValidating = false

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Spacer()

                // App icon/branding
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.blue)

                Text("Welcome to EllieChat")
                    .font(.title)
                    .fontWeight(.bold)

                Text("Enter your organization's server domain to get started.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Spacer()

                // Domain input
                VStack(alignment: .leading, spacing: 8) {
                    Text("Server Domain")
                        .font(.headline)

                    TextField("elliechat.example.com", text: $domainInput)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)

                    Text("Example: elliechat.yourcompany.com")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)

                // SSO Toggle
                Toggle(isOn: $enableSSO) {
                    VStack(alignment: .leading) {
                        Text("Enable Single Sign-On")
                            .font(.headline)
                        Text("Use Microsoft Entra ID for authentication")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal)

                Spacer()

                // Continue button
                Button(action: validateAndSave) {
                    HStack {
                        if isValidating {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        }
                        Text(isValidating ? "Validating..." : "Continue")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(domainInput.isEmpty ? Color.gray : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(domainInput.isEmpty || isValidating)
                .padding(.horizontal)
                .padding(.bottom, 32)
            }
            .navigationBarHidden(true)
            .alert("Configuration Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func validateAndSave() {
        isValidating = true

        // Clean up domain input
        var domain = domainInput.trimmingCharacters(in: .whitespacesAndNewlines)
        domain = domain.replacingOccurrences(of: "https://", with: "")
        domain = domain.replacingOccurrences(of: "http://", with: "")
        domain = domain.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        // Validate domain format
        guard !domain.isEmpty else {
            showError = true
            errorMessage = "Please enter a valid domain"
            isValidating = false
            return
        }

        // Save configuration
        configManager.serverDomain = domain
        configManager.ssoEnabled = enableSSO

        isValidating = false
    }
}

// MARK: - Login View (SSO)

struct LoginView: View {
    @EnvironmentObject var configManager: ConfigurationManager
    @EnvironmentObject var authManager: AuthenticationManager
    @State private var isLoggingIn = false
    @State private var showError = false
    @State private var errorMessage = ""

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "person.badge.key.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.blue)

                Text("Sign In")
                    .font(.title)
                    .fontWeight(.bold)

                Text("Sign in with your organization's Microsoft account to continue.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Spacer()

                // Sign in button
                Button(action: performLogin) {
                    HStack {
                        if isLoggingIn {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "arrow.right.square.fill")
                        }
                        Text(isLoggingIn ? "Signing in..." : "Sign in with Microsoft")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(isLoggingIn)
                .padding(.horizontal)

                // Skip SSO option
                Button(action: skipSSO) {
                    Text("Continue without SSO")
                        .foregroundColor(.secondary)
                }
                .padding(.bottom, 32)
            }
            .navigationBarHidden(true)
            .alert("Sign In Error", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func performLogin() {
        isLoggingIn = true

        Task {
            do {
                try await authManager.signInWithEntraID()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isLoggingIn = false
        }
    }

    private func skipSSO() {
        configManager.ssoEnabled = false
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var configManager: ConfigurationManager
    @EnvironmentObject var authManager: AuthenticationManager
    @State private var domainInput = ""
    @State private var showSignOutConfirm = false
    @State private var showResetConfirm = false

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Server Configuration")) {
                    HStack {
                        Text("Domain")
                        Spacer()
                        Text(configManager.serverDomain)
                            .foregroundColor(.secondary)
                    }

                    Button("Change Domain") {
                        showResetConfirm = true
                    }
                    .foregroundColor(.red)
                }

                Section(header: Text("Authentication")) {
                    Toggle("Single Sign-On (SSO)", isOn: Binding(
                        get: { configManager.ssoEnabled },
                        set: { newValue in
                            if !newValue {
                                authManager.signOut()
                            }
                            configManager.ssoEnabled = newValue
                        }
                    ))

                    if configManager.ssoEnabled {
                        if authManager.isAuthenticated {
                            HStack {
                                Text("Signed in as")
                                Spacer()
                                Text(authManager.userEmail ?? "Unknown")
                                    .foregroundColor(.secondary)
                            }

                            Button("Sign Out") {
                                showSignOutConfirm = true
                            }
                            .foregroundColor(.red)
                        } else {
                            Text("Not signed in")
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section(header: Text("Data")) {
                    Button("Clear Chat History") {
                        PersistenceManager.shared.clearMessages()
                        NotificationCenter.default.post(name: .chatHistoryCleared, object: nil)
                    }
                    .foregroundColor(.red)
                }

                Section(header: Text("About")) {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .alert("Sign Out", isPresented: $showSignOutConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Sign Out", role: .destructive) {
                    authManager.signOut()
                }
            } message: {
                Text("Are you sure you want to sign out?")
            }
            .alert("Reset Configuration", isPresented: $showResetConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Reset", role: .destructive) {
                    configManager.resetConfiguration()
                    dismiss()
                }
            } message: {
                Text("This will reset the server domain and sign you out. You'll need to reconfigure the app.")
            }
        }
    }
}

// MARK: - Chat Content View

struct ChatContentView: View {
    @StateObject private var chatViewModel = ChatViewModel()
    @EnvironmentObject var configManager: ConfigurationManager
    @EnvironmentObject var authManager: AuthenticationManager
    @State private var messageText = ""
    @State private var showSettings = false

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Messages list
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(chatViewModel.messages) { message in
                                MessageBubbleView(message: message)
                                    .id(message.id)
                            }

                            if chatViewModel.isLoading {
                                HStack {
                                    ProgressView()
                                    Text("Ellie is thinking...")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                .padding()
                            }
                        }
                        .padding()
                    }
                    .onChange(of: chatViewModel.messages.count) { _ in
                        if let lastMessage = chatViewModel.messages.last {
                            withAnimation {
                                proxy.scrollTo(lastMessage.id, anchor: .bottom)
                            }
                        }
                    }
                }

                Divider()

                // Input area
                HStack(spacing: 12) {
                    TextField("Message Ellie...", text: $messageText)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .onSubmit {
                            sendMessage()
                        }

                    Button(action: sendMessage) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(messageText.isEmpty ? .gray : .blue)
                    }
                    .disabled(messageText.isEmpty || chatViewModel.isLoading)
                }
                .padding()
                .background(Color(UIColor.systemBackground))
            }
            .navigationTitle("EllieChat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(action: {
                            chatViewModel.clearChat()
                        }) {
                            Label("Clear Chat", systemImage: "trash")
                        }

                        Button(action: {
                            showSettings = true
                        }) {
                            Label("Settings", systemImage: "gear")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environmentObject(configManager)
                .environmentObject(authManager)
        }
        .onAppear {
            chatViewModel.configure(
                baseURL: configManager.fullServerURL,
                authManager: authManager
            )
            Task {
                await chatViewModel.connect()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .chatHistoryCleared)) { _ in
            chatViewModel.clearChat()
        }
    }

    private func sendMessage() {
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        Task {
            await chatViewModel.sendMessage(text)
            messageText = ""
        }
    }
}

struct MessageBubbleView: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.isUser {
                Spacer(minLength: 60)
            }

            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(message.isUser ? Color.blue : Color(UIColor.systemGray5))
                    .foregroundColor(message.isUser ? .white : .primary)
                    .cornerRadius(18)

                Text(message.timestamp, style: .time)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
            }

            if !message.isUser {
                Spacer(minLength: 60)
            }
        }
    }
}

// MARK: - Data Models

struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let content: String
    let isUser: Bool
    let timestamp: Date

    init(id: UUID = UUID(), content: String, isUser: Bool, timestamp: Date = Date()) {
        self.id = id
        self.content = content
        self.isUser = isUser
        self.timestamp = timestamp
    }
}

struct ChatRequest: Codable {
    let message: String
    let conversationId: String?
    let parentMessageId: String?
    let model: String

    init(message: String, conversationId: String? = nil, parentMessageId: String? = nil, model: String = "gpt-3.5-turbo") {
        self.message = message
        self.conversationId = conversationId
        self.parentMessageId = parentMessageId
        self.model = model
    }
}

struct ChatResponse: Codable {
    let message: String
    let conversationId: String?
    let messageId: String?
    let error: String?
}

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
        // Check for default domain in Info.plist / app config
        let infoPlistDomain = Bundle.main.object(forInfoDictionaryKey: defaultDomainKey) as? String
        let infoPlistSSO = Bundle.main.object(forInfoDictionaryKey: defaultSSOKey) as? Bool

        // Load from UserDefaults, falling back to Info.plist defaults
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

    // EntraID OAuth Configuration
    // These can be overridden via Info.plist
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

    // Keychain keys
    private let accessTokenKey = "com.elliechat.accessToken"
    private let refreshTokenKey = "com.elliechat.refreshToken"
    private let userEmailKey = "com.elliechat.userEmail"
    private let tokenExpiryKey = "com.elliechat.tokenExpiry"

    private init() {
        loadStoredCredentials()
    }

    // MARK: - Public Methods

    @MainActor
    func signInWithEntraID() async throws {
        guard !clientId.isEmpty else {
            throw AuthError.configurationMissing("EntraID Client ID not configured")
        }

        let authURL = buildAuthorizationURL()

        guard let url = URL(string: authURL) else {
            throw AuthError.invalidURL
        }

        // Perform OAuth flow using ASWebAuthenticationSession
        let callbackURL = try await performWebAuthentication(url: url)

        // Extract authorization code from callback
        guard let code = extractAuthorizationCode(from: callbackURL) else {
            throw AuthError.noAuthorizationCode
        }

        // Exchange code for tokens
        try await exchangeCodeForTokens(code: code)
    }

    func signOut() {
        // Clear stored credentials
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

        // Check if token is expired or about to expire (within 5 minutes)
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

    // MARK: - Private Methods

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

        // Store tokens
        saveToKeychain(key: accessTokenKey, value: tokenResponse.accessToken)
        if let refreshToken = tokenResponse.refreshToken {
            saveToKeychain(key: refreshTokenKey, value: refreshToken)
        }

        // Calculate and store expiry
        let expiryDate = Date().addingTimeInterval(TimeInterval(tokenResponse.expiresIn))
        UserDefaults.standard.set(expiryDate, forKey: tokenExpiryKey)

        // Decode user info from ID token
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
        // Add padding if needed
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

    // MARK: - Keychain Helpers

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

// Web Auth Presentation Context Provider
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

// Token Response Model
struct TokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String?
    let idToken: String?
    let scope: String?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
        case idToken = "id_token"
        case scope
    }
}

// Auth Errors
enum AuthError: LocalizedError {
    case configurationMissing(String)
    case invalidURL
    case noAuthorizationCode
    case userCancelled
    case webAuthError(String)
    case noCallbackURL
    case sessionStartFailed
    case tokenExchangeFailed

    var errorDescription: String? {
        switch self {
        case .configurationMissing(let detail):
            return "Configuration missing: \(detail)"
        case .invalidURL:
            return "Invalid authentication URL"
        case .noAuthorizationCode:
            return "No authorization code received"
        case .userCancelled:
            return "Sign in was cancelled"
        case .webAuthError(let message):
            return "Authentication error: \(message)"
        case .noCallbackURL:
            return "No callback URL received"
        case .sessionStartFailed:
            return "Failed to start authentication session"
        case .tokenExchangeFailed:
            return "Failed to exchange authorization code for tokens"
        }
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

    // MARK: - Messages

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

    // MARK: - Conversation State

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

    // MARK: - Full State

    func saveState() {
        // This is called from SceneDelegate when app enters background
        // The actual save happens via ChatViewModel notifications
        defaults.synchronize()
    }

    func loadState() {
        // State is loaded when managers are initialized
    }

    func clearAll() {
        clearMessages()
    }
}

// MARK: - View Model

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
        // Load persisted messages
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

            // Add authorization header if authenticated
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

            // Handle 401 - trigger re-authentication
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

enum ChatError: LocalizedError {
    case invalidURL
    case invalidResponse
    case serverError(statusCode: Int)
    case serverMessage(String)
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid server URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .serverError(let code):
            return "Server error: \(code)"
        case .serverMessage(let message):
            return message
        case .unauthorized:
            return "Session expired. Please sign in again."
        }
    }
}

// MARK: - Notification Names

extension Notification.Name {
    static let chatHistoryCleared = Notification.Name("chatHistoryCleared")
}
