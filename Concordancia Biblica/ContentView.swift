//
//  ContentView.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct ContentView: View {
    @AppStorage("isDarkMode") private var isDarkMode = false
    let bible: Bible = Bundle.main.decode("bible_rvr1960.json")
    @StateObject private var favoritesManager = FavoritesManager()
    
    init() {
        setupTabBarAppearance()
    }
    
    var body: some View {
        
        ZStack {
            Color(.systemBackground)
                .edgesIgnoringSafeArea(.all)
            TabView {
                SearchView(bible: bible)
                    .tabItem {
                        Label("Buscar", systemImage: "magnifyingglass")
                    }
                    .environmentObject(favoritesManager)
                
                FavoritesView(bible: bible)
                    .tabItem {
                        Label("Favoritos", systemImage: "star.fill")
                    }
                    .environmentObject(favoritesManager)
                
                SettingsView()
                    .tabItem {
                        Label("Configuraciones", systemImage: "gearshape")
                    }
            }
            .preferredColorScheme(isDarkMode ? .dark : .light)
            .navigationBarBackButtonHidden()
        }
    }
    private func setupTabBarAppearance() {
            let appearance = UITabBarAppearance()
            appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor.systemBackground 
            
            UITabBar.appearance().standardAppearance = appearance
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
}

#Preview {
    ContentView()
}
