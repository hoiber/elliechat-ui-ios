//
//  TESTING_GUIDE.md
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

# EllieChat Testing Guide

## Overview
This document outlines the testing strategy for the EllieChat iOS application.

## Running Tests

### Automated Tests
1. Open the project in Xcode
2. Press `Cmd + U` to run all tests
3. Or use `Cmd + 6` to open the Test Navigator and run specific tests

### Manual Testing Checklist

#### 1. Basic Functionality
- [ ] App launches without crashing
- [ ] Chat interface displays correctly
- [ ] Navigation title shows "EllieChat"
- [ ] Input field is visible and accessible

#### 2. Message Sending
- [ ] Typing in the text field works
- [ ] Send button is disabled when text is empty
- [ ] Send button is enabled when text is present
- [ ] Send button is disabled while loading
- [ ] Pressing Return/Enter sends the message
- [ ] User message appears immediately after sending
- [ ] Message text field clears after sending
- [ ] Keyboard dismisses after sending

#### 3. Message Display
- [ ] User messages appear on the right side
- [ ] Assistant messages appear on the left side
- [ ] User messages have blue background
- [ ] Assistant messages have gray background
- [ ] Timestamps are displayed correctly
- [ ] Messages are readable with proper contrast
- [ ] Long messages wrap correctly
- [ ] Multiple messages display in correct order

#### 4. Scrolling Behavior
- [ ] Chat auto-scrolls to bottom when new message arrives
- [ ] Scroll animation is smooth
- [ ] Can manually scroll up to view history
- [ ] Auto-scroll works even when scrolled up
- [ ] Tapping on message area dismisses keyboard

#### 5. Loading States
- [ ] Loading indicator appears while waiting for response
- [ ] "Ellie is thinking..." text is visible
- [ ] Input is disabled during loading
- [ ] Multiple messages can't be sent simultaneously

#### 6. Error Handling
- [ ] Network errors are displayed to the user
- [ ] Error banner shows warning icon
- [ ] Error message is readable
- [ ] "Dismiss" button removes error banner
- [ ] Can send new messages after an error
- [ ] Error messages appear in chat (fallback)

#### 7. Menu Actions
- [ ] Menu button (ellipsis) is visible
- [ ] Menu opens when tapped
- [ ] "Clear Chat" option is present
- [ ] "Settings" option is present
- [ ] Clear Chat removes all messages
- [ ] Confirmation before clearing (future enhancement)

#### 8. Edge Cases
- [ ] Empty messages (whitespace only) are not sent
- [ ] Very long messages display correctly
- [ ] Rapid message sending is handled
- [ ] App backgrounding/foregrounding works
- [ ] Orientation changes are handled (iPad)
- [ ] VoiceOver accessibility works
- [ ] Dynamic Type scales correctly

#### 9. Performance
- [ ] No lag when typing
- [ ] Smooth scrolling with many messages
- [ ] No memory leaks after extended use
- [ ] Network requests timeout appropriately

#### 10. Visual Polish
- [ ] Dark mode is supported
- [ ] Colors match system theme
- [ ] SF Symbols render correctly
- [ ] Spacing and padding are consistent
- [ ] Transitions are smooth

## Testing with Mock Data

To test the UI without a network connection, use `MockChatViewModel`:

```swift
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(MockChatViewModel())
    }
}
```

## Known Issues

### Current Limitations
1. Messages are not persisted (lost on app restart)
2. No offline mode indicator
3. No pull-to-refresh
4. No message copying functionality
5. No conversation history browsing
6. No image/file sharing support

### Future Enhancements
1. Add message persistence with SwiftData
2. Add network reachability monitoring
3. Add message retry on failure
4. Add haptic feedback
5. Add typing indicators
6. Add read receipts
7. Add message reactions
8. Add voice input support
9. Add conversation export/sharing

## Performance Benchmarks

Target performance metrics:
- Initial launch: < 1 second
- Message send latency: < 100ms (to UI)
- Scroll performance: 60 FPS
- Memory usage: < 50MB for 100 messages

## Accessibility Testing

Test with:
- VoiceOver enabled
- Large text sizes (accessibility sizes)
- Bold text enabled
- Reduce motion enabled
- Increase contrast enabled
- Button shapes enabled

## Device Testing Matrix

| Device | iOS Version | Status |
|--------|-------------|--------|
| iPhone 15 Pro | iOS 18.0 | ✅ |
| iPhone 14 | iOS 17.0 | ⏳ |
| iPhone SE (3rd) | iOS 17.0 | ⏳ |
| iPad Pro 12.9" | iOS 18.0 | ⏳ |
| iPad Air | iOS 17.0 | ⏳ |

## Network Testing

Test scenarios:
1. ✅ Normal connection
2. ⏳ Slow connection (3G simulation)
3. ⏳ No connection (Airplane mode)
4. ⏳ Intermittent connection
5. ⏳ Server timeout
6. ⏳ Server returning 500 error
7. ⏳ Server returning malformed JSON

## Regression Testing

When making changes, always verify:
1. Existing tests still pass
2. No new warnings in console
3. No visual regressions
4. No performance degradation
5. Accessibility still works

## Continuous Integration

Future: Set up automated testing with:
- GitHub Actions or Xcode Cloud
- Run tests on every PR
- Generate test coverage reports
- Automated UI testing with XCUITest

---

Last Updated: January 25, 2026
