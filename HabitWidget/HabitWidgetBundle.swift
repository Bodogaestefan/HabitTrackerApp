//
//  HabitWidgetBundle.swift
//  HabitWidget
//
//  Created by Bodogae George Stefan on 30/09/2026.
//

import WidgetKit
import SwiftUI

@main
struct HabitWidgetBundle: WidgetBundle {
    var body: some Widget {
        HabitWidget()
        HabitWidgetControl()
        HabitWidgetLiveActivity()
        CompanionWidget()
    }
}
