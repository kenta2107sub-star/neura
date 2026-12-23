import NeuraCore
import Testing
@testable import Neura

@MainActor
@Suite struct LaunchScenarioTests {
    @Test func scenarioComesOnlyFromTheLaunchArgument() {
        #expect(LaunchScenario.requested(in: ["Neura"]) == nil)
        #expect(LaunchScenario.requested(in: ["Neura", "-uiTesting", "standard"]) == .standard)
    }

    /// 固定のデータがアプリに入っていて、すべて読める。
    @Test func standardSceneLoadsBundledContent() async {
        let model = LaunchScenario.standard.makeModel()
        await model.refresh(force: false)
        #expect(!model.lastUpdateFailed)
        #expect(model.todaysArticles?.isToday == true)
        #expect(model.todayPick?.term.id == "rag")
    }
}
