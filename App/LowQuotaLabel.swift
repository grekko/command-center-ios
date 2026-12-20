import UIKit

/// The "Low quota" capsule (spec tab-bar.md TB-21): amber like the dashboard's `#low-quota-badge`, with the words as
/// the signal, not the colour. A filled `UIButton` the user can't tap: UIKit draws a bar item's plain `UILabel` as a
/// one-colour mask.
@MainActor
func makeLowQuotaLabel() -> UIButton {
    var configuration = UIButton.Configuration.filled()
    configuration.cornerStyle = .capsule
    configuration.baseBackgroundColor = .systemOrange
    configuration.baseForegroundColor = .black
    configuration.contentInsets = NSDirectionalEdgeInsets(top: 3, leading: 8, bottom: 3, trailing: 8)
    let title = String(localized: "lowQuota.label", defaultValue: "Low quota")
    configuration.attributedTitle = AttributedString(title,
                                                     attributes: AttributeContainer([.font: UIFont.boldSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize)]))
    let button = UIButton(configuration: configuration)
    button.isUserInteractionEnabled = false
    button.accessibilityTraits = .staticText
    return button
}
