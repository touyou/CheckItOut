import DeclaredAgeRange
import SwiftUI

extension View {
    /// 米国の一部の州の法律は、年齢で変わる機能が無いアプリにも、起動したときに年齢の範囲をたずねるよう求めている。
    /// このアプリは年齢で何も変えないので、必要な地域でだけたずね、答えは読まずに捨てる。
    func requestsAgeRangeWhereRequired() -> some View {
        modifier(AgeRangeRequest())
    }
}

private struct AgeRangeRequest: ViewModifier {
    @Environment(\.requestAgeRange) private var requestAgeRange
    @AppStorage("ageRangeRequested") private var isRequested = false

    func body(content: Content) -> some View {
        content.task { await requestIfRequired() }
    }

    private func requestIfRequired() async {
        guard !isRequested, await isRequestRequired() else { return }
        do {
            _ = try await requestAgeRange(ageGates: 13, 16, 18)
            isRequested = true
        } catch {
            // 案内を断られたら、もうたずねない。通信できないときなどは次の起動でたずね直す
            if #available(iOS 27.0, *), case AgeRangeService.Error.declinedOnboarding = error {
                isRequested = true
            }
        }
    }

    private func isRequestRequired() async -> Bool {
        guard #available(iOS 26.2, *) else { return false }
        if (try? await AgeRangeService.shared.isEligibleForAgeFeatures) == true { return true }
        guard #available(iOS 26.4, *) else { return false }
        let features = try? await AgeRangeService.shared.requiredRegulatoryFeatures
        return features?.contains(.declaredAgeRangeRequired) == true
    }
}
