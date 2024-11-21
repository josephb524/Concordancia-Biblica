//
//  Concordancia_BiblicaApp.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

@main
struct Concordancia_BiblicaApp: App {
    init() {
           //_ = BibleData.shared
       }

       var body: some Scene {
           WindowGroup {
               ContentView()
                   //.environmentObject(BibleData.shared)
           }
       }
   }
