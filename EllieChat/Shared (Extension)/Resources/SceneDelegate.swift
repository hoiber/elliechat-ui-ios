//
//  SceneDelegate.swift
//  iOS (App)
//
//  Created by thomas on 12/12/2025.
//

import UIKit
import SwiftUI

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        // Create the SwiftUI view - using ContentView from ContentView.swift
        let contentView = ContentView()
        
        // Create a hosting controller to wrap the SwiftUI view
        let hostingController = UIHostingController(rootView: contentView)
        
        // Create and configure the window
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = hostingController
        window.makeKeyAndVisible()
        
        self.window = window
    }

}
