//
//  StringNormalization.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 6/22/24.
//

import Foundation

extension String {
    func normalized() -> String {
        return self.folding(options: .diacriticInsensitive, locale: .current).lowercased()
    }
}
