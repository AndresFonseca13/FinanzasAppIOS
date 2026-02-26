import SwiftUI
import UserNotifications
import SwiftData

struct NotificationSettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @Query private var recurringItems: [RecurringTransaction]
    @Query private var categories: [Category]
    @Query private var transactions: [Transaction]
    @Query private var goals: [SavingGoal]

    @AppStorage("theme.mode")        private var themeMode = "system"
    @AppStorage("notif.enabled")     private var masterEnabled = false
    @AppStorage("ai.geminiApiKey")   private var geminiAPIKey = ""

    private var preferredScheme: ColorScheme? {
        switch themeMode {
        case "dark":  return .dark
        case "light": return .light
        default:      return nil
        }
    }
    @AppStorage("notif.recurring") private var recurringEnabled = true
    @AppStorage("notif.budget")    private var budgetEnabled = true
    @AppStorage("notif.goals")     private var goalsEnabled = true
    @AppStorage("notif.weekly")    private var weeklyEnabled = true

    @State private var permissionStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        NavigationStack {
            Form {
                // Apariencia
                Section {
                    HStack {
                        Label("Tema de la app", systemImage: "circle.lefthalf.filled")
                        Spacer()
                        Picker("Tema", selection: $themeMode) {
                            Text("Sistema").tag("system")
                            Text("Claro").tag("light")
                            Text("Oscuro").tag("dark")
                        }
                        .pickerStyle(.menu)
                        .tint(AppTheme.accentBlue)
                    }
                } header: {
                    Text("Apariencia")
                }

                // Inteligencia Artificial
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Gemini API Key", systemImage: "key.fill")
                            .font(.subheadline)
                        SecureField("AIzaSy…", text: $geminiAPIKey)
                            .font(.caption)
                            .textContentType(.password)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                    .padding(.vertical, 2)
                    Link(destination: URL(string: "https://aistudio.google.com/app/apikey")!) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.up.right.square")
                                .font(.caption)
                            Text("Obtener clave gratis en aistudio.google.com")
                                .font(.caption)
                        }
                        .foregroundStyle(AppTheme.accentBlue)
                    }
                } header: {
                    Text("Inteligencia Artificial")
                } footer: {
                    Text("La clave Gemini es gratuita (1.500 solicitudes/día). Tu texto se envía a Google para el análisis.")
                        .font(.caption2)
                }

                // Permission status
                Section {
                    permissionRow
                    if permissionStatus == .denied {
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Label("Abrir Ajustes de iOS", systemImage: "gear")
                                .foregroundStyle(AppTheme.accentBlue)
                        }
                    }
                } header: {
                    Text("Estado de permisos")
                } footer: {
                    if permissionStatus == .denied {
                        Text("Los permisos de notificación están denegados. Ábrelos desde Ajustes de iOS.")
                            .foregroundStyle(AppTheme.dangerRed)
                    }
                }

                // Master toggle
                Section {
                    Toggle(isOn: $masterEnabled) {
                        Label("Activar notificaciones", systemImage: "bell.fill")
                    }
                    .onChange(of: masterEnabled) { _, newValue in
                        if newValue {
                            Task {
                                let granted = await NotificationService.requestPermission()
                                await MainActor.run {
                                    if !granted {
                                        masterEnabled = false
                                    }
                                    Task { await refreshPermissionStatus() }
                                }
                            }
                        } else {
                            NotificationService.cancelAll()
                        }
                    }
                }

                // Per-type toggles (only when master is on)
                if masterEnabled && permissionStatus == .authorized {
                    Section("Tipos de notificación") {
                        Toggle(isOn: $recurringEnabled) {
                            Label("Gastos recurrentes", systemImage: "repeat.circle.fill")
                        }
                        .onChange(of: recurringEnabled) { _, _ in reschedule() }

                        Toggle(isOn: $budgetEnabled) {
                            Label("Alertas de presupuesto", systemImage: "chart.bar.fill")
                        }
                        .onChange(of: budgetEnabled) { _, _ in reschedule() }

                        Toggle(isOn: $goalsEnabled) {
                            Label("Metas de ahorro", systemImage: "flag.fill")
                        }
                        .onChange(of: goalsEnabled) { _, _ in reschedule() }

                        Toggle(isOn: $weeklyEnabled) {
                            Label("Resumen semanal", systemImage: "calendar.badge.clock")
                        }
                        .onChange(of: weeklyEnabled) { _, _ in reschedule() }
                    }
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Listo") { dismiss() }
                }
            }
            .task {
                await refreshPermissionStatus()
            }
        }
        .preferredColorScheme(preferredScheme)
    }

    // MARK: - Permission row

    private var permissionRow: some View {
        HStack {
            Image(systemName: statusIcon)
                .foregroundStyle(statusColor)
            Text(statusText)
                .font(.subheadline)
            Spacer()
            if permissionStatus == .notDetermined {
                Button("Solicitar permiso") {
                    Task {
                        _ = await NotificationService.requestPermission()
                        await refreshPermissionStatus()
                    }
                }
                .font(.caption)
                .buttonStyle(.bordered)
            }
        }
    }

    private var statusIcon: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "checkmark.circle.fill"
        case .denied: return "xmark.circle.fill"
        default: return "questionmark.circle.fill"
        }
    }

    private var statusColor: Color {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return AppTheme.successGreen
        case .denied: return AppTheme.dangerRed
        default: return .secondary
        }
    }

    private var statusText: String {
        switch permissionStatus {
        case .authorized, .provisional, .ephemeral: return "Permisos activos"
        case .denied: return "Permisos denegados"
        default: return "Permisos no configurados"
        }
    }

    // MARK: - Helpers

    @MainActor
    private func refreshPermissionStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionStatus = settings.authorizationStatus
    }

    private func reschedule() {
        guard masterEnabled else { return }
        NotificationService.scheduleAll(
            recurringItems: recurringItems,
            categories: categories,
            transactions: transactions,
            goals: goals
        )
    }
}
