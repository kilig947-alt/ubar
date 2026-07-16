//
//  IslandMenuBarLabel.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import SwiftUI

struct IslandMenuBarLabel: View {
    @ObservedObject var store: IslandEventStore

    var body: some View {
        HStack(spacing: 5) {
            BooMascotView(size: 16)
            if store.pendingCount > 0 {
                Text("\(store.pendingCount)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if let headline = store.headline {
            return "UBar, \(store.pendingCount) active events, top event: \(headline.title)"
        }

        return "UBar, no active events"
    }
}
