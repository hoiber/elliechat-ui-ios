//
//  ContentView.swift
//  EllieChat
//
//  LibreChat WebView wrapper with URL configuration.
//

import SwiftUI
import WebKit
import Combine
import os.log

// MARK: - Main Content View

struct ContentView: View {
    @StateObject private var appState = AppState()

    var body: some View {
        if let url = appState.libreChatURL {
            LibreChatWebView(url: url, appState: appState)
        } else {
            URLEntryView(appState: appState)
        }
    }
}

// MARK: - URL Entry View

struct URLEntryView: View {
    @ObservedObject var appState: AppState
    @State private var urlString = ""
    @State private var errorMessage: String?
    @State private var isConnecting = false
    @FocusState private var isURLFieldFocused: Bool

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Spacer()

                Image("LargeIcon")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 100, height: 100)
                    .cornerRadius(22)

                Text(appState.appName)
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("Connect to your LibreChat instance")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Instance URL")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    TextField("https://chat.example.com", text: $urlString)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .keyboardType(.URL)
                        .textContentType(.URL)
                        .focused($isURLFieldFocused)
                        .onSubmit { connect() }
                }
                .padding(.horizontal, 32)

                if let error = errorMessage {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 32)
                }

                Button(action: connect) {
                    Group {
                        if isConnecting {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Text("Connect")
                                .fontWeight(.semibold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                }
                .background(canConnect ? Color.blue : Color.gray)
                .foregroundColor(.white)
                .cornerRadius(12)
                .padding(.horizontal, 32)
                .disabled(!canConnect)

                Spacer()
                Spacer()
            }
            .navigationBarHidden(true)
            .onTapGesture {
                isURLFieldFocused = false
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var canConnect: Bool {
        !urlString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isConnecting
    }

    private func connect() {
        isURLFieldFocused = false
        errorMessage = nil

        let trimmedURL = urlString.trimmingCharacters(in: .whitespacesAndNewlines)

        // Validate URL format
        guard let validatedURL = validateAndNormalizeURL(trimmedURL) else {
            errorMessage = "Please enter a valid URL"
            return
        }

        // Security check - only allow HTTPS in production
        #if !DEBUG
        if validatedURL.scheme != "https" {
            errorMessage = "Secure connection (HTTPS) required"
            return
        }
        #endif

        isConnecting = true

        // Validate server is reachable and responds correctly
        validateServer(url: validatedURL) { result in
            DispatchQueue.main.async {
                isConnecting = false

                switch result {
                case .success:
                    appState.setLibreChatURL(validatedURL)
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Validates and normalizes the URL string.
    /// - Parameter urlString: The raw URL string from user input
    /// - Returns: A valid URL or nil if invalid
    private func validateAndNormalizeURL(_ urlString: String) -> URL? {
        var urlStr = urlString

        // Add https:// if no scheme provided
        if !urlStr.hasPrefix("http://") && !urlStr.hasPrefix("https://") {
            urlStr = "https://" + urlStr
        }

        // Remove trailing slash for consistency
        if urlStr.hasSuffix("/") {
            urlStr = String(urlStr.dropLast())
        }

        guard let url = URL(string: urlStr),
              let host = url.host,
              !host.isEmpty else {
            return nil
        }

        return url
    }

    /// Validates that the server is reachable and responding.
    /// - Parameters:
    ///   - url: The URL to validate
    ///   - completion: Called with success or failure
    private func validateServer(url: URL, completion: @escaping (Result<Void, URLValidationError>) -> Void) {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.httpMethod = "HEAD"

        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error = error as? URLError {
                switch error.code {
                case .notConnectedToInternet:
                    completion(.failure(.noInternet))
                case .timedOut:
                    completion(.failure(.timeout))
                case .cannotFindHost, .cannotConnectToHost:
                    completion(.failure(.serverUnreachable))
                case .secureConnectionFailed:
                    completion(.failure(.sslError))
                default:
                    completion(.failure(.connectionFailed(error.localizedDescription)))
                }
                return
            }

            if let error = error {
                completion(.failure(.connectionFailed(error.localizedDescription)))
                return
            }

            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(.invalidResponse))
                return
            }

            if (200...399).contains(httpResponse.statusCode) {
                completion(.success(()))
            } else if httpResponse.statusCode == 401 || httpResponse.statusCode == 403 {
                // Auth required is expected for LibreChat
                completion(.success(()))
            } else if httpResponse.statusCode >= 500 {
                completion(.failure(.serverError(httpResponse.statusCode)))
            } else {
                completion(.failure(.unexpectedStatus(httpResponse.statusCode)))
            }
        }.resume()
    }
}

// MARK: - URL Validation Errors

enum URLValidationError: LocalizedError {
    case noInternet
    case timeout
    case serverUnreachable
    case sslError
    case invalidResponse
    case serverError(Int)
    case unexpectedStatus(Int)
    case connectionFailed(String)

    var errorDescription: String? {
        switch self {
        case .noInternet:
            return "No internet connection"
        case .timeout:
            return "Connection timed out"
        case .serverUnreachable:
            return "Server not found"
        case .sslError:
            return "Secure connection failed"
        case .invalidResponse:
            return "Invalid server response"
        case .serverError(let code):
            return "Server error (\(code))"
        case .unexpectedStatus(let code):
            return "Unexpected response (\(code))"
        case .connectionFailed(let message):
            return message
        }
    }
}

// MARK: - WebView Container

struct LibreChatWebView: View {
    let url: URL
    @ObservedObject var appState: AppState
    @State private var isLoading = true
    @State private var showSettings = false
    @State private var webViewError: String?
    @State private var refreshTrigger = false

    var body: some View {
        NavigationView {
            ZStack {
                WebView(
                    url: url,
                    isLoading: $isLoading,
                    errorMessage: $webViewError,
                    refreshTrigger: $refreshTrigger
                )
                .ignoresSafeArea(edges: .bottom)

                if let error = webViewError {
                    VStack(spacing: 16) {
                        Image(systemName: "wifi.exclamationmark")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                        Text(error)
                            .font(.headline)
                            .foregroundColor(.secondary)
                        Button("Retry") {
                            webViewError = nil
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(UIColor.systemBackground))
                }
            }
            .overlay(alignment: .top) {
                if isLoading && webViewError == nil {
                    ProgressView()
                        .progressViewStyle(LinearProgressViewStyle())
                }
            }
            .navigationTitle(appState.appName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        refreshTrigger.toggle()
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button(action: { showSettings = true }) {
                            Label("Settings", systemImage: "gear")
                        }
                        Button(role: .destructive, action: {
                            appState.clearURL()
                        }) {
                            Label("Disconnect", systemImage: "xmark.circle")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .sheet(isPresented: $showSettings) {
            SettingsView(appState: appState)
        }
    }
}

// MARK: - WKWebView Wrapper

struct WebView: UIViewRepresentable {
    let url: URL
    @Binding var isLoading: Bool
    @Binding var errorMessage: String?
    @Binding var refreshTrigger: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Use default (persistent) data store to enable password AutoFill
        config.websiteDataStore = .default()

        // Enable JavaScript
        let preferences = WKWebpagePreferences()
        preferences.allowsContentJavaScript = true
        config.defaultWebpagePreferences = preferences

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        // Store reference for potential refresh
        context.coordinator.webView = webView

        let request = URLRequest(url: url)
        webView.load(request)

        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        // Reload if error was cleared (retry)
        if errorMessage == nil && context.coordinator.hadError {
            context.coordinator.hadError = false
            webView.load(URLRequest(url: url))
        }

        // Handle refresh trigger
        if refreshTrigger != context.coordinator.lastRefreshTrigger {
            context.coordinator.lastRefreshTrigger = refreshTrigger
            webView.reload()
        }
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WebView
        weak var webView: WKWebView?
        var hadError = false
        var lastRefreshTrigger = false
        private let logger = Logger(subsystem: "elab.EllieChat", category: "WebView")

        init(_ parent: WebView) {
            self.parent = parent
        }

        // MARK: - WKNavigationDelegate

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.isLoading = true
            parent.errorMessage = nil
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.isLoading = false
            logger.info("Page loaded successfully")
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
            handleError(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
            handleError(error)
        }

        private func handleError(_ error: Error) {
            hadError = true
            let nsError = error as NSError

            if nsError.domain == NSURLErrorDomain {
                switch nsError.code {
                case NSURLErrorNotConnectedToInternet:
                    parent.errorMessage = "No internet connection"
                case NSURLErrorTimedOut:
                    parent.errorMessage = "Connection timed out"
                case NSURLErrorCannotFindHost:
                    parent.errorMessage = "Server not found"
                default:
                    parent.errorMessage = "Failed to load page"
                }
            } else {
                parent.errorMessage = "Failed to load page"
            }

            logger.error("WebView error: \(error.localizedDescription)")
        }

        // MARK: - WKUIDelegate

        /// Handles JavaScript alert() dialogs
        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping () -> Void
        ) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                completionHandler()
            })
            findViewController()?.present(alert, animated: true)
        }

        /// Handles JavaScript confirm() dialogs
        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (Bool) -> Void
        ) {
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
                completionHandler(false)
            })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                completionHandler(true)
            })
            findViewController()?.present(alert, animated: true)
        }

        /// Handles JavaScript prompt() dialogs
        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping (String?) -> Void
        ) {
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { textField in
                textField.text = defaultText
            }
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
                completionHandler(nil)
            })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                completionHandler(alert.textFields?.first?.text)
            })
            findViewController()?.present(alert, animated: true)
        }

        /// Helper to find the presenting view controller
        private func findViewController() -> UIViewController? {
            guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let window = windowScene.windows.first else {
                return nil
            }
            var responder: UIResponder? = window.rootViewController
            while let next = responder?.next {
                if let vc = next as? UIViewController {
                    responder = vc
                }
            }
            return responder as? UIViewController ?? window.rootViewController
        }
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            List {
                Section("Instance") {
                    if let url = appState.libreChatURL {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("URL")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text(url.absoluteString)
                                .font(.body)
                        }
                        .padding(.vertical, 4)
                    }

                    Button("Change Instance", role: .destructive) {
                        appState.clearURL()
                        dismiss()
                    }
                }

                Section("About") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                            .foregroundColor(.secondary)
                    }

                    HStack {
                        Text("Build")
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1")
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
        }
    }
}

// MARK: - App State

class AppState: ObservableObject {
    @Published var libreChatURL: URL?
    @Published var appName: String = "EllieChat"

    private let urlKey = "libreChatURL"
    private let managedConfigKey = "com.apple.configuration.managed"
    private let logger = Logger(subsystem: "elab.EllieChat", category: "AppState")

    init() {
        loadConfig()
    }

    private func loadConfig() {
        // Check for MDM/App Config first (highest priority)
        if let managedConfig = UserDefaults.standard.dictionary(forKey: managedConfigKey) {
            // Load app name from managed config
            if let name = managedConfig["appName"] as? String, !name.isEmpty {
                logger.info("Loaded app name from managed configuration")
                appName = name
            }

            // Load URL from managed config
            if let urlString = managedConfig["libreChatURL"] as? String,
               let url = URL(string: urlString) {
                logger.info("Loaded URL from managed configuration")
                libreChatURL = url
                return
            }
        }

        // Check UserDefaults for saved URL
        if let urlString = UserDefaults.standard.string(forKey: urlKey),
           let url = URL(string: urlString) {
            logger.info("Loaded URL from UserDefaults")
            libreChatURL = url
        }
    }

    func setLibreChatURL(_ url: URL) {
        libreChatURL = url
        UserDefaults.standard.set(url.absoluteString, forKey: urlKey)
        logger.info("Saved LibreChat URL")
    }

    func clearURL() {
        libreChatURL = nil
        UserDefaults.standard.removeObject(forKey: urlKey)
        logger.info("Cleared LibreChat URL")
    }
}

// MARK: - Preview

#Preview {
    ContentView()
}
