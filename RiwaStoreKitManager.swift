import Foundation
import StoreKit

@MainActor
final class RiwaStoreKitManager {
    static let shared = RiwaStoreKitManager()
    static let vipYearlyProductId = "com.riwa.muslim.vip.yearly"

    private var updatesTask: Task<Void, Never>?
    private init() {}

    func startTransactionListener() async {
        guard updatesTask == nil else { return }
        updatesTask = Task.detached(priority: .background) {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
            }
        }
    }

    func fetchLocalizedPrice() async -> String? {
        do {
            let products = try await Product.products(for: [Self.vipYearlyProductId])
            return products.first?.displayPrice
        } catch {
            return nil
        }
    }

    func purchase(productId: String) async -> [String: Any] {
        do {
            let products = try await Product.products(for: [productId])
            guard let product = products.first else {
                return [
                    "status": "error",
                    "message": "باقة الاشتراك لم تُربط بعد في App Store Connect (سيعمل الدفع الفعلي تلقائياً بعد إضافة المنتج \(productId) في App Store Connect)."
                ]
            }

            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    let iso = ISO8601DateFormatter()
                    let expiry = transaction.expirationDate ?? Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
                    return [
                        "status": "purchased",
                        "transactionId": String(transaction.id),
                        "expiresAtIso": iso.string(from: expiry),
                        "priceLabel": product.displayPrice
                    ]
                case .unverified:
                    return ["status": "error", "message": "تعذر التحقق من إيصال Apple StoreKit."]
                }
            case .userCancelled:
                return ["status": "cancelled"]
            case .pending:
                return ["status": "error", "message": "عملية الشراء بانتظار موافقة العائلة أو البنك."]
            @unknown default:
                return ["status": "cancelled"]
            }
        } catch {
            return ["status": "error", "message": error.localizedDescription]
        }
    }

    func restore() async -> [String: Any] {
        do {
            try await AppStore.sync()
            let iso = ISO8601DateFormatter()
            for await result in Transaction.currentEntitlements {
                if case .verified(let tx) = result, tx.productID == Self.vipYearlyProductId {
                    let expiry = tx.expirationDate ?? Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
                    if expiry > Date() {
                        return [
                            "status": "restored",
                            "transactionId": String(tx.id),
                            "expiresAtIso": iso.string(from: expiry)
                        ]
                    }
                }
            }
            return ["status": "error", "message": "لم يتم العثور على اشتراك رواء بلس نشط على حساب Apple ID هذا."]
        } catch {
            return ["status": "error", "message": error.localizedDescription]
        }
    }
}
