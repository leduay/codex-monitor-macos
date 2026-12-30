import Charts
import Combine
import SwiftUI

enum Appearance: String, CaseIterable {
    case light = "Claro"
    case dark = "Oscuro"
    case system = "Sistema"

    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

extension Kind {
    var tint: Color {
        switch family {
        case "Conversaciones": return .indigo
        case "Perfiles y estado": return .teal
        case "Para revisar": return .orange
        default: return .secondary
        }
    }
}
func dateText(_ date: Date) -> String {
    date.formatted(.dateTime.day().month().hour().minute().second().locale(Locale(identifier: "es_ES")))
}
func reveal(_ path: String) { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)]) }
extension View {
    func panel() -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading).padding(16)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.primary.opacity(0.09)))
    }
}
