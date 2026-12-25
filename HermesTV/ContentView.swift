import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: ChatViewModel

    private var isModalPresented: Bool {
        viewModel.activePrompt != nil || viewModel.isSettingsPresented
    }

    var body: some View {
        ZStack {
            Theme.backgroundGradient
                .ignoresSafeArea()

            activeScreen
                .disabled(isModalPresented)

            if let card = viewModel.activePrompt {
                PromptCardView(
                    card: card,
                    isSubmitting: viewModel.isSubmittingPrompt,
                    onSelectOption: { option in
                        viewModel.selectPromptOption(option)
                    },
                    onCustomAnswer: {
                        viewModel.beginClarifyCustomAnswer()
                    }
                )
                .transition(.opacity)
                .zIndex(10)
            }

            if viewModel.isSettingsPresented {
                SettingsView(viewModel: viewModel)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: viewModel.interfaceMode)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isChatPresented)
        .animation(.easeInOut(duration: 0.2), value: viewModel.activePrompt != nil)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isSettingsPresented)
    }

    @ViewBuilder
    private var activeScreen: some View {
        if viewModel.interfaceMode == .dialog || viewModel.isChatPresented {
            ChatView(viewModel: viewModel)
                .transition(.opacity)
        } else if viewModel.interfaceMode == .home {
            HomeView(viewModel: viewModel)
                .transition(.opacity)
        } else {
            ShelfView(viewModel: viewModel)
                .transition(.opacity)
        }
    }
}
