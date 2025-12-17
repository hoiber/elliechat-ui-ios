//
//  SceneDelegate.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import UIKit
import SwiftUI
import Combine

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        // Create the SwiftUI view
        let contentView = ChatContentView()
        
        // Create a hosting controller to wrap the SwiftUI view
        let hostingController = UIHostingController(rootView: contentView)
        
        // Create and configure the window
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = hostingController
        window.makeKeyAndVisible()
        
        self.window = window
    }

}

// MARK: - SwiftUI Views

struct ChatContentView: View {
    @StateObject private var chatViewModel = ChatViewModel()
    @State private var messageText = ""
    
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
                            // Settings action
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
        .onAppear {
            Task {
                await chatViewModel.connect()
            }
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

// MARK: - View Model

@MainActor
class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private let baseURL = "https://elliechat.elab.network"
    private var conversationId: String?
    private var parentMessageId: String?
    
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 60
        config.timeoutIntervalForResource = 120
        return URLSession(configuration: config)
    }()
    
    func connect() async {
        print("Connected to EllieChat server at \(baseURL)")
    }
    
    func sendMessage(_ text: String) async {
        let userMessage = ChatMessage(content: text, isUser: true)
        messages.append(userMessage)
        
        isLoading = true
        errorMessage = nil
        
        do {
            guard let url = URL(string: "\(baseURL)/api/ask") else {
                throw ChatError.invalidURL
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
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
            
        } catch {
            errorMessage = error.localizedDescription
            let errorMsg = ChatMessage(
                content: "Sorry, I encountered an error: \(error.localizedDescription)",
                isUser: false
            )
            messages.append(errorMsg)
            print("Error sending message: \(error)")
        }
        
        isLoading = false
    }
    
    func clearChat() {
        messages.removeAll()
        conversationId = nil
        parentMessageId = nil
    }
}

enum ChatError: LocalizedError {
    case invalidURL
    case invalidResponse
    case serverError(statusCode: Int)
    case serverMessage(String)
    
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
        }
    }
}
