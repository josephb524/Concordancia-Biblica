//
//  ContentView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            SearchView()
                .tabItem {
                    Label("Search", systemImage: "magnifyingglass")
                }
                //.environmentObject(BibleData.shared)
                
            FavoritesView()
                .tabItem {
                    Label("Favorites", systemImage: "star.fill")
                }
                //.environmentObject(BibleData.shared)  // Provide the BibleData environment object
            
            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
    }
}

#Preview {
    ContentView()
}
