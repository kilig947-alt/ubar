//
//  LoginItemController.swift
//  ubar
//
//  Created by kilig on 2026/6/16.
//

import Foundation
import ServiceManagement

protocol LoginItemControlling: AnyObject {
    func setEnabled(_ enabled: Bool) throws
}

final class AppServiceLoginItemController: LoginItemControlling {
    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
