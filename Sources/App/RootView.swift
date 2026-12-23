import SwiftUI

/// Top-level flow. Derives the onboarding step from app state (no flash on
/// launch) and lets the user click forward through it. Once past onboarding it
/// hands off to the sidebar shell, which never blocks on the library import.
struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    enum Stage: Equatable { case addProvider, preparing, personalize, app }

    /// Set only when the user clicks forward through a step. `nil` = derive from
    /// state.
    @State private var manualStage: Stage?
    /// The screens' view models, shared by both modes' shells so switching
    /// between TV and Movies & Series keeps what each had loaded.
    @State private var models = SectionModels()

    private var stage: Stage {
        if let manualStage { return manualStage }
        if environment.needsProviderSetup { return .addProvider }
        if !environment.preferences.hasOnboarded { return .preparing }
        return .app
    }

    var body: some View {
        Group {
            switch stage {
            case .addProvider:
                ProviderSetupView(onProviderReady: { manualStage = .preparing })
                    .transition(.opacity)

            case .preparing:
                fullScreen {
                    LibraryLoadingView(
                        showStartButton: true,
                        onStart: advanceFromPreparing,
                        onRetry: {
                            Task {
                                if let id = environment.providers.activeID,
                                   id != ProviderStore.demoID {
                                    await environment.removeProvider(id)
                                }
                                manualStage = nil   // back to derived -> addProvider
                            }
                        }
                    )
                }

            case .personalize:
                PersonalizeView(mode: .onboarding, onDone: { manualStage = .app })
                    .transition(.opacity)

            case .app:
                // TV and Movies & Series are separate shells: each with its own
                // sidebar, Home and search. `.id` gives each a fresh shell.
                if let mode = environment.appMode {
                    SidebarShell(mode: mode)
                        .id(mode)
                        .environment(models)
                        .transition(.opacity)
                } else {
                    ModePickerView()
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: stage)
        .animation(.easeInOut(duration: 0.3), value: environment.appMode)
        .onChange(of: environment.needsProviderSetup) { _, needs in
            if needs { manualStage = nil }
        }
        // A Top Shelf deep link opens in the mode it belongs to.
        .onChange(of: environment.pendingRoute) { _, route in
            guard let route else { return }
            let target: AppMode
            switch route {
            case .channel: target = .tv
            case .movie, .series, .genre: target = .vod
            }
            guard environment.appMode != target else { return }
            // The new shell restores its last section; Home is the screen that
            // opens the link, so start there.
            UserDefaults.standard.set("home", forKey: "sidebar.lastSection.v1.\(target.rawValue)")
            environment.enter(target)
        }
    }

    private func advanceFromPreparing() {
        manualStage = environment.preferences.hasOnboarded ? .app : .personalize
    }

    private func fullScreen<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack {
            Palette.canvas.ignoresSafeArea()
            content()
                .frame(maxWidth: 1000)
                .padding(Metrics.screenMargin)
        }
    }
}
