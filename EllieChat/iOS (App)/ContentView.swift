//
//  ContentView.swift
//  EllieChat
//
//  LibreChat WebView wrapper

import SwiftUI
import WebKit
import Combine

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

    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Spacer()

                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.blue)

                Text("EllieChat")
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
                }
                .padding(.horizontal, 32)

                if let error = errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundColor(.red)
                        .padding(.horizontal, 32)
                }

                Button(action: connect) {
                    if isConnecting {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(maxWidth: .infinity)
                            .padding()
                    } else {
                        Text("Connect")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
                .background(urlString.isEmpty ? Color.gray : Color.blue)
                .foregroundColor(.white)
                .cornerRadius(12)
                .padding(.horizontal, 32)
                .disabled(urlString.isEmpty || isConnecting)

                Spacer()
                Spacer()
            }
            .navigationBarHidden(true)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private func connect() {
        errorMessage = nil

        var urlStr = urlString.trimmingCharacters(in: .whitespacesAndNewlines)

        // Add https:// if no scheme provided
        if !urlStr.hasPrefix("http://") && !urlStr.hasPrefix("https://") {
            urlStr = "https://" + urlStr
        }

        guard let url = URL(string: urlStr), url.host != nil else {
            errorMessage = "Please enter a valid URL"
            return
        }

        isConnecting = true

        // Validate URL by attempting to connect
        var request = URLRequest(url: url)
        request.timeoutInterval = 10

        URLSession.shared.dataTask(with: request) { _, response, error in
            DispatchQueue.main.async {
                isConnecting = false

                if let error = error {
                    errorMessage = "Connection failed: \(error.localizedDescription)"
                    return
                }

                if let httpResponse = response as? HTTPURLResponse,
                   httpResponse.statusCode >= 400 {
                    errorMessage = "Server returned error: \(httpResponse.statusCode)"
                    return
                }

                // Success - save URL and proceed
                appState.setLibreChatURL(url)
            }
        }.resume()
    }
}

// MARK: - WebView

struct LibreChatWebView: View {
    let url: URL
    @ObservedObject var appState: AppState
    @State private var isLoading = true
    @State private var showSettings = false

    var body: some View {
        NavigationView {
            WebView(url: url, isLoading: $isLoading)
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(LinearProgressViewStyle())
                    }
                }
                .navigationTitle("EllieChat")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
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

struct WebView: UIViewRepresentable {
    let url: URL
    @Binding var isLoading: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.contentInsetAdjustmentBehavior = .automatic

        let request = URLRequest(url: url)
        webView.load(request)

        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    class Coordinator: NSObject, WKNavigationDelegate {
        var parent: WebView

        init(_ parent: WebView) {
            self.parent = parent
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.isLoading = false
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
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
                        HStack {
                            Text("URL")
                            Spacer()
                            Text(url.absoluteString)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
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

    private let urlKey = "libreChatURL"
    private let managedConfigKey = "com.apple.configuration.managed"

    init() {
        loadURL()
    }

    private func loadURL() {
        // Check for MDM/App Config first
        if let managedConfig = UserDefaults.standard.dictionary(forKey: managedConfigKey),
           let urlString = managedConfig["libreChatURL"] as? String,
           let url = URL(string: urlString) {
            libreChatURL = url
            return
        }

        // Check UserDefaults
        if let urlString = UserDefaults.standard.string(forKey: urlKey),
           let url = URL(string: urlString) {
            libreChatURL = url
        }
    }

    func setLibreChatURL(_ url: URL) {
        libreChatURL = url
        UserDefaults.standard.set(url.absoluteString, forKey: urlKey)
    }

    func clearURL() {
        libreChatURL = nil
        UserDefaults.standard.removeObject(forKey: urlKey)
    }
}

#Preview {
    ContentView()
}
