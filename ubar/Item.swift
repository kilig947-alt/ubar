//
//  Item.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
