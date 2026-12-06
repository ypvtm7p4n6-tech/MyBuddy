import SwiftUI

@main
struct ChipTycoonApp: App {
    @State private var store = GameStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                #if os(macOS)
                .frame(minWidth: 900, minHeight: 640)
                #endif
                .onChange(of: scenePhase) { _, phase in
                    if phase != .active { store.save() }
                }
        }
        #if os(macOS)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Nieuw spel") { store.game = nil; store.speed = 0 }
                    .keyboardShortcut("n")
                Button("Opslaan") { store.save() }
                    .keyboardShortcut("s")
            }
            CommandMenu("Tijd") {
                Button("Pauze") { store.speed = 0 }.keyboardShortcut(.space, modifiers: [])
                Button("Snelheid 1") { store.speed = 1 }.keyboardShortcut("1")
                Button("Snelheid 2") { store.speed = 2 }.keyboardShortcut("2")
                Button("Snelheid 3") { store.speed = 3 }.keyboardShortcut("3")
                Button("Snelheid 4") { store.speed = 4 }.keyboardShortcut("4")
            }
        }
        #endif
    }
}
