import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Дневник таблицей для системного меню «Поделиться».
struct DiaryTable: Transferable {
    let name: String
    /// Таблица собирается, только когда её и правда отправляют.
    let make: @MainActor @Sendable () throws -> String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { table in
            Data(try await table.make().utf8)
        }
        .suggestedFileName { $0.name }
    }
}
