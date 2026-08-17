import Combine
import Foundation
import StoreKit

@MainActor
final class StoreKitManager: ObservableObject {
    static let annualProductID = "de.angelschule.bayern.fischerpruefung.jahreszugang365"

    private(set) var annualProduct: Product?
    private var updatesTask: Task<Void, Never>?
    var updatedPurchaseHandler: ((String, UUID) -> Void)?

    init() {
        updatesTask = Task { [weak self] in
            for await verification in Transaction.updates {
                guard !Task.isCancelled,
                      case .verified(let transaction) = verification,
                      transaction.productID == Self.annualProductID,
                      let userID = transaction.appAccountToken,
                      transaction.revocationDate == nil else { continue }

                self?.updatedPurchaseHandler?(verification.jwsRepresentation, userID)
                await transaction.finish()
            }
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    func loadProduct() async throws -> Product {
        if let annualProduct { return annualProduct }
        guard let product = try await Product.products(for: [Self.annualProductID]).first else {
            throw StoreError.productUnavailable
        }
        annualProduct = product
        return product
    }

    func purchaseAnnualAccess(for userID: UUID) async throws -> PurchaseOutcome {
        let product = try await loadProduct()
        switch try await product.purchase(options: [.appAccountToken(userID)]) {
        case .success(let verification):
            switch verification {
            case .verified(let transaction):
                let signedTransaction = verification.jwsRepresentation
                await transaction.finish()
                return .completed(signedTransaction)
            case .unverified:
                throw StoreError.unverifiedTransaction
            }
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            throw StoreError.unknownResult
        }
    }

    func restoreAnnualAccess(for userID: UUID) async throws -> PurchaseOutcome {
        try await AppStore.sync()
        var newest: (date: Date, signedTransaction: String)?

        for await verification in Transaction.all {
            guard case .verified(let transaction) = verification,
                  transaction.productID == Self.annualProductID,
                  transaction.appAccountToken == userID,
                  transaction.revocationDate == nil else { continue }
            if newest == nil || transaction.purchaseDate > newest!.date {
                newest = (transaction.purchaseDate, verification.jwsRepresentation)
            }
        }

        guard let newest else { throw StoreError.noPurchaseToRestore }
        return .completed(newest.signedTransaction)
    }
}

enum PurchaseOutcome {
    case completed(String)
    case pending
    case cancelled
}

enum StoreError: LocalizedError {
    case productUnavailable
    case unverifiedTransaction
    case noPurchaseToRestore
    case unknownResult

    var errorDescription: String? {
        switch self {
        case .productUnavailable:
            return "Der Apple-Jahreszugang ist noch nicht verfügbar. Bitte versuche es später erneut."
        case .unverifiedTransaction:
            return "Apple konnte die Echtheit der Bestellung nicht bestätigen."
        case .noPurchaseToRestore:
            return "Für dieses Apple-Konto wurde kein früherer Jahreszugang gefunden."
        case .unknownResult:
            return "Der Apple-Kauf konnte nicht abgeschlossen werden."
        }
    }
}
