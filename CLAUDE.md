# CLAUDE.md - EllieChat iOS/macOS App

This document provides AI assistants with essential context for working with the EllieChat codebase.

## Project Overview

EllieChat is a multi-platform AI chat application for iOS and macOS that communicates with a backend server. It includes both native apps and Safari web extensions for each platform.

- **License**: Apache License 2.0
- **Platforms**: iOS 15.0+, macOS 10.14+
- **Swift Version**: 5.0
- **Xcode Version**: 16.1+

## Key Features

### 1. Configurable Server Domain
- Domain can be pre-configured via `Info.plist` (`DefaultServerDomain` key)
- If not configured, users are prompted to enter the domain on first launch
- Domain settings can be changed in the Settings view
- Stored in UserDefaults for persistence

### 2. Microsoft Entra ID SSO
- OAuth 2.0 authentication with Microsoft Entra ID (Azure AD)
- Uses `ASWebAuthenticationSession` for secure browser-based auth
- Tokens stored securely in iOS Keychain
- Automatic token refresh when returning from background
- Can be enabled/disabled per-user in Settings

### 3. Background Persistence
- Chat messages persisted to UserDefaults
- Conversation state (conversationId, parentMessageId) preserved
- App lifecycle handling saves state when entering background
- State restored on app launch

## Architecture

The project follows **MVVM (Model-View-ViewModel)** architecture with SwiftUI:

```
Model → ChatMessage, ChatRequest, ChatResponse
ViewModel → ChatViewModel (ObservableObject with @Published properties)
View → RootView, DomainSetupView, LoginView, ChatContentView, SettingsView
Managers → ConfigurationManager, AuthenticationManager, PersistenceManager
```

### Key Architectural Patterns

- **Reactive State**: `@StateObject` for ViewModel initialization, `@Published` for observable properties
- **Async/Await**: All network operations use modern Swift concurrency
- **MainActor**: ViewModels and auth operations are marked with `@MainActor` for thread safety
- **Combine**: Used for reactive data binding via `ObservableObject`
- **Singleton Managers**: Configuration, Authentication, and Persistence managers use shared instances

## Directory Structure

```
EllieChat/
├── EllieChat.xcodeproj/          # Xcode project configuration
│
├── Shared (App)/                  # Code shared between iOS and macOS apps
│   ├── ViewController.swift       # WKWebView wrapper (platform-agnostic)
│   ├── Assets.xcassets/           # App icons and colors
│   └── Resources/                 # Web resources (HTML, CSS, JS)
│
├── iOS (App)/                     # iOS-specific app code
│   ├── AppDelegate.swift          # App lifecycle (UIKit entry)
│   ├── SceneDelegate.swift        # Main UI entry point with all SwiftUI code
│   ├── Info.plist                 # Configuration (domain, SSO, EntraID settings)
│   └── Base.lproj/                # Storyboards
│
├── macOS (App)/                   # macOS-specific app code
│   ├── AppDelegate.swift          # App lifecycle (AppKit entry)
│   └── Info.plist
│
├── Shared (Extension)/            # Code shared between Safari extensions
│   ├── SafariWebExtensionHandler.swift
│   └── Resources/                 # Extension resources
│
├── iOS (Extension)/               # iOS Safari extension
│   └── Info.plist
│
└── macOS (Extension)/             # macOS Safari extension
    └── Info.plist
```

## Configuration

### Info.plist Keys

| Key | Type | Description |
|-----|------|-------------|
| `DefaultServerDomain` | String | Pre-configured server domain (e.g., "elliechat.company.com"). If empty, user is prompted. |
| `DefaultSSOEnabled` | Boolean | Whether SSO is enabled by default (true/false) |
| `EntraIDClientID` | String | Microsoft Entra ID application (client) ID |
| `EntraIDTenantID` | String | Microsoft Entra ID tenant ID (use "common" for multi-tenant) |

### Example Info.plist Configuration

```xml
<!-- Pre-configure domain (users won't see setup screen) -->
<key>DefaultServerDomain</key>
<string>elliechat.yourcompany.com</string>

<!-- Enable SSO by default -->
<key>DefaultSSOEnabled</key>
<true/>

<!-- Entra ID Configuration -->
<key>EntraIDClientID</key>
<string>your-client-id-here</string>

<key>EntraIDTenantID</key>
<string>your-tenant-id-here</string>
```

### Entra ID App Registration

To enable SSO, register an app in Microsoft Entra ID:

1. Go to Azure Portal → Microsoft Entra ID → App registrations
2. Create a new registration
3. Set redirect URI: `msauth.elab.EllieChat://auth`
4. Under Authentication, enable "Allow public client flows"
5. Add API permissions: `openid`, `profile`, `email`, `User.Read`
6. Copy the Application (client) ID to `EntraIDClientID` in Info.plist
7. Copy the Directory (tenant) ID to `EntraIDTenantID` (or use "common")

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
| `iOS (App)/SceneDelegate.swift` | Main UI entry point with all SwiftUI views, ViewModels, and Managers |
| `iOS (App)/Info.plist` | App configuration including domain and SSO settings |

### Managers (in SceneDelegate.swift)

| Manager | Purpose |
|---------|---------|
| `ConfigurationManager` | Handles server domain and SSO preferences |
| `AuthenticationManager` | Microsoft Entra ID OAuth flow, token management, Keychain storage |
| `PersistenceManager` | Chat message and conversation state persistence |

### Views (in SceneDelegate.swift)

| View | Purpose |
|------|---------|
| `RootView` | Navigation controller - shows setup, login, or chat based on state |
| `DomainSetupView` | First-run domain configuration screen |
| `LoginView` | Microsoft SSO login screen |
| `ChatContentView` | Main chat interface |
| `SettingsView` | Domain, SSO, and data management settings |
| `MessageBubbleView` | Individual message display |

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

// OAuth token response
struct TokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String?
    let idToken: String?
}
```

## API Integration

**Endpoint:** `POST https://{configured-domain}/api/ask`

**Request Headers:**
```
Content-Type: application/json
Authorization: Bearer {access_token}  // If SSO enabled
```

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

**Error Handling:**
- 401 Unauthorized: Triggers re-authentication flow
- Other errors: Displayed in chat as error message

## Coding Conventions

### Naming

- **Types/Classes**: PascalCase (`ChatViewModel`, `ChatMessage`)
- **Views**: Suffix with `View` (`MessageBubbleView`, `ChatContentView`)
- **ViewModels**: Suffix with `ViewModel` (`ChatViewModel`)
- **Managers**: Suffix with `Manager` (`ConfigurationManager`, `AuthenticationManager`)
- **Methods/Properties**: camelCase (`sendMessage`, `isLoading`)

### Code Organization

Use `// MARK: -` comments to organize code sections:
```swift
// MARK: - Root View (Handles Setup Flow)
// MARK: - Domain Setup View
// MARK: - Login View (SSO)
// MARK: - Settings View
// MARK: - Chat Content View
// MARK: - Data Models
// MARK: - Configuration Manager
// MARK: - Authentication Manager (EntraID SSO)
// MARK: - Persistence Manager
// MARK: - View Model
```

### SwiftUI Patterns

```swift
// Singleton managers as StateObjects
@StateObject private var configManager = ConfigurationManager.shared
@StateObject private var authManager = AuthenticationManager.shared

// Environment objects for child views
.environmentObject(configManager)
.environmentObject(authManager)

// Published properties in managers
@Published var serverDomain: String
@Published var isAuthenticated = false
```

### Error Handling

```swift
enum ChatError: LocalizedError {
    case invalidURL
    case invalidResponse
    case serverError(statusCode: Int)
    case serverMessage(String)
    case unauthorized
}

enum AuthError: LocalizedError {
    case configurationMissing(String)
    case userCancelled
    case tokenExchangeFailed
    // ...
}
```

### Keychain Storage

Sensitive data (tokens) stored in Keychain:
```swift
// Keys
private let accessTokenKey = "com.elliechat.accessToken"
private let refreshTokenKey = "com.elliechat.refreshToken"
private let userEmailKey = "com.elliechat.userEmail"

// Storage uses kSecAttrAccessibleAfterFirstUnlock for background access
```

## App Flow

```
┌─────────────────┐
│   App Launch    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐     No      ┌─────────────────┐
│ Domain Config?  │────────────▶│ DomainSetupView │
└────────┬────────┘             └────────┬────────┘
         │ Yes                           │
         ▼                               │
┌─────────────────┐     No      ┌────────┴────────┐
│ SSO Enabled &   │────────────▶│   LoginView     │
│ Authenticated?  │             └────────┬────────┘
└────────┬────────┘                      │
         │ Yes or SSO disabled           │
         ▼                               │
┌─────────────────┐◀─────────────────────┘
│ ChatContentView │
└─────────────────┘
```

## Development Workflow

### Building

Open `EllieChat/EllieChat.xcodeproj` in Xcode and select the appropriate target:
- **iOS Simulator/Device**: Select "EllieChat (iOS)"
- **macOS**: Select "EllieChat (macOS)"

### Testing SSO

1. Configure `EntraIDClientID` and `EntraIDTenantID` in Info.plist
2. Register the redirect URI in Azure Portal
3. Build and run on device (simulator has limited auth session support)
4. Clear UserDefaults to test first-run experience:
   ```swift
   UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
   ```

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
- AuthenticationServices (ASWebAuthenticationSession for SSO)
- Security (Keychain for token storage)

## Guidelines for AI Assistants

### When Modifying Code

1. **Primary edit location**: `iOS (App)/SceneDelegate.swift` contains all active SwiftUI code
2. **Configuration**: Update `iOS (App)/Info.plist` for app configuration changes
3. **Maintain MVVM separation**: Keep business logic in ViewModel/Managers, UI in Views
4. **Use async/await**: All network code should use modern Swift concurrency
5. **Add @MainActor**: All ViewModel classes and UI-updating methods must be marked with `@MainActor`
6. **Secure storage**: Use Keychain for sensitive data (tokens), UserDefaults for preferences

### Common Tasks

**Changing default domain:**
- Edit `DefaultServerDomain` in `iOS (App)/Info.plist`

**Disabling SSO by default:**
- Set `DefaultSSOEnabled` to `false` in `iOS (App)/Info.plist`

**Adding new settings:**
1. Add key to `ConfigurationManager`
2. Add UI to `SettingsView`
3. Add Info.plist key if configurable at build time

**Modifying authentication flow:**
- Update `AuthenticationManager` in `SceneDelegate.swift`
- OAuth configuration is in `buildAuthorizationURL()` method

### Don'ts

- Don't add external dependencies without explicit approval
- Don't modify `project.pbxproj` manually (use Xcode)
- Don't change bundle identifiers without understanding signing implications
- Don't store sensitive data in UserDefaults (use Keychain)
- Don't remove the Safari extension targets (they're bundled with the app)

## Version Info

- **Current Version**: 1.0.0
- **Build**: v0.0.1
- **Created**: December 12, 2025
