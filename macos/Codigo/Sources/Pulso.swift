import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
}
@main struct PulsoApp: App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    @StateObject private var model = Session()
    var body: some Scene {
        Window("Pulso",id:"principal") {
            Dashboard(model:model).onAppear { NSApp.activate(ignoringOtherApps:true) }
        }
        .defaultSize(width:1060,height:748)
        .windowResizability(.contentMinSize).windowStyle(.hiddenTitleBar)
        .commands { CommandGroup(replacing:.newItem) {} }
    }
}
