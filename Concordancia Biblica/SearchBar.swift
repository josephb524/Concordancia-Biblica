//
//  SearchBar.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import SwiftUI

struct SearchBar: UIViewRepresentable {
    @Binding var text: String
    var onCommit: () -> Void
    var onClear: () -> Void

    class Coordinator: NSObject, UISearchBarDelegate {
        @Binding var text: String
        var onCommit: () -> Void
        var onClear: () -> Void

        init(text: Binding<String>, onCommit: @escaping () -> Void, onClear: @escaping () -> Void) {
            _text = text
            self.onCommit = onCommit
            self.onClear = onClear
        }

        func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
            text = searchText
            if searchText.isEmpty {
                onClear()
            }
        }

        func searchBarSearchButtonClicked(_ searchBar: UISearchBar) {
                    searchBar.resignFirstResponder()
                    onCommit()
                }
        
        func searchBarCancelButtonClicked(_ searchBar: UISearchBar) {
                    searchBar.resignFirstResponder()
                }
    }

    func makeCoordinator() -> Coordinator {
        return Coordinator(text: $text, onCommit: onCommit, onClear: onClear)
    }

    func makeUIView(context: Context) -> UISearchBar {
        let searchBar = UISearchBar(frame: .zero)
        searchBar.delegate = context.coordinator
        searchBar.placeholder = "Buscar palabra"
        return searchBar
    }

    func updateUIView(_ uiView: UISearchBar, context: Context) {
        uiView.text = text
    }
}
//import SwiftUI
//
//struct SearchBar: UIViewRepresentable {
//    @Binding var text: String
//
//    class Coordinator: NSObject, UISearchBarDelegate {
//        @Binding var text: String
//
//        init(text: Binding<String>) {
//            _text = text
//        }
//
//        func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) {
//            text = searchText
//        }
//    }
//
//    func makeCoordinator() -> Coordinator {
//        return Coordinator(text: $text)
//    }
//
//    func makeUIView(context: Context) -> UISearchBar {
//        let searchBar = UISearchBar(frame: .zero)
//        searchBar.delegate = context.coordinator
//        searchBar.placeholder = "Buscar palabra"
//        return searchBar
//    }
//
//    func updateUIView(_ uiView: UISearchBar, context: Context) {
//        uiView.text = text
//    }
//}
