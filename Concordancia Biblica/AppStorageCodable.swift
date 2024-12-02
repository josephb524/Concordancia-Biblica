//
//  AppStorageCodable.swift
//  Concordancia Biblica
//
//  Created by Jose Pimentel on 11/25/24.
//

import SwiftUI

@propertyWrapper
struct AppStorageCodable<T: Codable>: DynamicProperty {
    @AppStorage private var storedValue: Data?
    private let defaultValue: T
    private let key: String

    var wrappedValue: T {
        get {
            if let data = storedValue,
               let value = try? JSONDecoder().decode(T.self, from: data) {
                return value
            }
            return defaultValue
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                storedValue = data
            }
        }
    }

    init(wrappedValue defaultValue: T, _ key: String) {
        self.defaultValue = defaultValue
        self.key = key
        self._storedValue = AppStorage(key)
    }
}
