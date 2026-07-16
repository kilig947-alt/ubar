//
//  EventSource.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

protocol EventSource {
    var name: String { get }

    mutating func scan() throws -> [IslandEvent]
}
