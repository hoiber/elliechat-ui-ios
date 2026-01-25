# CLAUDE.md - EllieChat iOS/macOS App

This document provides AI assistants with essential context for working with the EllieChat codebase.

## Project Overview

EllieChat is a multi-platform AI chat application for iOS and macOS that communicates with a backend server. It includes both native apps and Safari web extensions for each platform.

- **License**: Apache License 2.0
- **Platforms**: iOS 15.0+, macOS 10.14+
- **Swift Version**: 5.0
- **Xcode Version**: 16.1+
- **Backend Server**: `https://elliechat.elab.network`

## Architecture

The project follows **MVVM (Model-View-ViewModel)** architecture with SwiftUI:

```
Model → ChatMessage, ChatRequest, ChatResponse
ViewModel → ChatViewModel (ObservableObject with @Published properties)
View → ChatContentView, MessageBubbleView (SwiftUI Views)
```

### Key Architectural Patterns

- **Reactive State**: `@StateObject` for ViewModel initialization, `@Published` for observable properties
- **Async/Await**: All network operations use modern Swift concurrency
- **MainActor**: ViewModels are marked with `@MainActor` for thread safety
- **Combine**: Used for reactive data binding via `ObservableObject`

## Directory Structure

```
EllieChat/
├── EllieChat.xcodeproj/          # Xcode project configuration
│
├── Shared (App)/                  # Code shared between iOS and macOS apps
│   ├── ViewController.swift       # WKWebView wrapper (platform-agnostic)
│   ├── Assets.xcassets/           # App icons and colors
│   └── Resources/                 # Web resources (HTML, CSS, JS)
│       ├── Base.lproj/Main.html
│       ├── Script.js
│       └── Style.css
│
├── iOS (App)/                     # iOS-specific app code
│   ├── AppDelegate.swift          # App lifecycle (UIKit entry)
│   ├── SceneDelegate.swift        # Main UI entry point with embedded SwiftUI
│   ├── Info.plist
│   └── Base.lproj/                # Storyboards
│
├── macOS (App)/                   # macOS-specific app code
│   ├── AppDelegate.swift          # App lifecycle (AppKit entry)
│   └── Info.plist
│
├── Shared (Extension)/            # Code shared between Safari extensions
│   ├── SafariWebExtensionHandler.swift  # Native message handler
│   └── Resources/                 # Extension resources
│       ├── manifest.json          # Web extension manifest (v3)
│       ├── background.js          # Service worker
│       ├── content.js             # Content script
│       ├── popup.html/css/js      # Extension popup UI
│       ├── _locales/              # Localization
│       └── images/                # Extension icons
│
├── iOS (Extension)/               # iOS Safari extension
│   └── Info.plist
│
└── macOS (Extension)/             # macOS Safari extension
    └── Info.plist
```

## Build Targets

The project has **4 build targets**:

| Target | Description | Dependencies |
|--------|-------------|--------------|
| EllieChat (iOS) | iPhone/iPad app | iOS Extension |
| EllieChat (macOS) | Mac application | macOS Extension |
| EllieChat Extension (iOS) | Safari web extension for iOS | - |
| EllieChat Extension (macOS) | Safari web extension for macOS | - |

**Bundle Identifiers:**
- App: `elab.EllieChat`
- Extension: `elab.EllieChat.Extension`

## Key Files

### Core Application Logic

| File | Purpose |
|------|---------|
| `iOS (App)/SceneDelegate.swift` | Main UI entry point with all SwiftUI views and ViewModels embedded |
| `Shared (Extension)/Resources/ChatViewModel.swift` | Standalone ViewModel (duplicate of embedded version) |
| `Shared (Extension)/Resources/ChatMessage.swift` | Data models |
| `Shared (Extension)/Resources/ContentView.swift` | Standalone SwiftUI views |

### Important: Code Duplication

The SwiftUI code (views, models, ViewModel) exists in two places:
1. **Embedded in `iOS (App)/SceneDelegate.swift`** - This is the active version
2. **Separate files in `Shared (Extension)/Resources/`** - Standalone versions

When making changes, update the code in `SceneDelegate.swift` as it contains the running application code.

## Data Models

```swift
// Message model
struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let content: String
    let isUser: Bool
    let timestamp: Date
}

// API request
struct ChatRequest: Codable {
    let message: String
    let conversationId: String?
    let parentMessageId: String?
    let model: String  // Default: "gpt-3.5-turbo"
}

// API response
struct ChatResponse: Codable {
    let message: String
    let conversationId: String?
    let messageId: String?
    let error: String?
}
```

## API Integration

**Endpoint:** `POST https://elliechat.elab.network/api/ask`

**Request:**
```json
{
    "message": "user input",
    "conversationId": "optional-conv-id",
    "parentMessageId": "optional-parent-id",
    "model": "gpt-3.5-turbo"
}
```

**Response:**
```json
{
    "message": "assistant response",
    "conversationId": "conv-id",
    "messageId": "msg-id",
    "error": null
}
```

**Timeout Configuration:**
- Request timeout: 60 seconds
- Resource timeout: 120 seconds

## Coding Conventions

### Naming

- **Types/Classes**: PascalCase (`ChatViewModel`, `ChatMessage`)
- **Views**: Suffix with `View` (`MessageBubbleView`, `ChatContentView`)
- **ViewModels**: Suffix with `ViewModel` (`ChatViewModel`)
- **Methods/Properties**: camelCase (`sendMessage`, `isLoading`)

### Code Organization

Use `// MARK: -` comments to organize code sections:
```swift
// MARK: - SwiftUI Views Embedded Here
// MARK: - Data Models
// MARK: - View Model
```

### SwiftUI Patterns

```swift
// ViewModel initialization
@StateObject private var chatViewModel = ChatViewModel()

// Local state
@State private var messageText = ""

// Published properties in ViewModel
@Published var messages: [ChatMessage] = []
@Published var isLoading = false
```

### Error Handling

Use custom error enums implementing `LocalizedError`:
```swift
enum ChatError: LocalizedError {
    case invalidURL
    case invalidResponse
    case serverError(statusCode: Int)
    case serverMessage(String)

    var errorDescription: String? { ... }
}
```

### Async Operations

```swift
// Always use async/await
func sendMessage(_ text: String) async { ... }

// Call from views using Task
Task {
    await chatViewModel.sendMessage(text)
}
```

## Safari Extension

The Safari extension uses **Manifest V3** with:
- Background service worker (`background.js`)
- Content script matching `*://example.com/*`
- Popup UI for extension toolbar
- Native messaging via `SafariWebExtensionHandler`

## Development Workflow

### Building

Open `EllieChat/EllieChat.xcodeproj` in Xcode and select the appropriate target:
- **iOS Simulator/Device**: Select "EllieChat (iOS)"
- **macOS**: Select "EllieChat (macOS)"

### Testing

**Note**: No test targets are currently configured. When adding tests:
- Add XCTest unit tests for `ChatViewModel`
- Add UI tests for SwiftUI views
- Consider snapshot tests for `MessageBubbleView`

### Platform-Specific Code

Use preprocessor directives when needed:
```swift
#if os(iOS)
    // iOS-specific code
#elseif os(macOS)
    // macOS-specific code
#endif
```

## Dependencies

**No external dependencies** - The project uses only native Apple frameworks:
- SwiftUI (primary UI framework)
- UIKit/AppKit (app lifecycle)
- Combine (reactive state)
- Foundation (networking, JSON)
- WebKit (WKWebView)
- SafariServices (Safari extension)

## Guidelines for AI Assistants

### When Modifying Code

1. **Primary edit location**: `iOS (App)/SceneDelegate.swift` contains all active SwiftUI code
2. **Keep models in sync**: If updating data models, ensure consistency across duplicate files
3. **Maintain MVVM separation**: Keep business logic in ViewModel, UI in Views
4. **Use async/await**: All network code should use modern Swift concurrency
5. **Add @MainActor**: All ViewModel classes must be marked with `@MainActor`

### Common Tasks

**Adding a new feature:**
1. Add data models if needed
2. Add ViewModel methods for business logic
3. Update SwiftUI views
4. Test on both iOS and macOS if applicable

**Fixing networking issues:**
- Check `ChatViewModel.sendMessage()` method
- Verify endpoint URL and request format
- Check error handling in `ChatError` enum

**Updating UI:**
- Modify views in `SceneDelegate.swift` (embedded SwiftUI)
- Follow existing styling patterns (message bubbles, colors)
- Use `Color(UIColor.system...)` for platform-appropriate colors

### Don'ts

- Don't add external dependencies without explicit approval
- Don't modify `project.pbxproj` manually (use Xcode)
- Don't change bundle identifiers without understanding signing implications
- Don't remove the Safari extension targets (they're bundled with the app)

## Version Info

- **Current Version**: 1.0.0
- **Build**: v0.0.1
- **Created**: December 12, 2025
