//
//  SceneDelegate.swift
//  EllieChat
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }

        let contentView = ContentView()
        let hostingController = UIHostingController(rootView: contentView)

        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = hostingController
        window.makeKeyAndVisible()

        self.window = window
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called when the scene is released by the system
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Restart any tasks paused when scene was inactive
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when scene moves from active to inactive state
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called when scene transitions from background to foreground
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Schedule background refresh when entering background
        if let appDelegate = UIApplication.shared.delegate as? AppDelegate {
            appDelegate.scheduleAppRefresh()
        }
    }
}
