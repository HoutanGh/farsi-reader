import SwiftUI
import TelegramSource

/// Opens the library, then shows signing in or reading.
struct RootView: View {
    @State private var model: AppModel?
    @State private var problem: String?

    var body: some View {
        if let model {
            MainView()
                .environment(model)
        } else if let problem {
            ContentUnavailableView(
                "Farsi Reader couldn't open its library", systemImage: "books.vertical", description: Text(problem))
        } else {
            Color.clear.onAppear(perform: open)
        }
    }

    private func open() {
        do {
            #if DEBUG
            let model = try AppModel(source: DemoSource.ifAsked())
            if !DemoSource.isOn { model.session.start() }
            #else
            let model = try AppModel()
            model.session.start()
            #endif
            self.model = model
        } catch {
            problem = error.localizedDescription
        }
    }
}
