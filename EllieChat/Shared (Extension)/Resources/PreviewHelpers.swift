//
//  PreviewHelpers.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import SwiftUI

// MARK: - Preview Data
extension ChatMessage {
    static var previewMessages: [ChatMessage] {
        [
            ChatMessage(
                content: "Hello! How can you help me today?",
                isUser: true,
                timestamp: Date().addingTimeInterval(-300)
            ),
            ChatMessage(
                content: "Hi! I'm Ellie, your AI assistant. I can help you with a variety of tasks including answering questions, providing information, helping with creative writing, coding assistance, and much more. What would you like to explore?",
                isUser: false,
                timestamp: Date().addingTimeInterval(-280)
            ),
            ChatMessage(
                content: "Can you help me with SwiftUI?",
                isUser: true,
                timestamp: Date().addingTimeInterval(-120)
            ),
            ChatMessage(
                content: "Absolutely! I'd be happy to help you with SwiftUI. SwiftUI is Apple's modern framework for building user interfaces across all Apple platforms. What specific aspect would you like help with?",
                isUser: false,
                timestamp: Date().addingTimeInterval(-100)
            ),
            ChatMessage(
                content: "What's the difference between @State and @StateObject?",
                isUser: true,
                timestamp: Date().addingTimeInterval(-30)
            ),
            ChatMessage(
                content: """
                Great question! Here's the difference:
                
                @State is for simple value types (like String, Int, Bool) that are owned by the view. When the value changes, the view updates.
                
                @StateObject is for reference types (classes) that conform to ObservableObject. It ensures the object is created once and persists across view updates.
                
                Use @State for simple local state, and @StateObject when you need to create and own an ObservableObject in your view.
                """,
                isUser: false,
                timestamp: Date().addingTimeInterval(-10)
            )
        ]
    }
    
    static var shortPreview: [ChatMessage] {
        [
            ChatMessage(content: "Hi!", isUser: true),
            ChatMessage(content: "Hello! How can I help you?", isUser: false)
        ]
    }
    
    static var longMessagePreview: [ChatMessage] {
        [
            ChatMessage(
                content: "Can you explain quantum computing in detail? I'm really curious about how it works and what makes it different from classical computing.",
                isUser: true
            ),
            ChatMessage(
                content: """
                Quantum computing is a revolutionary approach to computation that leverages quantum mechanical phenomena to process information. Unlike classical computers that use bits (0 or 1), quantum computers use quantum bits or "qubits" that can exist in multiple states simultaneously through a property called superposition.
                
                Key concepts:
                
                1. Superposition: Qubits can be in a combination of 0 and 1 states at the same time, allowing quantum computers to process many possibilities simultaneously.
                
                2. Entanglement: Qubits can be correlated in ways that have no classical equivalent, enabling powerful quantum algorithms.
                
                3. Interference: Quantum algorithms use interference to amplify correct answers and cancel out wrong ones.
                
                This makes quantum computers potentially exponentially faster at certain tasks like factoring large numbers, simulating molecular behavior, and optimizing complex systems.
                """,
                isUser: false
            )
        ]
    }
}

// MARK: - Preview Configurations
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            // Default preview
            ContentView()
                .previewDisplayName("Default")
            
            // Dark mode
            ContentView()
                .preferredColorScheme(.dark)
                .previewDisplayName("Dark Mode")
            
            // With messages
            ContentViewWithMessages()
                .previewDisplayName("With Messages")
            
            // Loading state
            ContentViewLoading()
                .previewDisplayName("Loading")
            
            // Error state
            ContentViewError()
                .previewDisplayName("Error State")
            
            // iPad
            ContentView()
                .previewDevice(PreviewDevice(rawValue: "iPad Pro (12.9-inch) (6th generation)"))
                .previewDisplayName("iPad")
        }
    }
}

// MARK: - Helper Preview Views
@MainActor
private struct ContentViewWithMessages: View {
    @StateObject private var viewModel = createViewModelWithMessages()
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.messages) { message in
                            MessageBubble(message: message)
                        }
                    }
                    .padding()
                }
                
                Divider()
                
                HStack(spacing: 12) {
                    TextField("Message Ellie...", text: .constant(""))
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    
                    Button(action: {}) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.blue)
                    }
                }
                .padding()
            }
            .navigationTitle("EllieChat")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    static func createViewModelWithMessages() -> ChatViewModel {
        let vm = ChatViewModel()
        vm.messages = ChatMessage.previewMessages
        return vm
    }
}

@MainActor
private struct ContentViewLoading: View {
    @StateObject private var viewModel = createLoadingViewModel()
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.messages) { message in
                            MessageBubble(message: message)
                        }
                        
                        HStack {
                            ProgressView()
                            Text("Ellie is thinking...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding()
                    }
                    .padding()
                }
                
                Divider()
                
                HStack(spacing: 12) {
                    TextField("Message Ellie...", text: .constant(""))
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .disabled(true)
                    
                    Button(action: {}) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.gray)
                    }
                    .disabled(true)
                }
                .padding()
            }
            .navigationTitle("EllieChat")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    static func createLoadingViewModel() -> ChatViewModel {
        let vm = ChatViewModel()
        vm.messages = ChatMessage.shortPreview
        vm.isLoading = true
        return vm
    }
}

@MainActor
private struct ContentViewError: View {
    @StateObject private var viewModel = createErrorViewModel()
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.messages) { message in
                            MessageBubble(message: message)
                        }
                    }
                    .padding()
                }
                
                if let error = viewModel.errorMessage {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text(error)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                        Button("Dismiss") {
                            viewModel.errorMessage = nil
                        }
                        .font(.caption)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.1))
                }
                
                Divider()
                
                HStack(spacing: 12) {
                    TextField("Message Ellie...", text: .constant(""))
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    
                    Button(action: {}) {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.blue)
                    }
                }
                .padding()
            }
            .navigationTitle("EllieChat")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    
    static func createErrorViewModel() -> ChatViewModel {
        let vm = ChatViewModel()
        vm.messages = ChatMessage.shortPreview
        vm.errorMessage = "Network connection failed. Please try again."
        return vm
    }
}

// MARK: - Individual Component Previews
struct MessageBubble_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            MessageBubble(message: ChatMessage(content: "Hello! This is a user message.", isUser: true))
            
            MessageBubble(message: ChatMessage(content: "Hi! This is an assistant response.", isUser: false))
            
            MessageBubble(message: ChatMessage(
                content: "This is a very long message that should wrap properly across multiple lines to test the layout and make sure everything looks good even with lots of text.",
                isUser: true
            ))
        }
        .padding()
        .previewLayout(.sizeThatFits)
        .previewDisplayName("Message Bubbles")
    }
}
