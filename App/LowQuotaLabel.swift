import UIKit

/// The "Low quota" capsule (spec tab-bar.md TB-21): amber like the dashboard's `#low-quota-badge`, with the words as
/// the signal, not the colour. A filled `UIButton` the user can't tap: UIKit draws a bar item's plain `UILabel` as a
/// one-colour mask. VoiceOver reads "Low quota".
@MainActor
func makeLowQuotaLabel() -> UIButton {
    var configuration = UIButton.Configuration.filled()
    configuration.cornerStyle = .capsule
    configuration.baseBackgroundColor = .systemOrange
    configuration.baseForegroundColor = .black
    configuration.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 8, bottom: 3, trailing: 8)
    let title = String(localized: "lowQuota.label", defaultValue: "Low quota")
    configuration.attributedTitle = AttributedString(title,
                                                     attributes: AttributeContainer([.font: UIFont.preferredFont(forTextStyle: .caption1).bold()]))
    let button = UIButton(configuration: configuration)
    button.isUserInteractionEnabled = false
    button.isAccessibilityElement = true  // one element, not the button and its text
    button.accessibilityLabel = title
    button.accessibilityTraits = .staticText
    return button
}

private extension UIFont {
    func bold() -> UIFont { UIFont(descriptor: fontDescriptor.withSymbolicTraits(.traitBold) ?? fontDescriptor, size: 0) }
}
