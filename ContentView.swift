import SwiftUI

struct ContentView: View {
    var body: some View {
        ZStack {
            Color(riwaHex: "#071312")
                .ignoresSafeArea()

            RiwaWebViewContainer(urlString: "https://riwa-almuslim.vercel.app")
                .ignoresSafeArea(.container, edges: [.top, .bottom])
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}
