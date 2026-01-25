//
//  MockChatViewModel.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import Foundation
import Combine

@MainActor
class MockChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    var shouldSimulateError = false
    var simulatedDelay: TimeInterval = 0.5
    
    func connect() async {
        print("Mock: Connected to chat service")
    }
    
    func sendMessage(_ text: String) async {
        // Add user message
        let userMessage = ChatMessage(content: text, isUser: true)
        messages.append(userMessage)
        
        isLoading = true
        errorMessage = nil
        
        // Simulate network delay
        try? await Task.sleep(nanoseconds: UInt64(simulatedDelay * 1_000_000_000))
        
        if shouldSimulateError {
            errorMessage = "Simulated network error"
            let errorMsg = ChatMessage(
                content: "Sorry, I encountered an error.",
                isUser: false
            )
            messages.append(errorMsg)
        } else {
            // Generate a mock response
            let response = generateMockResponse(for: text)
            let assistantMessage = ChatMessage(content: response, isUser: false)
            messages.append(assistantMessage)
        }
        
        isLoading = false
    }
    
    func clearChat() {
        messages.removeAll()
        errorMessage = nil
    }
    
    private func generateMockResponse(for input: String) -> String {
        let responses = [
            "That's an interesting question! Let me help you with that.",
            "I understand. Here's what I think about that...",
            "Thanks for sharing! I'd be happy to assist.",
            "Great question! The answer is...",
            "I see what you mean. Let me explain..."
        ]
        
        // Simple keyword-based responses
        let lowercased = input.lowercased()
        
        if lowercased.contains("hello") || lowercased.contains("hi") {
            return "Hello! How can I help you today?"
        } else if lowercased.contains("how are you") {
            return "I'm doing great, thank you for asking! How can I assist you?"
        } else if lowercased.contains("help") {
            return "I'm here to help! What would you like to know?"
        } else if lowercased.contains("bye") || lowercased.contains("goodbye") {
            return "Goodbye! Feel free to come back anytime you need help."
        } else {
            return responses.randomElement() ?? "I'm here to help!"
        }
    }
}
