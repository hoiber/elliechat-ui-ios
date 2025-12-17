//
//  ChatViewModel.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import Foundation
import Combine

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
        // Initialize connection or load saved conversation
        // You can add authentication or session setup here
        print("Connected to EllieChat server at \(baseURL)")
    }
    
    func sendMessage(_ text: String) async {
        // Add user message
        let userMessage = ChatMessage(content: text, isUser: true)
        messages.append(userMessage)
        
        isLoading = true
        errorMessage = nil
        
        do {
            // Prepare the request
            guard let url = URL(string: "\(baseURL)/api/ask") else {
                throw ChatError.invalidURL
            }
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            
            // Create request body
            let chatRequest = ChatRequest(
                message: text,
                conversationId: conversationId,
                parentMessageId: parentMessageId
            )
            
            request.httpBody = try JSONEncoder().encode(chatRequest)
            
            // Send request
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw ChatError.invalidResponse
            }
            
            guard httpResponse.statusCode == 200 else {
                throw ChatError.serverError(statusCode: httpResponse.statusCode)
            }
            
            // Parse response
            let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
            
            if let error = chatResponse.error {
                throw ChatError.serverMessage(error)
            }
            
            // Update conversation state
            if let convId = chatResponse.conversationId {
                conversationId = convId
            }
            if let msgId = chatResponse.messageId {
                parentMessageId = msgId
            }
            
            // Add assistant message
            let assistantMessage = ChatMessage(
                content: chatResponse.message,
                isUser: false
            )
            messages.append(assistantMessage)
            
        } catch {
            // Handle error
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
