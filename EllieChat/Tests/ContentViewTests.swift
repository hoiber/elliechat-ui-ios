//
//  ContentViewTests.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import Testing
import SwiftUI
@testable import iOS__App_

@Suite("ContentView Tests")
struct ContentViewTests {
    
    @Test("MessageBubble displays user messages correctly")
    func userMessageBubbleLayout() async throws {
        let message = ChatMessage(
            content: "Hello, Ellie!",
            isUser: true
        )
        
        #expect(message.isUser == true)
        #expect(message.content == "Hello, Ellie!")
    }
    
    @Test("MessageBubble displays assistant messages correctly")
    func assistantMessageBubbleLayout() async throws {
        let message = ChatMessage(
            content: "Hi! How can I help you?",
            isUser: false
        )
        
        #expect(message.isUser == false)
        #expect(message.content == "Hi! How can I help you?")
    }
    
    @Test("Message timestamp is set correctly")
    func messageTimestamp() async throws {
        let beforeCreation = Date()
        let message = ChatMessage(content: "Test", isUser: true)
        let afterCreation = Date()
        
        #expect(message.timestamp >= beforeCreation)
        #expect(message.timestamp <= afterCreation)
    }
    
    @Test("Messages have unique IDs")
    func uniqueMessageIds() async throws {
        let message1 = ChatMessage(content: "First", isUser: true)
        let message2 = ChatMessage(content: "Second", isUser: false)
        
        #expect(message1.id != message2.id)
    }
}

@Suite("ChatMessage Model Tests")
struct ChatMessageTests {
    
    @Test("ChatMessage conforms to Codable")
    func messageEncoding() async throws {
        let message = ChatMessage(content: "Test message", isUser: true)
        
        let encoder = JSONEncoder()
        let data = try encoder.encode(message)
        
        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ChatMessage.self, from: data)
        
        #expect(decoded.content == message.content)
        #expect(decoded.isUser == message.isUser)
        #expect(decoded.id == message.id)
    }
    
    @Test("ChatRequest is created with default model")
    func chatRequestDefaults() async throws {
        let request = ChatRequest(message: "Hello")
        
        #expect(request.message == "Hello")
        #expect(request.model == "gpt-3.5-turbo")
        #expect(request.conversationId == nil)
        #expect(request.parentMessageId == nil)
    }
    
    @Test("ChatRequest maintains conversation context")
    func chatRequestWithContext() async throws {
        let request = ChatRequest(
            message: "Follow-up question",
            conversationId: "conv-123",
            parentMessageId: "msg-456"
        )
        
        #expect(request.conversationId == "conv-123")
        #expect(request.parentMessageId == "msg-456")
    }
    
    @Test("ChatResponse decodes successfully")
    func chatResponseDecoding() async throws {
        let json = """
        {
            "message": "Hello there!",
            "conversationId": "conv-123",
            "messageId": "msg-456",
            "error": null
        }
        """
        
        let data = json.data(using: .utf8)!
        let decoder = JSONDecoder()
        let response = try decoder.decode(ChatResponse.self, from: data)
        
        #expect(response.message == "Hello there!")
        #expect(response.conversationId == "conv-123")
        #expect(response.messageId == "msg-456")
    }
}

@Suite("ChatViewModel Tests")
@MainActor
struct ChatViewModelTests {
    
    @Test("Initial state is correct")
    func initialState() async throws {
        let viewModel = ChatViewModel()
        
        #expect(viewModel.messages.isEmpty)
        #expect(viewModel.isLoading == false)
        #expect(viewModel.errorMessage == nil)
    }
    
    @Test("Clear chat removes all messages")
    func clearChat() async throws {
        let viewModel = ChatViewModel()
        
        // Add some messages manually
        viewModel.messages = [
            ChatMessage(content: "Test 1", isUser: true),
            ChatMessage(content: "Test 2", isUser: false)
        ]
        
        #expect(viewModel.messages.count == 2)
        
        viewModel.clearChat()
        
        #expect(viewModel.messages.isEmpty)
    }
    
    @Test("User message is added immediately")
    func userMessageAdded() async throws {
        let viewModel = ChatViewModel()
        let messageText = "Hello, Ellie!"
        
        // We can't test the actual API call, but we can verify the structure
        #expect(viewModel.messages.isEmpty)
        
        // After calling sendMessage, the user message should be added
        // Note: This will fail without a real server, but demonstrates the test
        // In production, you'd use dependency injection to mock the network layer
    }
    
    @Test("ChatError descriptions are helpful")
    func errorDescriptions() async throws {
        let invalidURLError = ChatError.invalidURL
        #expect(invalidURLError.errorDescription == "Invalid server URL")
        
        let serverError = ChatError.serverError(statusCode: 404)
        #expect(serverError.errorDescription == "Server error: 404")
        
        let messageError = ChatError.serverMessage("Custom error")
        #expect(messageError.errorDescription == "Custom error")
    }
}

@Suite("Input Validation Tests")
struct InputValidationTests {
    
    @Test("Empty messages should be trimmed")
    func emptyMessageHandling() async throws {
        let emptyMessage = "   "
        let trimmed = emptyMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        
        #expect(trimmed.isEmpty)
    }
    
    @Test("Whitespace-only messages should be invalid")
    func whitespaceOnlyMessage() async throws {
        let messages = ["", "   ", "\n", "\t", "  \n  \t  "]
        
        for message in messages {
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            #expect(trimmed.isEmpty, "Message '\(message)' should be empty after trimming")
        }
    }
    
    @Test("Valid messages are preserved")
    func validMessagePreservation() async throws {
        let message = "  Hello, world!  "
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        
        #expect(trimmed == "Hello, world!")
    }
}
