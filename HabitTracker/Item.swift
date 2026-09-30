//
//  Item.swift
//  HabitTracker
//
//  Created by Bodogae George Stefan on 30/09/2026.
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
