import SwiftUI

/// The pool's password rules, ticked off as the person types (RFC 0135 §5.1).
struct PasswordRules: View {
    let policy: AuthMethods.PasswordPolicy
    let password: String

    static func satisfied(_ password: String, _ policy: AuthMethods.PasswordPolicy) -> Bool {
        rules(policy).allSatisfy { $0.check(password) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Self.rules(policy), id: \.label) { rule in
                let met = rule.check(password)
                Label(rule.label, systemImage: met ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(met ? Color.green : Color.secondary)
                    .font(.footnote)
                    .accessibilityLabel(Text(rule.label) + Text(met ? ", done" : ", not yet"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private struct Rule {
        let label: String
        let check: (String) -> Bool
    }

    private static func rules(_ policy: AuthMethods.PasswordPolicy) -> [Rule] {
        var rules = [Rule(label: String(localized: "At least \(policy.minLength) characters")) { $0.count >= policy.minLength }]
        if policy.lowercase { rules.append(Rule(label: String(localized: "A lowercase letter")) { $0.contains(where: \.isLowercase) }) }
        if policy.uppercase { rules.append(Rule(label: String(localized: "An uppercase letter")) { $0.contains(where: \.isUppercase) }) }
        if policy.digits { rules.append(Rule(label: String(localized: "A number")) { $0.contains(where: \.isNumber) }) }
        if policy.symbols {
            rules.append(Rule(label: String(localized: "A symbol")) { $0.contains { !$0.isLetter && !$0.isNumber && !$0.isWhitespace } })
        }
        return rules
    }
}
