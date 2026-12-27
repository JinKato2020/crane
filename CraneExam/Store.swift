import SwiftUI

/// 問題データの読み込みと学習状態（結果・ブックマーク・弱点）の保存
final class ExamStore: ObservableObject {
    /// この起動中に学習画面を見終えた時だけ更新する。起動だけでは依頼しない。
    @Published private(set) var feedbackOpportunityAt: Date? = nil

    @Published private(set) var studyActivity = StudyActivityLog()
    @Published private(set) var lastStudyPlace: StudyPlace?
    @Published private(set) var homeHeroes = HomeHeroCatalog.fallbackCatalog
    private(set) var activeStudyScreens = Set<UUID>()
    private(set) var studyInteractionRevision = 0

    func beginStudyScreen(_ id: UUID) {
        activeStudyScreens.insert(id)
        studyInteractionRevision += 1
    }

    func endStudyScreen(_ id: UUID) { activeStudyScreens.remove(id) }
    func cancelPendingReview() { studyInteractionRevision += 1 }

    func rememberStudy(_ place: StudyPlace) {
        guard lastStudyPlace != place else { return }
        lastStudyPlace = place
        UserDefaults.standard.set(try? JSONEncoder().encode(place), forKey: "cr_last_study_place")
    }

    func recordStudyCompletion(kind: StudyKind, at date: Date = Date()) {
        studyActivity.record(kind, at: date)
        UserDefaults.standard.set(try? JSONEncoder().encode(studyActivity), forKey: "cr_study_activity")
        feedbackOpportunityAt = date
    }
    @Published private(set) var paperGroups = PastPaperGroups([])
    private(set) var studyPreview = StudyPreview(groups: PastPaperGroups([]), originals: [])
    var exams: [Exam] { paperGroups.recent + paperGroups.earlier }
    // 過去の受験成績・誤答・ブックマークの参照に使う。
    private let retiredExams = ExamStore.archivedExams("retired_exams")
    private let legacyExams = ExamStore.archivedExams("legacy_exams")
    private static func archivedExams(_ name: String) -> [Exam] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let exams = try? JSONDecoder().decode([Exam].self, from: data) else { return [] }
        return exams
    }
    @Published private(set) var practiceLibrary = PracticeLibrary(originals: [], earlier: [])
    var practiceChapters: [Exam] { practiceLibrary.chapters }
    var practiceSources: [Exam] { practiceChapters + practiceLibrary.papers }
    @Published private(set) var practiceProgress = ChapterPracticeProgress()
    @Published private(set) var announcements: [Announcement] = []
    @Published private(set) var readAnnouncementIDs: Set<String> = []
    @Published private(set) var textbook: Textbook? = nil
    @Published private(set) var isSyncingContent = false
    @Published private(set) var contentSyncMessage = "起動時に更新を確認します"
    @Published private(set) var contentSyncCompleted = 0
    @Published private(set) var contentSyncTotal = 0
    @Published private(set) var contentRevision = 0
    #if TESTFLIGHT_OTA
    @Published private(set) var internalSource = TestFlightOTA.current
    #endif
    private var lastContentSyncAt: Date?
    /// 図アセット名 → ラベル/凡例/キャプション(教材imgブロックから集約)
    private(set) var figureInfo: [String: TBFigureInfo] = [:]
    @Published private(set) var savedQuizzes: [SavedQuiz] = []
    @Published private(set) var results: [ExamResult] = []
    @Published private(set) var bookmarks: Set<String> = []
    @Published private(set) var wrongs: [WrongRef] = []
    @Published private(set) var favTerms: Set<String> = []   // お気に入り用語(TBTerm.id=用語名で保持)
    /// 学習の継続カード用: 日別の解答数。キー="yyyy-MM-dd" → その日に解いた問題数
    @Published private(set) var dailyAnswers: [String: Int] = [:]

    private let kResults = "cr_results"
    private let kBookmarks = "cr_bookmarks"
    private let kWrongs = "cr_wrongs"
    private let kFavTerms = "cr_fav_terms"
    private let kDaily = "cr_daily_answers"
    private let kPractice = "cr_chapter_practice_progress"
    private let kReadAnnouncements = "cr_read_announcement_ids"

    init() {
        loadExams()
        loadPracticeChapters()
        loadTextbook()
        loadHomeHeroes()
        loadAnnouncements()
        load()
        includeArchivedResults()
        restoreQuizzes()
        // OTA: 裏で棚(R2)の最新コンテンツを取り込み、更新があれば同じ起動中に反映する。
        // 通信断などで失敗しても内蔵データで動く(壊れない)。反映は次回起動 or ここでの再読込。
        Task { [weak self] in
            await self?.syncContent()
        }
    }

    @MainActor
    func syncContent(manual: Bool = false, preview: Bool? = nil) async {
        guard !isSyncingContent else { return }
        if !manual, let lastContentSyncAt, Date().timeIntervalSince(lastContentSyncAt) < 60 { return }
        isSyncingContent = true
        contentSyncCompleted = 0
        contentSyncTotal = 0
        contentSyncMessage = "更新を確認しています…"
        defer { isSyncingContent = false }
        let progress: @MainActor (Int, Int) -> Void = { [weak self] completed, total in
            self?.contentSyncCompleted = completed
            self?.contentSyncTotal = total
            if total > 0 { self?.contentSyncMessage = "教材・画像を取得中 \(completed) / \(total)" }
        }
        #if TESTFLIGHT_OTA
        let channel = preview.map { $0 ? TestFlightOTA.Channel.preview : .live } ?? internalSource.channel
        contentSyncMessage = "\(channel.title)を確認しています…"
        let result = await TestFlightOTA.sync(channel, onProgress: progress)
        internalSource = TestFlightOTA.current
        #else
        let result = await ContentOTA.sync(onProgress: progress)
        #endif
        if result.updated > 0 {
            loadExams()
            loadPracticeChapters()
            loadTextbook()
            loadHomeHeroes()
            loadAnnouncements()
            includeArchivedResults()
            restoreQuizzes()
            contentRevision += 1
        }
        if let message = result.message {
            contentSyncMessage = message
        } else {
            lastContentSyncAt = Date()
            contentSyncMessage = result.updated > 0 ? "教材・画像を更新しました" : "最新の教材・画像です"
        }
    }

    private func loadTextbook() {
        guard let data = ContentOTA.contentData(key: "content/textbook.json", bundledResource: "textbook"),
              let decoded = try? JSONDecoder().decode(Textbook.self, from: data) else {
            textbook = nil; return
        }
        textbook = decoded
        buildFigureInfo()
    }

    private func loadHomeHeroes() {
        if let data = ContentOTA.contentData(key: "content/home_heroes.json", bundledResource: "home_heroes"),
           let catalog = HomeHeroCatalog.decode(data),
           catalog.heroes.allSatisfy({ ContentOTA.imagePath(name: $0.imageName) != nil }) {
            homeHeroes = catalog
        } else if let url = Bundle.main.url(forResource: "home_heroes", withExtension: "json"),
                  let data = try? Data(contentsOf: url), let catalog = HomeHeroCatalog.decode(data) {
            homeHeroes = catalog
        } else { homeHeroes = .fallbackCatalog }
    }

    private func loadAnnouncements() {
        guard let data = ContentOTA.contentData(key: AnnouncementCatalog.key, bundledResource: AnnouncementCatalog.resource),
              let catalog = AnnouncementCatalog.decode(data) else { return }
        announcements = catalog.announcements.sorted {
            if $0.publishedAt != $1.publishedAt { return $0.publishedAt > $1.publishedAt }
            return $0.id > $1.id
        }
    }

    func markAnnouncementRead(_ id: String) {
        guard !readAnnouncementIDs.contains(id) else { return }
        readAnnouncementIDs.insert(id)
        UserDefaults.standard.set(readAnnouncementIDs.sorted(), forKey: kReadAnnouncements)
    }

    /// 教材の全imgブロックを走査し、アセット名→ラベル/凡例/キャプションの表を作る
    private func buildFigureInfo() {
        var map: [String: TBFigureInfo] = [:]
        for ch in textbook?.chapters ?? [] {
            for sec in ch.sections {
                for b in sec.blocks where b.type == "img" {
                    guard let a = b.asset, map[a] == nil else { continue }
                    map[a] = TBFigureInfo(labels: b.labels ?? [], legend: b.legend ?? [], caption: b.caption)
                }
            }
        }
        figureInfo = map
    }

    private func loadExams() {
        if let data = ContentOTA.contentData(key: "content/exams.json", bundledResource: "exams"),
           let decoded = PastPaperGroups.decode(data), decoded.recent.first?.publishedYM != nil {
            paperGroups = decoded
            return
        }
        // 古い模試のキャッシュで同梱の過去問を置き換えない。
        guard let url = Bundle.main.url(forResource: "exams", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let bundled = PastPaperGroups.decode(data) else { return }
        paperGroups = bundled
    }

    private func loadPracticeChapters() {
        let originals: [Exam] = ChapterPracticeBank.chapterNumbers.compactMap { chapter in
            let name = ChapterPracticeBank.resource(chapter)
            if let data = ContentOTA.contentData(key: "content/\(name).json", bundledResource: name),
               let bank = ChapterPracticeBank.decode(data, chapter: chapter) { return bank }
            guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
                  let bundled = try? Data(contentsOf: url) else { return nil }
            return ChapterPracticeBank.decode(bundled, chapter: chapter)
        }
        studyPreview = StudyPreview(groups: paperGroups, originals: originals)
        practiceLibrary = PracticeLibrary(originals: originals, earlier: paperGroups.earlier)
    }

    private func includeArchivedResults() {
        var history = practiceProgress
        for paper in practiceLibrary.papers {
            guard let source = paper.questions.first?.practicePaper else { continue }
            let records = results.filter { $0.round == source.round && $0.recordedInPractice != true && $0.responses != nil }
            guard !records.isEmpty else { continue }
            let signature = QuizDraft.signature(of: paper)
            for record in records where record.paperSignature == signature {
                history.includeHistory(from: record, paper: paper)
            }
        }
        practiceProgress = history
    }

    func recordPracticeAnswer(chapter: Int, question: Int, correct: Bool) {
        practiceProgress.record(chapter: chapter, question: question, correct: correct)
        UserDefaults.standard.set(try? JSONEncoder().encode(practiceProgress), forKey: kPractice)
    }

    private func load() {
        let d = UserDefaults.standard
        readAnnouncementIDs = Set(d.stringArray(forKey: kReadAnnouncements) ?? [])
        if let data = d.data(forKey: kPractice),
           let saved = try? JSONDecoder().decode(ChapterPracticeProgress.self, from: data) { practiceProgress = saved }
        if let data = d.data(forKey: "cr_study_activity"),
           let value = try? JSONDecoder().decode(StudyActivityLog.self, from: data) { studyActivity = value }
        if let data = d.data(forKey: "cr_last_study_place"),
           let value = try? JSONDecoder().decode(StudyPlace.self, from: data) { lastStudyPlace = value }
        if let r = d.data(forKey: kResults),
           let v = try? JSONDecoder().decode([ExamResult].self, from: r) { results = v }
        if let b = d.stringArray(forKey: kBookmarks) { bookmarks = Set(b) }
        if let w = d.data(forKey: kWrongs),
           let v = try? JSONDecoder().decode([WrongRef].self, from: w) { wrongs = v }
        if let f = d.stringArray(forKey: kFavTerms) { favTerms = Set(f) }
        if let m = d.dictionary(forKey: kDaily) as? [String: Int] { dailyAnswers = m }
    }

    private func save() {
        let d = UserDefaults.standard
        d.set(try? JSONEncoder().encode(results), forKey: kResults)
        d.set(Array(bookmarks), forKey: kBookmarks)
        d.set(try? JSONEncoder().encode(wrongs), forKey: kWrongs)
        d.set(Array(favTerms), forKey: kFavTerms)
        d.set(dailyAnswers, forKey: kDaily)
    }

    func exam(_ round: Int) -> Exam? {
        exams.first { $0.round == round } ?? retiredExams.first { $0.round == round }
    }

    func paperLabel(round: Int, question: Question) -> String {
        if legacyExams.first(where: { $0.round == round })?.questions.contains(where: { $0.no == question.no }) == true {
            return "旧模試 第\(round)回"
        }
        return exam(round)?.publicationLabel ?? "第\(round)回"
    }

    var retiredExamsWithResults: [Exam] {
        let completed = Set(results.map(\.round))
        return retiredExams.filter { completed.contains($0.round) }
    }

    func latestResult(round: Int) -> ExamResult? {
        results.filter { $0.round == round }.max { $0.date < $1.date }
    }

    func saveResult(_ r: ExamResult, wrongRefs: [WrongRef]) {
        if let id = r.attemptID, results.contains(where: { $0.attemptID == id }) { return }
        results.append(r)
        if r.recordedInPractice != true,
           let paper = practiceLibrary.papers.first(where: { $0.questions.first?.practicePaper?.round == r.round }),
           r.paperSignature == QuizDraft.signature(of: paper) {
            practiceProgress.includeHistory(from: r, paper: paper)
        }
        for w in wrongRefs where !wrongs.contains(w) { wrongs.append(w) }
        save()
    }

    // MARK: - 学習の継続（日別の解答数）
    private func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
    /// 今日の解答数に n を加算（模試で問題に答えるたびに呼ぶ）。
    func recordAnswers(_ n: Int) {
        guard n > 0 else { return }
        dailyAnswers[dayKey(Date()), default: 0] += n
        UserDefaults.standard.set(dailyAnswers, forKey: kDaily)
    }
    /// 直近 days 日（今日を含む）の (日付, 解答数)。古い順。
    func recentDaily(_ days: Int) -> [(date: Date, count: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<days).reversed().map { off in
            let d = cal.date(byAdding: .day, value: -off, to: today) ?? today
            return (date: d, count: dailyAnswers[dayKey(d)] ?? 0)
        }
    }
    /// 今日からさかのぼって連続して学習した日数。
    var studyStreak: Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: Date())
        var streak = 0
        while (dailyAnswers[dayKey(day)] ?? 0) > 0 {
            streak += 1
            day = cal.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return streak
    }

    func toggleBookmark(_ id: String) {
        if bookmarks.contains(id) { bookmarks.remove(id) } else { bookmarks.insert(id) }
        save()
    }
    func isBookmarked(_ id: String) -> Bool { bookmarks.contains(id) }

    // お気に入り用語（用語集のハート）
    func toggleFavTerm(_ id: String) {
        if favTerms.contains(id) { favTerms.remove(id) } else { favTerms.insert(id) }
        save()
    }
    func isFavTerm(_ id: String) -> Bool { favTerms.contains(id) }

    /// 無料で読める用語IDの集合（＝各章それぞれの先頭10語）。Pro判定は呼び出し側で併用する。
    var freeGlossaryTermIDs: Set<String> {
        var ids: Set<String> = []
        for ch in textbook?.chapters ?? [] {
            ids.formUnion((ch.glossary ?? []).prefix(10).map { $0.id })
        }
        return ids
    }

    /// お気に入り登録された用語を、章の並び順で返す（同名用語は最初の1件）。
    func favoriteTerms() -> [(chapter: TBChapter, term: TBTerm)] {
        var seen: Set<String> = []
        var out: [(chapter: TBChapter, term: TBTerm)] = []
        for ch in textbook?.chapters ?? [] {
            for t in ch.glossary ?? [] where favTerms.contains(t.id) && !seen.contains(t.id) {
                seen.insert(t.id); out.append((chapter: ch, term: t))
            }
        }
        return out
    }

    func removeWrong(_ w: WrongRef) { wrongs.removeAll { $0 == w }; save() }

    var recentPaperRounds: Set<Int> { Set(paperGroups.recent.map(\.round)) }
    var recentPapersTaken: Int { Set(results.map(\.round)).intersection(recentPaperRounds).count }

    /// ホームの分野別正答率。模試の採点と章別練習の確定回答を合算する。
    func learningAccuracy(through date: Date? = nil) -> [(name: String, pct: Int?)]? {
        let cutoff = date.flatMap {
            Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: $0))
        }
        let completedMocks = results.filter { result in cutoff.map { result.date < $0 } ?? true }
        let practiceCounts = practiceProgress.answerCounts(through: date)
        return LearningAccuracy.series(mocks: completedMocks, practiceByChapter: practiceCounts)
    }

    func bookmarkedQuestions(excluding practiceKeys: Set<String> = []) -> [(Exam, Question)] {
        var out: [(Exam, Question)] = []
        let mockKeys = bookmarks.subtracting(practiceKeys)
        for e in exams + retiredExams + legacyExams {
            for q in e.questions where mockKeys.contains(QuestionBookmarkID.mock(round: e.round, question: q.no)) {
                out.append((e, q))
            }
        }
        return out
    }

    func question(_ w: WrongRef) -> Question? {
        exam(w.round)?.questions.first { $0.no == w.no }
            ?? legacyExams.first { $0.round == w.round }?.questions.first { $0.no == w.no }
    }
}

extension ExamStore {
    func savedQuiz(round: Int, chapter: Bool, filter: PracticeFilter? = nil) -> SavedQuiz? {
        savedQuizzes.first {
            $0.draft.round == round && $0.draft.chapter == chapter &&
                (filter == nil || $0.exam.practiceFilter == filter)
        }
    }

    func restoreQuizzes() {
        guard let data = UserDefaults.standard.data(forKey: "cr_quiz_drafts_v1"),
              let drafts = try? JSONDecoder().decode([QuizDraft].self, from: data) else { return }
        savedQuizzes = drafts.compactMap { draft in
            let sources = draft.chapter ? practiceSources : exams
            guard !results.contains(where: { $0.attemptID == draft.id }),
                  let source = sources.first(where: { $0.round == draft.round }),
                  let exam = draft.restore(from: source) else { return nil }
            return SavedQuiz(draft: draft, exam: exam)
        }
    }

    func saveQuiz(_ draft: QuizDraft, exam: Exam) {
        let filter = draft.chapter ? exam.practiceFilter : nil
        savedQuizzes.removeAll {
            $0.id == draft.id || ($0.draft.chapter == draft.chapter && $0.draft.round == draft.round &&
                (!draft.chapter || $0.exam.practiceFilter == filter))
        }
        savedQuizzes.insert(SavedQuiz(draft: draft, exam: exam), at: 0)
        persistQuizzes()
    }

    func clearQuiz(_ id: UUID) {
        savedQuizzes.removeAll { $0.id == id }
        persistQuizzes()
    }

    private func persistQuizzes() {
        if let data = try? JSONEncoder().encode(savedQuizzes.map(\.draft)) {
            UserDefaults.standard.set(data, forKey: "cr_quiz_drafts_v1")
        }
    }
}
