//
//  AppDelegate.swift
//  EllieChat
//
//  Handles application lifecycle and background execution.
//

import UIKit
import os.log

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?
    private let logger = Logger(subsystem: "elab.EllieChat", category: "AppDelegate")

    /// Tracks last fetch time to determine if new data is available
    private var lastFetchTime: Date?

    // MARK: - Application Lifecycle

    /// Called when the application finishes launching.
    /// Configures background fetch and other app-wide settings.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Configure background fetch with reasonable interval
        // Using minimumBackgroundFetchInterval for chat apps where timely updates matter
        application.setMinimumBackgroundFetchInterval(UIApplication.backgroundFetchIntervalMinimum)
        logger.info("Application launched, background fetch configured")

        return true
    }

    /// Returns the configuration for connecting scenes.
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    // MARK: - Background Fetch

    /// Handles background fetch requests from the system.
    /// - Parameters:
    ///   - application: The application instance
    ///   - completionHandler: Must be called with the fetch result
    func application(
        _ application: UIApplication,
        performFetchWithCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        logger.info("Background fetch started")

        // Check if we have a configured URL to fetch from
        guard let urlString = UserDefaults.standard.string(forKey: "libreChatURL"),
              let url = URL(string: urlString) else {
            logger.info("No LibreChat URL configured, skipping fetch")
            completionHandler(.noData)
            return
        }

        // Perform a lightweight check to keep the connection warm
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.httpMethod = "HEAD"

        URLSession.shared.dataTask(with: request) { [weak self] _, response, error in
            guard let self = self else {
                completionHandler(.failed)
                return
            }

            if let error = error {
                self.logger.error("Background fetch failed: \(error.localizedDescription)")
                completionHandler(.failed)
                return
            }

            if let httpResponse = response as? HTTPURLResponse,
               (200...299).contains(httpResponse.statusCode) {
                self.logger.info("Background fetch successful")
                self.lastFetchTime = Date()
                completionHandler(.newData)
            } else {
                self.logger.warning("Background fetch returned unexpected status")
                completionHandler(.noData)
            }
        }.resume()
    }

    // MARK: - Remote Notifications

    /// Called when the app successfully registers for remote notifications.
    /// - Parameters:
    ///   - application: The application instance
    ///   - deviceToken: The device token for push notifications
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
        logger.info("Successfully registered for remote notifications")
        logger.debug("Device token: \(tokenString)")

        // Store token for potential use with LibreChat push notification service
        UserDefaults.standard.set(tokenString, forKey: "pushDeviceToken")
    }

    /// Called when remote notification registration fails.
    /// - Parameters:
    ///   - application: The application instance
    ///   - error: The error that occurred during registration
    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        logger.error("Failed to register for remote notifications: \(error.localizedDescription)")

        // Clear any existing token since registration failed
        UserDefaults.standard.removeObject(forKey: "pushDeviceToken")
    }

    /// Handles incoming remote notifications when the app is in background or foreground.
    /// - Parameters:
    ///   - application: The application instance
    ///   - userInfo: The notification payload
    ///   - completionHandler: Must be called with the fetch result
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        logger.info("Received remote notification")

        // Check for valid notification payload
        guard !userInfo.isEmpty else {
            logger.warning("Empty notification payload received")
            completionHandler(.noData)
            return
        }

        // Log notification type for debugging
        if let aps = userInfo["aps"] as? [String: Any] {
            logger.debug("APS payload received: \(aps.keys.joined(separator: ", "))")
        }

        // Notify the app that new data may be available
        NotificationCenter.default.post(
            name: NSNotification.Name("RemoteNotificationReceived"),
            object: nil,
            userInfo: userInfo
        )

        completionHandler(.newData)
    }
}
