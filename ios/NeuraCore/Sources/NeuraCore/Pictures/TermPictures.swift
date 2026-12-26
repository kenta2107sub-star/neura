/// 用語の絵と短い説明。
public struct TermPicture: Sendable {
    /// `Term.id`。
    public let id: String
    /// `Term.short` を24字までに縮めた文。新しい事実を加えない。
    public let short: String
    public let scene: PictureScene
    /// 流れの絵の下に添える言葉。部品と同じ数か、なし。
    public let captions: [String]

    init(_ id: String, _ short: String, _ scene: PictureScene, captions: [String] = []) {
        self.id = id
        self.short = short
        self.scene = scene
        self.captions = captions
    }

    /// 対応がない用語は `nil`。
    public static func of(_ termID: String) -> TermPicture? { byID[termID] }

    public static let all: [TermPicture] =
        [basics, data, agents, design, materials, robotics].flatMap { $0 }

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
}

extension Term {
    /// 短い説明。アプリにない用語は、今の一言の説明。
    public var brief: String { TermPicture.of(id)?.short ?? short }
}

extension TermField {
    /// 分野の印。絵のない用語にも使う。
    public var glyph: Glyph {
        switch self {
        case .basics: g("brain")
        case .data: g("database")
        case .agents: g("bot")
        case .design: g("drafting-compass")
        case .materials: g("factory")
        case .robotics: g("forklift")
        }
    }

    /// 分野の輪の下に出す、短い名前。
    public var shortName: String {
        switch self {
        case .basics: "基礎"
        case .data: "データ"
        case .agents: "道具"
        case .design: "設計"
        case .materials: "製造"
        case .robotics: "ロボット"
        }
    }
}

// MARK: - 分野ごとの対応表

private let basics: [TermPicture] = [
    TermPicture("deep-learning", "多くの層を重ね、データの特徴を自ら学ぶ", .network),
    TermPicture(
        "generative-ai", "文章・画像・音声などを作り出すAI",
        .spread(g("wand-sparkles"), gs("image", "file-text", "audio-lines"))),
    TermPicture("token", "AIが文章や画像を扱うときの最小単位", .tokens(["今日", "は", "晴れ", "です"], key: 2)),
    TermPicture(
        "fine-tuning", "学習済みのモデルを、新しいデータで鍛え直す", 
        .flow(gs("brain", "book-open", "brain"), key: 2), captions: ["学習済み", "新しいデータ", "鍛え直す"]),
    TermPicture(
        "closed-ai-model", "中身を公開していないAIモデル",
        .sealed(model: g("brain"), lock: g("lock"), talk: g("message-square-text"))),
    TermPicture(
        "open-ai-model", "学習済みの中身が公開されているAIモデル",
        .spread(g("brain"), gs("download", "download", "download"))),
    TermPicture("natural-language", "人がふだん使う、日本語や英語などの言葉", .talk(g("user"))),
    TermPicture("llm", "巨大なデータで学んだ、言葉を扱うAI", .mass(g("file-text"), g("brain"))),
    TermPicture("hallucination", "AIが、もっともらしく誤りを答える現象", .falseTalk(g("ghost"))),
    TermPicture(
        "multimodal-ai", "文章・画像・音声をまとめて扱えるAI",
        .gather(gs("image", "file-text", "audio-lines"), g("brain"))),
]

private let data: [TermPicture] = [
    TermPicture(
        "rag", "AIが、資料を調べてから答える", .flow(gs("search", "file-text", "message-square-text"), key: 1),
        captions: ["探す", "資料を渡す", "答える"]),
    TermPicture("chunk", "AIが探しやすい大きさに、文書を分ける", .split(g("scissors"))),
    TermPicture("chunking-methods", "文書を分ける、4つのやり方", .splitWays),
    TermPicture(
        "database-types", "用途とデータの形で使い分ける4種類",
        .cards(gs("waypoints", "chart-scatter", "table", "boxes"))),
    TermPicture("embedding", "言葉や画像の意味を、数字の並びで表す", .cluster(g("cat"))),
    TermPicture(
        "knowledge-graph", "ものごとと、その関係をつないだデータ",
        .relations(gs("user", "building", "map-pin", "book-open", "calendar"))),
    TermPicture(
        "data-lake-vs-warehouse", "生のまま貯める湖と、整えて分析する倉庫",
        .versus(g("waves-horizontal"), g("warehouse"))),
    TermPicture(
        "etl-vs-elt", "データの変換を、いつどこで行うかが違う",
        .twoFlows(gs("database", "funnel", "warehouse"), gs("database", "warehouse", "funnel"), keys: [1, 2])),
    TermPicture(
        "graph-rag", "文書を知識グラフにして、全体への質問に答える",
        .flow(gs("search", "waypoints", "message-square-text"), key: 1),
        captions: ["探す", "つながりを渡す", "答える"]),
    TermPicture(
        "hybrid-search", "キーワードと意味の、両方で探す",
        .gather(gs("text-search", "chart-scatter"), g("search-check"))),
    TermPicture("reranking", "検索結果を、関係の深い順に並べ直す", .rank(g("star"))),
    TermPicture("vector-search", "意味の近さで、データを探す", .nearby),
    TermPicture("databricks", "データ分析とAIの統合プラットフォーム", .lakehouse(g("warehouse"))),
]

private let agents: [TermPicture] = [
    TermPicture(
        "langchain", "LLMアプリを作りやすくする枠組み",
        .flow(gs("message-square-text", "link", "wrench"), key: 1), captions: ["LLM", "つなぐ", "道具"]),
    TermPicture(
        "langgraph", "状態を持つAIエージェントの流れを組む枠組み",
        .stateFlow(gs("bot", "list-checks", "user", "circle-check"))),
    TermPicture(
        "mastra", "TypeScriptでAIアプリを作る枠組み", .flow(gs("code", "blocks", "bot"), key: 1),
        captions: ["コード", "組み立てる", "エージェント"]),
    TermPicture(
        "mcp", "AIと外部のデータや道具をつなぐ共通の決まり",
        .hub(g("plug"), gs("database", "mail", "calendar", "folder"))),
    TermPicture("context-window", "AIが答えるときに、一度に見られる範囲", .window),
    TermPicture(
        "tool-calling", "AIに、外部の機能を呼び出させる仕組み",
        .call(g("bot"), gs("calculator", "cloud-sun", "calendar"), key: 1)),
    TermPicture(
        "ai-agent", "自分で手順と道具を選び、仕事を進めるAI",
        .cycle(g("bot"), gs("search", "wrench", "circle-check"))),
    TermPicture(
        "prompt-engineering", "ほしい答えが出るよう、AIへの頼み方を整える",
        .flow(gs("message-square-text", "pencil-line", "gem"), key: 1), captions: ["頼む", "整える", "よい答え"]),
    TermPicture(
        "multi-agent", "複数のAIが分担し、1つの目標を達成する",
        .team(
            goal: g("target"), member: g("bot"), roles: gs("search", "pencil-line", "code", "circle-check"))),
    TermPicture("guardrails", "AIの出力を安全に保つための決まりと監視", .rails(g("bot"))),
]

private let design: [TermPicture] = [
    TermPicture(
        "ai-driven-and-spec-driven", "AIを中心に、仕様や対話をもとに開発する",
        .twoFlows(gs("users", "bot", "code"), gs("clipboard-list", "bot", "code"), keys: [1, 0])),
    TermPicture(
        "system-architecture-design", "システム全体の構成と方式を最初に決める",
        .stack(gs("server", "panel-top", "smartphone"))),
    TermPicture(
        "requirements-definition", "必要な機能や性能を、はっきりさせる作業",
        .flow(gs("message-circle", "list-checks", "file-check"), key: 1), captions: ["聞く", "整理する", "決める"]),
    TermPicture(
        "basic-and-detailed-design", "要件を実装につなぐ、2段階の設計",
        .blueprints),
    TermPicture(
        "poc", "作り始める前に、実現できるかを確かめる",
        .trial(gs("lightbulb", "test-tube", "rocket"), key: 1), captions: ["アイデア", "小さく試す", "作る"]),
    TermPicture(
        "non-functional-requirements", "機能のほかに、システムに求める性質",
        .cards(gs("gauge", "shield-check", "clock", "users"))),
    TermPicture(
        "mlops", "機械学習の開発と運用をつなぎ、確実に回す",
        .cycle(g("brain"), gs("database", "rocket", "activity"))),
]

private let materials: [TermPicture] = [
    TermPicture("digital-twin", "現実の双子を仮想空間に作って試す", .twin(g("factory"))),
    TermPicture(
        "plc-scada-mes", "工場の制御・監視・生産管理の3つの仕組み",
        .pyramid(gs("cpu", "monitor", "clipboard-list"))),
    TermPicture("visual-inspection", "製品の表面の傷や欠陥を見つける", .scan(g("package"))),
    TermPicture(
        "design-of-experiments", "効率よい実験を設計し、結果を正しく解析する", .plan(g("flask-conical"))),
    TermPicture(
        "informatics", "情報の管理や蓄積などを研究する学問",
        .flow(gs("database", "chart-scatter", "lightbulb"), key: 2), captions: ["集める", "調べる", "わかる"]),
    TermPicture(
        "materials-informatics", "情報科学で、材料開発の効率を上げる",
        .hub(g("atom"), gs("flask-conical", "chart-line", "database", "gem"))),
    TermPicture(
        "process-informatics", "データ科学で、材料の作り方を最適にする",
        .flow(gs("database", "thermometer", "gem"), key: 1), captions: ["データ", "作り方を決める", "材料"]),
    TermPicture(
        "smart-factory", "データでつなぎ、全体を最適にする工場",
        .hub(g("factory"), gs("wifi", "truck", "chart-line", "thermometer"))),
    TermPicture(
        "bayesian-optimization", "確率をもとに1つずつ試し、最もよい条件を探す", .nextTrial(g("flask-conical"))),
    TermPicture(
        "surrogate-model", "重い実験や計算をまねる、近似の数学モデル",
        .twoFlows(
            gs("flask-conical", "hourglass", "chart-line"), gs("flask-conical", "square-function", "chart-line"),
            keys: [-1, 1])),
    TermPicture("anomaly-sign-detection", "機械を見守り、故障の前ぶれを見つける", .signal(g("bell-ring"))),
    TermPicture(
        "predictive-maintenance", "故障の兆しを予測し、ちょうどよい時に直す",
        .repair(machine: g("cog"), tool: g("wrench"))),
]

private let robotics: [TermPicture] = [
    TermPicture(
        "vla-model", "見て、言葉を理解し、ロボットを動かすAI",
        .gather(gs("eye", "message-square-text"), g("hand"))),
    TermPicture(
        "ros", "ロボット用のソフトを動かすための土台", .hub(g("bot"), gs("camera", "hand", "map", "cog"))),
    TermPicture(
        "physical-ai", "現実の世界を理解し、自分で動くAI", .flow(gs("eye", "brain", "forklift"), key: 2),
        captions: ["見る", "考える", "動く"]),
    TermPicture("slam", "地図を作りながら、自分の位置も知る", .explore(g("bot"))),
    TermPicture(
        "reinforcement-learning", "試行錯誤で、報酬が増える行動を学ぶ",
        .cycle(g("trophy"), gs("bot", "gamepad-2", "rotate-ccw"))),
    TermPicture(
        "sim2real", "仮想空間で学んだ動きを、現実のロボットへ移す",
        .release(screen: g("monitor"), hero: g("bot"))),
    TermPicture("edge-ai", "手元の機器の中で、AIを動かす", .pair(g("camera"), g("brain"))),
]
