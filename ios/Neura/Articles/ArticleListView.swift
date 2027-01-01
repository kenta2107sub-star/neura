import NeuraCore
import SwiftUI

/// 「記事」タブだけから開く画面。
enum ArticlesRoute: Hashable {
    case search
}

/// 「記事」タブ。日ごとに、表紙の1本とほかの記事を並べる。
@MainActor
struct ArticleListView: View {
    @Environment(AppModel.self) private var model
    @State private var screens = ScreenPath()

    var body: some View {
        NavigationStack(path: $screens.path) {
            IssueList()
                .refreshable { await model.refresh(force: true) }
                .contentTint()
                // 開いた先の画面の、戻るボタンの名前になる
                .navigationTitle("記事")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // 上には日付を出すので、題名は見せない
                    ToolbarItem(placement: .principal) {
                        Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink(value: ArticlesRoute.search) {
                            Label("記事を検索", systemImage: "magnifyingglass").fontWeight(.semibold)
                        }
                        .tint(.white)
                        .accessibilityIdentifier("article-search")
                    }
                }
                .articleNight()
                .appDestinations()
                .navigationDestination(for: ArticlesRoute.self) { route in
                    switch route {
                    case .search: ArticleSearchView()
                    }
                }
        }
        .tint(screens.backTint)
        .environment(screens)
    }
}

@MainActor
private struct IssueList: View {
    @Environment(AppModel.self) private var model
    /// 上のバーの後ろに、下の記事が入り始めたか。
    @State private var isScrolled = false

    private static let space = "issues"

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.library.issues) { issue in
                        if issue.id == model.library.issues.first?.id {
                            LatestIssueView(issue: issue, topInset: geometry.safeAreaInsets.top)
                        } else {
                            PastIssueView(issue: issue)
                        }
                    }
                }
                .padding(.bottom, 28)
                .background {
                    GeometryReader { content in
                        let top = content.frame(in: .named(Self.space)).minY
                        Color.clear.onChange(of: top < -24, initial: true) { _, scrolled in isScrolled = scrolled }
                    }
                }
            }
            .coordinateSpace(.named(Self.space))
            // 一番上では、表紙の側で暗くする。ここで暗くすると、日付も沈む
            .topShade(isShown: isScrolled)
            .overlay { if model.library.articles.isEmpty { NoContentView() } }
        }
    }
}

/// 最新の日。表紙を、上のバーの後ろまで広げる。
@MainActor
private struct LatestIssueView: View {
    let issue: ArticleIssue
    let topInset: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            CoverStory(article: issue.cover, style: .latest(topInset: topInset))
                .overlay(alignment: .topLeading) {
                    // 上のバーのボタンと同じ高さに置く
                    IssueHeader(issue: issue).padding(.leading, 20).padding(.trailing, 70).offset(y: -40)
                }
            UpdateFailureNotice().padding(EdgeInsets(top: 12, leading: 20, bottom: 4, trailing: 20))
            OtherStories(articles: issue.others).padding(.top, 14)
        }
    }
}

@MainActor
private struct PastIssueView: View {
    let issue: ArticleIssue

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            IssueHeader(issue: issue).padding(.horizontal, 20)
            CoverStory(article: issue.cover, style: .past).padding(.horizontal, 20)
            OtherStories(articles: issue.others)
        }
        .padding(.top, 36)
    }
}

/// 「12月23日 水曜の4本」。
@MainActor
private struct IssueHeader: View {
    let issue: ArticleIssue
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(issue.day.dateText(today: model.todayJST)).font(.title2.weight(.heavy))
            Text(issue.countText).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.8))
            // 引き下げたときの印は、絵に隠れて見えない
            if model.isUpdating, issue.id == model.library.issues.first?.id {
                ProgressView().controlSize(.small).tint(.white)
            }
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
