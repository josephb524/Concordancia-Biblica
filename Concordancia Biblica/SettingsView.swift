//
//  SettingsView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.colorScheme) var colorScheme
    @State private var isDarkMode = false
    @State private var fontSize: CGFloat = 14
    
    var body: some View {
        Form {
            Toggle(isOn: $isDarkMode) {
                Text("Dark Mode")
            }
            .onChange(of: isDarkMode) { value in
                UIApplication.shared.windows.first?.overrideUserInterfaceStyle = value ? .dark : .light
            }
            
            VStack {
                Text("Font Size: \(Int(fontSize))")
                Slider(value: $fontSize, in: 12...24, step: 1)
            }
        }
        .navigationTitle("Configuraciones")
    }
}
