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

    func body(content: Content) -> some View {
        content.task {
            guard #available(iOS 26.4, *),
                  let features = try? await AgeRangeService.shared.requiredRegulatoryFeatures,
                  features.contains(.declaredAgeRangeRequired) else { return }
            _ = try? await requestAgeRange(ageGates: 18)
        }
    }
}
