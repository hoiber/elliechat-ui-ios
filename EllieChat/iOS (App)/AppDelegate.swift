//
//  AppDelegate.swift
//  EllieChat
//
//  Handles application lifecycle and background execution.
//

import UIKit
import BackgroundTasks
import os.log

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?
    private let logger = Logger(subsystem: "elab.EllieChat", category: "AppDelegate")

    /// Background task identifier for app refresh
    private let backgroundTaskIdentifier = "elab.EllieChat.refresh"

    // MARK: - Application Lifecycle

    /// Called when the application finishes launching.
    /// Configures background tasks and other app-wide settings.
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // Register background task
        registerBackgroundTasks()
        logger.info("Application launched, background tasks registered")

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

    func applicationDidEnterBackground(_ application: UIApplication) {
        scheduleAppRefresh()
    }

    // MARK: - Background Tasks (Modern API)

    /// Registers background tasks with the system.
    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: backgroundTaskIdentifier,
            using: nil
        ) { [weak self] task in
            self?.handleAppRefresh(task: task as! BGAppRefreshTask)
        }
    }

    /// Schedules a background app refresh task.
    func scheduleAppRefresh() {
        let request = BGAppRefreshTaskRequest(identifier: backgroundTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60) // 15 minutes

        do {
            try BGTaskScheduler.shared.submit(request)
            logger.info("Background refresh scheduled")
        } catch {
            logger.error("Could not schedule app refresh: \(error.localizedDescription)")
        }
    }

    /// Handles the background app refresh task.
    /// - Parameter task: The background task to handle
    private func handleAppRefresh(task: BGAppRefreshTask) {
        logger.info("Background refresh started")

        // Schedule the next refresh
        scheduleAppRefresh()

        // Create a task to check server connectivity
        let refreshTask = Task {
            await performBackgroundRefresh()
        }

        // Handle task expiration
        task.expirationHandler = {
            refreshTask.cancel()
            self.logger.warning("Background refresh expired")
        }

        // Complete the task when refresh is done
        Task {
            let success = await performBackgroundRefresh()
            task.setTaskCompleted(success: success)
        }
    }

    /// Performs the actual background refresh work.
    /// - Returns: Whether the refresh was successful
    private func performBackgroundRefresh() async -> Bool {
        guard let urlString = UserDefaults.standard.string(forKey: "libreChatURL"),
              let url = URL(string: urlString) else {
            logger.info("No LibreChat URL configured, skipping refresh")
            return false
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.httpMethod = "HEAD"

        do {
            let (_, response) = try await URLSession.shared.data(for: request)

            if let httpResponse = response as? HTTPURLResponse,
               (200...399).contains(httpResponse.statusCode) {
                logger.info("Background refresh successful")
                return true
            } else {
                logger.warning("Background refresh returned unexpected status")
                return false
            }
        } catch {
            logger.error("Background refresh failed: \(error.localizedDescription)")
            return false
        }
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
