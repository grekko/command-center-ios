import CompanionKit
import Foundation
import Testing

@Suite("Return to the app: refresh (SB-22) and App Lock (SB-23)")
struct AppReturnTests {
    let left = Date(timeIntervalSince1970: 1_000_000)

    func away(_ seconds: TimeInterval, from state: AppReturn = AppReturn()) -> (AppReturn, AppReturn.Outcome) {
        var state = state
        state.enterBackground(at: left)
        let outcome = state.returnToForeground(at: left + seconds)
        return (state, outcome)
    }

    @Test func shortTripChangesNothing() {
        let (state, outcome) = away(29)
        #expect(outcome == .init(refresh: false, lock: false))
        #expect(!state.locked)
    }

    @Test func halfAMinuteRefreshes() {
        #expect(away(30).1 == .init(refresh: true, lock: false))
        #expect(away(299).1 == .init(refresh: true, lock: false))
    }

    @Test func fiveMinutesLocks() {
        let (state, outcome) = away(300)
        #expect(outcome == .init(refresh: true, lock: true))
        #expect(state.locked)
    }

    @Test func lockTimeoutIsAdjustable() {
        var state = AppReturn(lockAfter: 10)
        state.enterBackground(at: left)
        #expect(state.returnToForeground(at: left + 10).lock)
    }

    @Test func clockSetBackLocks() {
        #expect(away(-60).1 == .init(refresh: true, lock: true))
    }

    @Test func staysLockedUntilUnlocked() {
        var (state, _) = away(600)
        // Face ID cancelled, a quick trip out and back.
        let (again, outcome) = away(10, from: state)
        #expect(outcome.lock)
        #expect(again.locked)
        state.unlock()
        #expect(!state.locked)
        #expect(away(10, from: state).1 == .init(refresh: false, lock: false))
    }

    @Test func survivesARelaunch() {
        // Killed while locked: the stored state comes back locked.
        let (state, _) = away(600)
        var relaunched = AppReturn(backgroundedAt: state.backgroundedAt, locked: state.locked)
        #expect(relaunched.returnToForeground(at: left + 610).lock)
        // Killed in the background before the timeout passed: locks once it has.
        var killed = AppReturn(backgroundedAt: left, locked: false)
        #expect(killed.returnToForeground(at: left + 301).lock)
    }

    @Test func firstLaunchDoesNothing() {
        var state = AppReturn()
        #expect(state.returnToForeground(at: left) == .init(refresh: false, lock: false))
    }

    @Test func noLockWithoutATimeout() {
        // Debug on a simulator (no passcode): lockAfter .infinity never locks, not even after a long trip or a clock set back.
        var state = AppReturn(lockAfter: .infinity)
        state.enterBackground(at: left)
        #expect(state.returnToForeground(at: left + 3600) == .init(refresh: true, lock: false))
        var setBack = AppReturn(lockAfter: .infinity)
        setBack.enterBackground(at: left)
        #expect(setBack.returnToForeground(at: left - 60) == .init(refresh: true, lock: false))
        #expect(!setBack.locked)
    }

    @Test func savedLockClearsWithoutATimeout() {
        let relaunched = AppReturn(backgroundedAt: nil, locked: true, lockAfter: .infinity)
        #expect(!relaunched.locked)
    }

    @Test func returnClearsTheTimestamp() {
        let (state, _) = away(40)
        #expect(state.backgroundedAt == nil)
    }
}

@Suite("Home Screen Actions (SB-24)")
struct HomeScreenActionTests {
    @Test func needsYouOpensTheNeedsYouPage() {
        #expect(HomeScreenAction.target(type: HomeScreenAction.needsYou.rawValue, projectID: 3) == .page("/needs_you"))
    }

    @Test func newTaskOpensTheLastProjectsTask() {
        #expect(HomeScreenAction.target(type: HomeScreenAction.newTask.rawValue, projectID: 3) == .page("/projects/3/tasks/new"))
    }

    @Test func newTaskWithoutAProjectOpensTheDashboard() {
        #expect(HomeScreenAction.target(type: HomeScreenAction.newTask.rawValue, projectID: nil) == .dashboard)
    }

    @Test func unknownTypeIsIgnored() {
        #expect(HomeScreenAction.target(type: "something.else", projectID: 3) == nil)
    }

    @Test func remembersTheProjectOfATaskSheet() {
        #expect(HomeScreenAction.newTaskProject(path: "/projects/12/tasks/new") == 12)
    }

    @Test(arguments: ["/projects/12", "/projects/12/tasks", "/projects/x/tasks/new", "/projects/12/tasks/new/extra", "/"])
    func otherPagesAreNotAProject(path: String) {
        #expect(HomeScreenAction.newTaskProject(path: path) == nil)
    }
}
