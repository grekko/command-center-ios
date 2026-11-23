import CompanionKit
import UIKit

/// The Home Screen Actions (spec SB-24). "Needs you" is static (`UIApplicationShortcutItems` in project.yml);
/// ＋ Change Request is dynamic, so it can follow the Project whose ＋ Change Request sheet opened last. Both route like an App Push.
@MainActor
enum HomeScreenActions {
    private static let projectKey = "homeScreenActions.lastTaskProject"

    private static var lastProject: Int? { UserDefaults.standard.object(forKey: projectKey) as? Int }

    static func install() {
        UIApplication.shared.shortcutItems = [UIApplicationShortcutItem(
            type: HomeScreenAction.newTask.rawValue,
            localizedTitle: String(localized: "shortcut.new-task", defaultValue: "＋ Change Request"),
            localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "square.and.pencil"))]
    }

    /// A page is about to open: a ＋ Change Request sheet makes its Project the one ＋ Change Request opens.
    static func noteVisit(_ url: URL) {
        guard let project = HomeScreenAction.newTaskProject(path: url.path()), project != lastProject else { return }
        UserDefaults.standard.set(project, forKey: projectKey)
    }

    @discardableResult
    static func perform(_ item: UIApplicationShortcutItem) -> Bool {
        guard let target = HomeScreenAction.target(type: item.type, projectID: lastProject) else { return false }
        AppRouter.shared.open(target)
        return true
    }
}
