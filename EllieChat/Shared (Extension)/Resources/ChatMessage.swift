//
//  ChatMessage.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import Foundation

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

// API Request/Response models for LibreChat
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
