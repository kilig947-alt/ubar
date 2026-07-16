//
//  ubarApp.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct ubarApp: App {
    @StateObject private var model = UBarModel(store: IslandEventStore.preview(from: .preview))
#if os(macOS)
    @State private var windowController: AppWindowController?
#endif

    var body: some Scene {
#if os(macOS)
        WindowGroup("UBar Runtime") {
            Color.clear
                .frame(width: 1, height: 1)
                .onAppear {
                    startRuntime()
                    DispatchQueue.main.async {
                        NSApp.windows.first { $0.title == "UBar Runtime" }?.close()
                    }
                }
        }
        .windowResizability(.contentSize)

        MenuBarExtra {
            Button("Show Workbench") {
                showWorkbench()
            }
            Button("Refresh Now") {
                model.refreshNow()
            }
            Divider()
            Button("Settings...") {
                openSettings()
            }
            Divider()
            Button("Quit UBar") {
                NSApp.terminate(nil)
            }
            .onAppear {
                startRuntime()
            }
        } label: {
            IslandMenuBarLabel(store: model.eventStore)
        }

        Settings {
            SettingsView(model: model)
                .onAppear {
                    startRuntime()
                }
        }
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    openSettings()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
#else
        WindowGroup {
            IslandExpandedView(model: model)
                .onAppear {
                    model.startRefreshing()
                    model.refreshNow(reportSuccess: false)
                }
        }
#endif
    }

#if os(macOS)
    private func startRuntime() {
        model.startRefreshing()
        model.refreshNow(reportSuccess: false)

        if windowController == nil {
            windowController = AppWindowController(model: model)
        }
        DispatchQueue.main.async {
            windowController?.showBar()
        }
    }

    private func openSettings() {
        if windowController == nil {
            windowController = AppWindowController(model: model)
        }
        windowController?.showSettings()
    }

    private func showWorkbench() {
        if windowController == nil {
            windowController = AppWindowController(model: model)
        }
        windowController?.showBar()
        windowController?.showDetails()
    }
#endif
}
