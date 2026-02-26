import SwiftUI
import SwiftData

struct AIAssistantView: View {
    @Binding var isPresented: Bool

    @Environment(\.colorScheme)  private var colorScheme
    @AppStorage("theme.mode")    private var themeMode = "system"
    @AppStorage("ai.geminiApiKey") private var apiKey = ""

    @Query private var categories: [Category]
    @Query(filter: #Predicate<Wallet> { $0.isActive }) private var wallets: [Wallet]

    @State private var viewModel = AIAssistantViewModel()
    @State private var selectedTab = 0   // 0 = Texto, 1 = Voz
    @State private var pulseScale: CGFloat = 1.0
    @State private var lastAnalyzedText = ""
    // Local @State binding for navigation — required for @Observable + navigationDestination on iOS 26
    @State private var showingConfirmation = false

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(hex: "#131720") : AppTheme.cardBackground
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    tabPicker
                    if apiKey.trimmingCharacters(in: .whitespaces).isEmpty { noApiKeyBanner }
                    if selectedTab == 0 { textInputSection } else { voiceInputSection }
                    if let err = viewModel.error { errorBanner(err) }
                }
                .padding(.top, 16)
                .padding(.bottom, 40)
                .animation(.easeInOut(duration: 0.25), value: selectedTab)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Asistente IA")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { isPresented = false }
                }
            }
            // Sync ViewModel → local state (needed because @Observable binding
            // doesn't reliably trigger navigationDestination on iOS 26)
            .onChange(of: viewModel.isShowingConfirmation) { _, new in
                if new { showingConfirmation = true }
            }
            .onChange(of: showingConfirmation) { _, new in
                if !new { viewModel.isShowingConfirmation = false }
            }
            .navigationDestination(isPresented: $showingConfirmation) {
                if let extracted = viewModel.extracted {
                    AITransactionConfirmView(extracted: extracted, isPresented: $isPresented)
                }
            }
        }
        .preferredColorScheme(preferredScheme)
        .onChange(of: selectedTab) { _, _ in
            viewModel.speechService.stopRecording()
            viewModel.service.error = nil
        }
    }

    // MARK: - Tab Picker

    private var tabPicker: some View {
        Picker("Modo de entrada", selection: $selectedTab) {
            Text("⌨️  Texto").tag(0)
            Text("🎤  Voz").tag(1)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 20)
    }

    // MARK: - Text Input Section

    private var textInputSection: some View {
        VStack(spacing: 14) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.inputText)
                    .font(.body)
                    .frame(minHeight: 130, maxHeight: 220)
                    .padding(14)
                    .scrollContentBackground(.hidden)

                if viewModel.inputText.isEmpty {
                    Text("Cuéntame qué pasó con tu plata…\n\nEj: \"gasté 150 mil en el mercado de Bancolombia\"")
                        .font(.body)
                        .foregroundStyle(.secondary.opacity(0.65))
                        .padding(.horizontal, 20)
                        .padding(.vertical, 22)
                        .allowsHitTesting(false)
                }
            }
            .background(cardBg)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 8, y: 3)
            .padding(.horizontal, 20)

            analyzeButton(
                text: viewModel.inputText,
                action: {
                    lastAnalyzedText = viewModel.inputText
                    Task {
                        await viewModel.analyze(
                            text: viewModel.inputText,
                            categories: categories,
                            wallets: wallets,
                            apiKey: apiKey
                        )
                    }
                }
            )
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Voice Input Section

    private var voiceInputSection: some View {
        VStack(spacing: 20) {
            micButtonView

            if !viewModel.speechService.transcript.isEmpty {
                transcriptCard
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if !viewModel.speechService.transcript.isEmpty && !viewModel.speechService.isRecording {
                analyzeButton(
                    text: viewModel.speechService.transcript,
                    action: {
                        lastAnalyzedText = viewModel.speechService.transcript
                        Task {
                            await viewModel.analyze(
                                text: viewModel.speechService.transcript,
                                categories: categories,
                                wallets: wallets,
                                apiKey: apiKey
                            )
                        }
                    }
                )
                .padding(.horizontal, 20)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.speechService.transcript.isEmpty)
        .animation(.easeInOut(duration: 0.3), value: viewModel.speechService.isRecording)
    }

    private var micButtonView: some View {
        let isRecording = viewModel.speechService.isRecording
        let denied = viewModel.speechService.permissionDenied
        let buttonColor: Color = denied ? .gray : (isRecording ? AppTheme.dangerRed : AppTheme.accentBlue)

        return VStack(spacing: 14) {
            ZStack {
                if isRecording {
                    Circle()
                        .fill(AppTheme.dangerRed.opacity(0.18))
                        .frame(width: 120, height: 120)
                        .scaleEffect(pulseScale)
                        .onAppear {
                            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                                pulseScale = 1.35
                            }
                        }
                        .onDisappear {
                            pulseScale = 1.0
                        }
                }

                Circle()
                    .fill(buttonColor)
                    .frame(width: 88, height: 88)
                    .shadow(color: buttonColor.opacity(0.4), radius: 12, y: 4)

                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(.white)
            }
            .onTapGesture {
                guard !denied else { return }
                if isRecording {
                    viewModel.speechService.stopRecording()
                } else {
                    Task {
                        let granted = await viewModel.speechService.requestPermissions()
                        guard granted else { return }
                        try? viewModel.speechService.startRecording()
                    }
                }
            }

            Text(
                denied      ? "Permiso denegado. Activa el micrófono en Ajustes de iOS." :
                isRecording ? "Habla ahora… toca para detener" :
                              "Toca el micrófono para hablar"
            )
            .font(.subheadline)
            .multilineTextAlignment(.center)
            .foregroundStyle(denied ? AppTheme.dangerRed : .secondary)
            .padding(.horizontal, 32)
        }
        .padding(.vertical, 12)
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.caption)
                    .foregroundStyle(AppTheme.accentBlue)
                Text("Transcripción en vivo")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }
            Text(viewModel.speechService.transcript)
                .font(.body)
                .foregroundStyle(colorScheme == .dark ? .white : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(cardBg)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.05), radius: 6, y: 2)
        .padding(.horizontal, 20)
    }

    // MARK: - Shared Components

    private func analyzeButton(text: String, action: @escaping () -> Void) -> some View {
        let hasApiKey = !apiKey.trimmingCharacters(in: .whitespaces).isEmpty
        let hasText   = !text.trimmingCharacters(in: .whitespaces).isEmpty
        let disabled  = !hasApiKey || !hasText || viewModel.isLoading

        return Button(action: action) {
            HStack(spacing: 10) {
                if viewModel.isLoading {
                    ProgressView().tint(.white).controlSize(.small)
                    Text("Analizando…").font(.headline)
                } else {
                    Image(systemName: "sparkles").font(.system(size: 14, weight: .bold))
                    Text("Analizar").font(.headline)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(disabled ? AnyShapeStyle(Color.gray.opacity(0.45)) : AnyShapeStyle(AppTheme.gradientPrimary))
            )
        }
        .disabled(disabled)
        .animation(.easeInOut(duration: 0.15), value: viewModel.isLoading)
    }

    private var noApiKeyBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "key.fill")
                .font(.title3)
                .foregroundStyle(AppTheme.warningOrange)
            VStack(alignment: .leading, spacing: 2) {
                Text("API key no configurada")
                    .font(.subheadline).fontWeight(.semibold)
                Text("Ve a Ajustes → Inteligencia Artificial para configurar tu clave Gemini (gratis)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(AppTheme.warningOrange.opacity(colorScheme == .dark ? 0.14 : 0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(AppTheme.warningOrange.opacity(0.3), lineWidth: 1)
        )
        .padding(.horizontal, 20)
    }

    private func errorBanner(_ message: String) -> some View {
        let isRateLimit = message.contains("Límite") || message.contains("límite")
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppTheme.dangerRed)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.dangerRed)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button {
                    viewModel.service.error = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if isRateLimit {
                Text("El free tier de Gemini permite 15 solicitudes/minuto. Espera unos segundos.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button {
                    viewModel.service.error = nil
                    guard !lastAnalyzedText.isEmpty else { return }
                    Task {
                        await viewModel.analyze(
                            text: lastAnalyzedText,
                            categories: categories,
                            wallets: wallets,
                            apiKey: apiKey
                        )
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise").font(.caption)
                        Text("Reintentar").font(.caption).fontWeight(.semibold)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(Capsule().fill(AppTheme.accentBlue))
                }
            }
        }
        .padding(14)
        .background(AppTheme.dangerRed.opacity(colorScheme == .dark ? 0.14 : 0.08))
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(AppTheme.dangerRed.opacity(0.3), lineWidth: 1)
        )
        .padding(.horizontal, 20)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }
}
