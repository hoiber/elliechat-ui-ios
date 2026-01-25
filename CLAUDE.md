# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

This is an Xcode project. Open `EllieChat/EllieChat.xcodeproj` in Xcode.

- **Build**: `Cmd + B`
- **Run**: `Cmd + R`
- **Run tests**: `Cmd + U`
- **Run specific test**: `Cmd + 6` to open Test Navigator, right-click on a test

The project builds for both iOS and macOS targets.

## Architecture

EllieChat is a dual-platform (iOS/macOS) chat application with an accompanying Safari Web Extension.

### Target Structure

```
EllieChat/
├── iOS (App)/           # iOS app entry point (AppDelegate + SceneDelegate)
├── macOS (App)/         # macOS app entry point (AppDelegate)
├── Shared (App)/        # Cross-platform app code (ViewController for extension setup)
├── iOS (Extension)/     # iOS Safari extension
├── macOS (Extension)/   # macOS Safari extension
└── Shared (Extension)/  # Cross-platform extension code + chat UI
```

### App Lifecycle

The iOS app uses **UIKit lifecycle** with `AppDelegate` → `SceneDelegate` → `UIHostingController` wrapping SwiftUI views. This is configured in `iOS (App)/SceneDelegate.swift:19-29`.

The SwiftUI app lifecycle (`EllieChatApp.swift`) is commented out but available if switching to pure SwiftUI.

### Chat System

- **ChatViewModel** (`Shared (Extension)/Resources/ChatViewModel.swift`): Main actor-isolated view model handling API communication with `https://elliechat.elab.network/api/ask`. Maintains conversation state via `conversationId` and `parentMessageId`.
- **ChatMessage** (`Shared (Extension)/Resources/ChatMessage.swift`): Message model with API request/response types (`ChatRequest`, `ChatResponse`).
- **ContentView** (`Shared (Extension)/Resources/ContentView.swift`): Main chat interface with message list, input field, loading states, and error handling.

### Safari Extension

Uses Web Extension API (Manifest V3). The native handler is `SafariWebExtensionHandler.swift`, which echoes messages from `browser.runtime.sendNativeMessage`. JavaScript files in `Shared (Extension)/Resources/`:
- `background.js` - Service worker
- `content.js` - Page content script
- `popup.js` - Extension popup

### Extension Bundle Identifier

`elab.EllieChat.Extension` (defined in `Shared (App)/ViewController.swift:19`)

## Testing

Mock support available via `MockChatViewModel` for UI testing without network.
