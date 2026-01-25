//
//  SceneDelegate.swift
//  EllieChat
//
//  UIKit scene delegate that launches the SwiftUI ContentView
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        // Load persisted state on launch
        PersistenceManager.shared.loadState()

        // Create the SwiftUI view
        let contentView = RootView()

        // Create a hosting controller to wrap the SwiftUI view
        let hostingController = UIHostingController(rootView: contentView)

        // Create and configure the window
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = hostingController
        window.makeKeyAndVisible()

        self.window = window
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called when the scene is released by the system
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene moves from inactive to active state
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Save state when resigning active
        PersistenceManager.shared.saveState()
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Refresh auth state when returning to foreground
        Task {
            await AuthenticationManager.shared.refreshTokenIfNeeded()
        }
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Save state when entering background
        PersistenceManager.shared.saveState()
    }
}
