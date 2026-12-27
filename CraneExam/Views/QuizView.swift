import SwiftUI

enum QuizMode { case full, chapter, review }

struct QuizView: View {
    let exam: Exam
    var mode: QuizMode = .full
    var timeLimitEnabled = true
    var individualQuestionNumber: Int? = nil
    var individualReturnTitle = "問題一覧"
    var resume: QuizDraft? = nil
    var retryPractice: ([Question]) -> Void = { _ in }

    @EnvironmentObject var store: ExamStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var draft: QuizDraft?
    @State private var pending: [Int: Int] = [:]
    @State private var leaving = false
    @State private var showPause = false
    @State private var showNumbers = false
    @State private var confirmFinish = false
    @State private var index = 0
    @State private var selected: Int? = nil     // 0始まり
    @State private var answered = false
    @State private var submittedAnswers: [Int: Int] = [:]
    @State private var clock: MockExamClock?
    @State private var showTimeExpiredAlert = false
    @State private var elapsed = 0
    @State private var finished = false
    @State private var result: ExamResult? = nil
    @State private var selectedRef: TextRef?

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var q: Question { exam.questions[index] }
    private var count: Int { exam.questions.count }
    private var bookmarkID: String {
        mode == .chapter ? QuestionBookmarkID.practice(chapter: exam.round, question: q)
            : QuestionBookmarkID.mock(round: exam.round, question: q.no)
    }

    var body: some View {
        Group {
            if finished, let r = result {
                if mode == .chapter {
                    ChapterPracticeResultView(exam: exam, correct: r.correct,
                        mistakes: exam.questions.filter { submittedAnswers[$0.no] != $0.answer - 1 },
                        retry: retryPractice)
                } else {
                    ResultView(exam: exam, result: r)
                }
            } else {
                quiz
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { start() }
        .onReceive(timer) { date in updateClock(at: date) }
        .onChange(of: scenePhase) { phase in
            if phase == .active { updateClock() } else { checkpoint() }
        }
        .confirmationDialog("学習を中断しますか？", isPresented: $showPause, titleVisibility: .visible) {
            Button("保存して中断") { leave(discard: false) }
            Button("今回の進み具合を破棄", role: .destructive) { leave(discard: true) }
            Button("続ける", role: .cancel) {}
        } message: {
            if timeLimitEnabled {
                Text("「過去問」から再開できます。中断中も残り時間は減り、期限を過ぎると再開時に自動採点します。")
            } else if mode == .chapter {
                Text("「練習問題」から再開できます。進み具合を破棄しても、確定した練習履歴と日別の解答数は残ります。")
            } else {
                Text("「過去問」で同じ回を選ぶと再開できます。進み具合を破棄しても、確定した練習履歴と日別の解答数は残ります。")
            }
        }
        .alert("未回答が\(unanswered.count)問あります", isPresented: $confirmFinish) {
            Button("未回答を見直す") { if let first = unanswered.first { jump(to: first) } }
            Button("このまま採点", role: .destructive) { finish() }
            Button("戻る", role: .cancel) {}
        } message: { Text("未回答は不正解として採点します。") }
        .sheet(isPresented: $showNumbers) {
            QuizNumberList(exam: exam, index: index, answers: submittedAnswers, select: jump)
        }
        .alert("制限時間になりました", isPresented: $showTimeExpiredAlert) {
            Button("結果を確認", role: .cancel) { }
        } message: {
            Text("150分が経過したため終了しました。選択済みの解答を採点し、未回答は不正解として記録しました。")
        }
        .trackStudyCompletion(kind: .exam)
    }

    private var exitButton: some View {
        Button {
            if resumable { showPause = true } else { dismiss() }
        } label: {
            Label(resumable ? "中断" : individualReturnTitle, systemImage: "chevron.left")
                .font(.subheadline.bold()).frame(minHeight: 44)
        }.foregroundColor(Theme.muted)
    }

    private var timeLabel: some View {
        Label(timeLimitEnabled
              ? "残り \(timeString(max(0, CraneExamFormat.durationSeconds - elapsed)))"
              : "経過 \(timeString(elapsed))", systemImage: "clock")
            .monospacedDigit().font(.subheadline.bold())
            .foregroundColor(timeLimitEnabled && CraneExamFormat.durationSeconds - elapsed <= 300 ? Theme.warn : Theme.accent2)
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var quiz: some View {
        VStack(spacing: 0) {
            // 上部
            VStack(spacing: 3) {
                if !typeSize.isAccessibilitySize {
                    Text(mode == .chapter ? exam.practiceTitle : mode == .review ? exam.title : exam.paperTitle)
                        .font(.footnote.bold()).foregroundColor(Theme.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ViewThatFits(in: .horizontal) {
                    HStack { exitButton.fixedSize(); Spacer(); timeLabel.fixedSize() }
                    VStack(alignment: .leading) { exitButton; timeLabel }
                }
                ProgressView(value: Double(index + 1), total: Double(count)).tint(Theme.accent)
                if resumable && mode == .full {
                    Button { showNumbers = true } label: {
                        Label("問題一覧　\(index + 1) / \(count)　未回答 \(unanswered.count)問",
                              systemImage: "square.grid.3x3")
                            .font(.subheadline.bold()).foregroundColor(Theme.studyKey)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.card2, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 10)
            .background(Theme.bg)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 9))
                        layout {
                            Text(q.subject)
                                .font(.caption.bold())
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .background(Theme.raise).foregroundColor(Theme.accent2).clipShape(Capsule())
                            Text(individualQuestionNumber.map { "問題\($0)" } ?? "第\(index + 1)問 / \(count)")
                                .font(.footnote.bold()).foregroundColor(Theme.muted)
                            Spacer()
                            QuestionBookmarkButton(id: bookmarkID)
                        }

                        Text(q.text)
                            .font(.body.bold()).foregroundColor(Theme.fg)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(5)

                        if let fig = q.figImg, !fig.isEmpty {
                            FigureImageView(assetName: fig, thumbMaxHeight: 230)
                        } else if let fig = q.figure, !fig.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                Text(fig)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(Theme.muted)
                                    .padding(12)
                            }
                            .background(Theme.card2).clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        ForEach(q.choices.indices, id: \.self) { i in
                            choiceButton(i)
                        }

                        if answered && !timeLimitEnabled {
                            explanationBox.id("explanation")
                        }
                    }
                    .padding(16)
                }
                .id(q.no)
                .onChange(of: answered) { revealed in
                    if !timeLimitEnabled && revealed {
                        withAnimation { proxy.scrollTo("explanation", anchor: .top) }
                    }
                }
            }

            // 下部アクション
            HStack(spacing: 10) {
                if index > 0 {
                    Button { jump(to: index - 1) } label: {
                        Image(systemName: "chevron.left").frame(width: 52, height: 50)
                            .background(Theme.card).foregroundColor(Theme.muted)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                            .overlay(RoundedRectangle(cornerRadius: 13).stroke(Theme.line, lineWidth: 1))
                    }.accessibilityLabel("前の問題")
                }
                Button { primaryAction() } label: {
                    Text(primaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                        .font(.headline).foregroundColor(Color(hex: 0x241703))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Theme.gold).clipShape(RoundedRectangle(cornerRadius: 13))
                }
                .disabled(!timeLimitEnabled && selected == nil && !answered)
                .opacity((!timeLimitEnabled && selected == nil && !answered) ? 0.5 : 1)
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 10)
            .background(Theme.bg)
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(item: $selectedRef) { ref in
            TextbookRefSheet(ref: ref).environmentObject(store)
        }
    }

    private func choiceButton(_ i: Int) -> some View {
        let state = choiceState(i)
        return Button {
            updateClock()
            guard !finished else { return }
            guard !answered || timeLimitEnabled else { return }
            selected = i
            if timeLimitEnabled {
                submitCurrentAnswer()
            } else {
                pending[q.no] = i
            }
            checkpoint()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Text("\(i + 1)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .frame(width: 26, height: 26)
                    .background(state.numBg).foregroundColor(state.numFg)
                    .clipShape(Circle())
                ChoiceContent(question: q, index: i)
            }
            .padding(13)
            .background(state.bg)
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).stroke(state.border, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == i ? .isSelected : [])
    }

    private struct CState { var bg: Color; var border: Color; var numBg: Color; var numFg: Color }
    private func choiceState(_ i: Int) -> CState {
        let correctIdx = q.answer - 1
        if answered && !timeLimitEnabled {
            if i == correctIdx { return CState(bg: Theme.good.opacity(0.14), border: Theme.good, numBg: Theme.good, numFg: Color(hex: 0x06230F)) }
            if i == selected { return CState(bg: Theme.warn.opacity(0.14), border: Theme.warn, numBg: Theme.warn, numFg: Color(hex: 0x2A0B07)) }
            return CState(bg: Theme.card, border: Theme.line, numBg: Theme.raise, numFg: Theme.muted)
        }
        if i == selected { return CState(bg: Theme.selectedAnswer, border: Theme.accent, numBg: Theme.accent, numFg: Color(hex: 0x241703)) }
        return CState(bg: Theme.card, border: Theme.line, numBg: Theme.raise, numFg: Theme.muted)
    }

    private var explanationBox: some View {
        let ok = selected == q.answer - 1
        return VStack(alignment: .leading, spacing: 6) {
            if mode == .chapter {
                PracticeOutcomeBadge(correct: ok)
            } else {
                Text(ok ? "正解!" : "不正解")
                    .font(.subheadline.bold())
                    .foregroundColor(ok ? Theme.good : Theme.warn)
            }
            AnswerExplanation(question: q)
            if let fe = q.figImgExp, !fe.isEmpty {
                FigureImageView(assetName: fe, thumbMaxHeight: 230)
            }
            ForEach(q.textbookReferences) { ref in
                TextRefButton(ref: ref) { selectedRef = ref }.padding(.top, 2)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card2)
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Theme.line, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(alignment: .leading) { Rectangle().fill(Theme.accent).frame(width: 3) }
    }

    private var resumable: Bool { individualQuestionNumber == nil }

    private func start() {
        guard clock == nil else { return }
        let now = Date()
        if mode == .full && resumable {
            store.rememberStudy(StudyPlace(kind: .exam, title: exam.paperTitle, examRound: exam.round))
        }
        if resumable {
            let source = mode == .chapter ? store.practiceSources.first(where: { $0.round == exam.round }) : nil
            guard mode != .chapter || source != nil else { dismiss(); return }
            var session = resume ?? QuizDraft(exam: exam, chapterSource: source, limited: timeLimitEnabled, now: now)
            if resume == nil, mode == .full, !timeLimitEnabled, exam.publishedYM != nil,
               store.paperGroups.earlier.contains(where: { $0.round == exam.round }) {
                session.recordAsPractice = true
            }
            draft = session
            index = session.index
            submittedAnswers = session.answers
            pending = session.pending
            restoreAnswer()
            clock = session.clock(at: now)
        } else {
            clock = MockExamClock(limited: timeLimitEnabled, startedAt: now)
        }
        updateClock(at: now)
        checkpoint()
    }

    private func checkpoint() {
        guard !finished, !leaving, var saved = draft, let clock else { return }
        saved.index = index
        saved.answers = submittedAnswers
        saved.pending = pending
        saved.elapsed = clock.elapsedSeconds(at: Date())
        store.saveQuiz(saved, exam: exam)
    }

    private func leave(discard: Bool) {
        updateClock()
        guard !finished else { return }
        if discard, let id = draft?.id { store.clearQuiz(id) }
        else { checkpoint() }
        leaving = true
        dismiss()
    }

    private var unanswered: [Int] {
        exam.questions.indices.filter { submittedAnswers[exam.questions[$0].no] == nil }
    }

    private var primaryLabel: String {
        if individualQuestionNumber != nil {
            return answered ? "\(individualReturnTitle)に戻る" : "回答を確定"
        }
        if timeLimitEnabled {
            if index == count - 1 || unanswered.isEmpty { return "終了して採点" }
            return selected == nil ? "未回答で次へ" : "次の問題へ"
        }
        if !answered { return "解答する" }
        if unanswered.isEmpty { return "結果を見る" }
        if index == count - 1 { return "未回答の問題へ" }
        return "次の問題へ"
    }

    private func primaryAction() {
        updateClock()
        guard !finished else { return }
        if !timeLimitEnabled && !answered {
            submitCurrentAnswer()
            checkpoint()
        } else if individualQuestionNumber != nil {
            dismiss()
        } else if unanswered.isEmpty {
            finish()
        } else if index < count - 1 {
            jump(to: index + 1)
        } else if let first = unanswered.first {
            if timeLimitEnabled { confirmFinish = true } else { jump(to: first) }
        } else {
            finish()
        }
    }

    private func submitCurrentAnswer() {
        guard let sel = selected else { return }
        let first = submittedAnswers[q.no] == nil
        pending[q.no] = nil
        submittedAnswers[q.no] = sel
        answered = true
        if first && mode != .review {
            store.recordAnswers(1)
            if mode == .chapter {
                store.recordPracticeAnswer(chapter: q.practicePaper?.chapter ?? exam.round,
                                           question: q.no, correct: sel == q.answer - 1)
            } else if draft?.recordAsPractice == true,
                      let chapter = PracticeLibrary.chapter(for: q) {
                store.recordPracticeAnswer(chapter: chapter, question: q.no, correct: sel == q.answer - 1)
            }
        }
    }

    private func restoreAnswer() {
        selected = submittedAnswers[q.no] ?? pending[q.no]
        answered = submittedAnswers[q.no] != nil
    }

    private func jump(to destination: Int) {
        showNumbers = false
        updateClock()
        guard !finished, exam.questions.indices.contains(destination) else { return }
        index = destination
        restoreAnswer()
        checkpoint()
    }

    private func updateClock(at date: Date = Date()) {
        guard !finished, !leaving, let clock else { return }
        elapsed = clock.elapsedSeconds(at: date)
        if clock.hasExpired(at: date) { finish(timedOut: true) }
    }

    private func finish(timedOut: Bool = false) {
        guard !finished, !leaving, resumable else { return }
        let now = Date()
        let expired = timedOut || clock?.hasExpired(at: now) == true
        elapsed = clock?.elapsedSeconds(at: now) ?? elapsed
        finished = true
        showNumbers = false
        confirmFinish = false
        showPause = false
        if mode == .full, var session = draft {
            session.answers = submittedAnswers
            let (record, wrongs) = session.result(for: exam, at: now, seconds: elapsed)
            store.saveResult(record, wrongRefs: wrongs)
            result = record
        } else {
            result = MockExamScore(exam: exam, answers: submittedAnswers, elapsed: elapsed).result
        }
        if let id = draft?.id { store.clearQuiz(id) }
        selectedRef = nil
        showTimeExpiredAlert = expired
    }

    private func timeString(_ s: Int) -> String {
        String(format: "%02d:%02d", s / 60, s % 60)
    }
}
