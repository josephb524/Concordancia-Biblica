//
//  ShareSheet.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 2/1/25.
//

import SwiftUI

struct ShareSheet: UIViewControllerRepresentable {
    // The items to share. This can be text, images, URLs, etc.
    var activityItems: [Any]
    // Optional: any custom activities you want to include
    var applicationActivities: [UIActivity]? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        // Create and return the UIActivityViewController
        let controller = UIActivityViewController(
            activityItems: activityItems,
            applicationActivities: applicationActivities)
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        // No update logic is needed here.
    }
}
