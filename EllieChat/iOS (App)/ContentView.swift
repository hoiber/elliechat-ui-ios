//
//  ContentView.swift
//  EllieChat
//
//  Main SwiftUI views for the app
//

import SwiftUI
import Combine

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

        var domain = domainInput.trimmingCharacters(in: .whitespacesAndNewlines)
        domain = domain.replacingOccurrences(of: "https://", with: "")
        domain = domain.replacingOccurrences(of: "http://", with: "")
        domain = domain.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard !domain.isEmpty else {
            showError = true
            errorMessage = "Please enter a valid domain"
            isValidating = false
            return
        }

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

// MARK: - Message Bubble View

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

// MARK: - Preview Provider

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        RootView()
    }
}
