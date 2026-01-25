//
//  ChatMessage.swift
//  EllieChat
//
//  Data models for chat functionality
//

import Foundation

// MARK: - Chat Message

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

// MARK: - API Request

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

// MARK: - API Response

struct ChatResponse: Codable {
    let message: String
    let conversationId: String?
    let messageId: String?
    let error: String?
}

// MARK: - OAuth Token Response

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

// MARK: - Errors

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

// MARK: - Notification Names

extension Notification.Name {
    static let chatHistoryCleared = Notification.Name("chatHistoryCleared")
}
