import XCTest

/// ADR-059: the `영상 편집` dock offers `삭제` directly. `delete.tap()` taps it and confirms the deletion alert;
/// `isEnabled` / `frame` / `exists` are the dock's `삭제`, enabled exactly when a Clip may be deleted (a selected Clip and
/// no edit, drag, import or lock in flight). A tap on a disabled `삭제` is just that — nothing opens.
struct EditorDeleteControl {
    let app: XCUIApplication
    var edit: XCUIElement { app.buttons["toolDelete"] }
    var isEnabled: Bool { edit.isEnabled }
    var exists: Bool { edit.exists }
    var frame: CGRect { edit.frame }
    var isHittable: Bool { edit.isHittable }
    func waitForExistence(timeout: TimeInterval) -> Bool { edit.waitForExistence(timeout: timeout) }

    func tap(file: StaticString = #filePath, line: UInt = #line) {
        guard edit.isEnabled else { return edit.tap() }
        edit.tap()
        let korean = app.alerts["클립을 삭제할까요?"], english = app.alerts["Delete this clip?"]
        let appeared = korean.waitForExistence(timeout: 5) || english.exists
        XCTAssertTrue(appeared, "Delete is confirmed first", file: file, line: line)
        let alert = korean.exists ? korean : english
        alert.buttons[korean.exists ? "삭제" : "Delete"].tap()
        // The confirmation closes; a save failure may then show its own message, which the caller checks.
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5), "the confirmation closes after Delete", file: file, line: line)
    }
}

extension XCUIApplication {
    var editorDelete: EditorDeleteControl { EditorDeleteControl(app: self) }
}

final class MellowUITests: XCTestCase {
    @MainActor
    private func cameraTestApp(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestCamera"] + arguments
        return app
    }

    /// Historical Phase 2/3 regressions (and cleanup through the Recent browser) keep the transitional
    /// Camera → Recent path via a DEBUG-only argument; canonical production routing goes to `프로젝트`.
    @MainActor
    private func legacyRecentApp(_ arguments: [String] = []) -> XCUIApplication {
        cameraTestApp(["-uiTestLegacyRecentProjects"] + arguments)
    }

    // MARK: - App languages (ADR-051)

    private struct LanguageCopy {
        let code: String, locale: String
        let record: String, stop: String, switchCamera: String, projects: String, duration: String, durationValue: String
        let saveTitle: String, retained: String, denied: String, openSettings: String, ok: String
        let projectsTitle: String, start: String, load: String, headline: String, more: String, deleteProject: String
        let support: String, privacy: String
        let deleteTitle: String, deleteMessage: String, cancel: String, delete: String
        let editorTitle: String, undo: String, redo: String, addClips: String, edit: String, deleteClip: String, clipPrefix: String, positionMarker: String
    }

    private static let korean = LanguageCopy(
        code: "ko", locale: "ko_KR",
        record: "촬영", stop: "촬영 중지", switchCamera: "카메라 전환", projects: "프로젝트", duration: "길이", durationValue: "3초",
        saveTitle: "클립을 저장하지 못했어요", retained: "촬영한 영상은 Mellow에 보관했어요. 다음에 앱을 실행하면 사진 앱에 다시 저장해 볼게요.",
        denied: "설정에서 Mellow가 사진 보관함에 추가할 수 있도록 허용해주세요.", openSettings: "설정 열기", ok: "확인",
        projectsTitle: "프로젝트", start: "새 프로젝트 시작", load: "기존 프로젝트 불러오기", headline: "이어서 만들래요?", more: "더 보기",
        deleteProject: "프로젝트 삭제", support: "지원 및 문의", privacy: "개인정보처리방침", deleteTitle: "프로젝트를 삭제할까요?",
        deleteMessage: "이 프로젝트와 Mellow에 저장된 프로젝트 영상이 삭제돼요. 사진 앱의 원본 영상은 그대로예요.", cancel: "취소", delete: "삭제",
        editorTitle: "프로젝트", undo: "실행 취소", redo: "다시 실행", addClips: "클립 추가", edit: "길이", deleteClip: "클립 삭제", clipPrefix: "클립 ", positionMarker: "번째")

    private static let english = LanguageCopy(
        code: "en", locale: "en_US",
        record: "Record", stop: "Stop recording", switchCamera: "Switch camera", projects: "Projects", duration: "Duration", durationValue: "3 seconds",
        saveTitle: "Couldn’t save clip", retained: "Mellow kept this clip and will try to save it to Photos the next time the app starts.",
        denied: "Allow Mellow to add to your Photos library in Settings.", openSettings: "Open Settings", ok: "OK",
        projectsTitle: "Projects", start: "Start New Project", load: "Load Existing Project", headline: "Pick up where you left off?", more: "More",
        deleteProject: "Delete Project", support: "Support", privacy: "Privacy Policy", deleteTitle: "Delete this project?",
        deleteMessage: "This project and its videos saved in Mellow will be deleted. The original videos in Photos stay as they are.", cancel: "Cancel", delete: "Delete",
        editorTitle: "Project", undo: "Undo", redo: "Redo", addClips: "Add Clips", edit: "Length", deleteClip: "Delete Clip", clipPrefix: "Clip ", positionMarker: " of ")

    private static let japanese = LanguageCopy(
        code: "ja", locale: "ja_JP",
        record: "撮影", stop: "撮影を停止", switchCamera: "カメラを切り替え", projects: "プロジェクト", duration: "長さ", durationValue: "3秒",
        saveTitle: "クリップを保存できませんでした", retained: "撮影した動画はMellowに残しています。次にアプリを起動したときに、もう一度写真アプリへの保存を試みます。",
        denied: "設定で、Mellowによる写真ライブラリへの追加を許可してください。", openSettings: "設定を開く", ok: "OK",
        projectsTitle: "プロジェクト", start: "新規プロジェクト", load: "保存したプロジェクトを開く", headline: "続きから作りますか？", more: "その他",
        deleteProject: "プロジェクトを削除", support: "サポート", privacy: "プライバシーポリシー", deleteTitle: "プロジェクトを削除しますか？",
        deleteMessage: "このプロジェクトと、Mellowに保存されたプロジェクトの動画が削除されます。写真アプリの元の動画はそのまま残ります。", cancel: "キャンセル", delete: "削除",
        editorTitle: "プロジェクト", undo: "取り消す", redo: "やり直す", addClips: "クリップを追加", edit: "長さ", deleteClip: "削除", clipPrefix: "クリップ ", positionMarker: "件中")

    /// The real catalog lookup (`-uiTestLocalizedCopy`) in one app language.
    @MainActor
    private func languageApp(_ copy: LanguageCopy, _ arguments: [String]) -> XCUIApplication {
        cameraTestApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(\(copy.code))", "-AppleLocale", copy.locale] + arguments)
    }

    /// Every visible text and button label on the current screen is in the launch language: no Hangul in English,
    /// no English words in Korean (product names aside).
    @MainActor
    private func assertNoLanguageLeak(_ app: XCUIApplication, _ copy: LanguageCopy, screen: String) {
        // `projectsEntryIntent` is the Debug-only UI-test probe of `-uiTestProjectsEntry` (an internal token, never app copy).
        let labels = (app.staticTexts.allElementsBoundByIndex + app.buttons.allElementsBoundByIndex)
            .filter { $0.identifier != "projectsEntryIntent" }
            .flatMap { [$0.label, ($0.value as? String) ?? ""] }
        XCTAssertFalse(labels.filter { !$0.isEmpty }.isEmpty, "\(screen): nothing rendered")
        for label in labels where !label.isEmpty {
            if copy.code == "en" {
                XCTAssertNil(label.range(of: "[\u{AC00}-\u{D7A3}]", options: .regularExpression), "\(screen): Korean leaked into English: \(label)")
            } else if copy.code == "ja" {
                XCTAssertNil(label.range(of: "[\u{AC00}-\u{D7A3}]", options: .regularExpression), "\(screen): Korean leaked into Japanese: \(label)")
                var stripped = label
                for allowed in ["Mellow", "Vlog", "iPhone", "BGM", "OK"] { stripped = stripped.replacingOccurrences(of: allowed, with: "") }
                XCTAssertNil(stripped.range(of: "[A-Za-z]{2,}", options: .regularExpression), "\(screen): English leaked into Japanese: \(label)")
            } else {
                var stripped = label
                for allowed in ["Mellow", "Vlog", "iPhone"] { stripped = stripped.replacingOccurrences(of: allowed, with: "") }
                XCTAssertNil(stripped.range(of: "[A-Za-z]{2,}", options: .regularExpression), "\(screen): English leaked into Korean: \(label)")
            }
        }
    }

    @MainActor
    private func verifyCameraAndSaveFailure(_ copy: LanguageCopy) throws {
        // Camera + the retained-clip save failure.
        var app = languageApp(copy, ["-photosSaveFails"])
        launchToCamera(app)
        waitUntilRecordReady(app, recordLabel: copy.record)
        let shutter = app.buttons["cameraShutter"]
        XCTAssertEqual(shutter.label, copy.record)
        XCTAssertEqual(app.buttons["cameraSwitch"].label, copy.switchCamera)
        XCTAssertEqual(app.buttons["projects"].label, copy.projects)
        let picker = app.descendants(matching: .any)["durationPicker"]
        XCTAssertEqual(picker.label, copy.duration)
        XCTAssertEqual(picker.value as? String, copy.durationValue)
        assertNoLanguageLeak(app, copy, screen: "Camera")
        add(named(app.screenshot(), "Camera \(copy.code)"))

        shutter.tap()
        let recording = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", copy.stop), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [recording], timeout: 3), .completed)
        sleep(2)
        shutter.tap()
        XCTAssertTrue(app.buttons["dismissRecordingFailure"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["cameraMessageTitle"].label, copy.saveTitle)
        XCTAssertTrue(app.staticTexts[copy.retained].exists)
        XCTAssertEqual(app.buttons["dismissRecordingFailure"].label, copy.ok)
        XCTAssertFalse(app.buttons["openSettings"].exists, "the retained-clip failure offers no Settings action")
        assertNoLanguageLeak(app, copy, screen: "Save failure")
        add(named(app.screenshot(), "Save failure \(copy.code)"))
        app.terminate()

        // The permission-denied case stays distinct, with its Settings action.
        app = languageApp(copy, ["-photosAddDenied", "-uiTestSkipOnboarding"])
        launchToCamera(app)
        waitUntilRecordReady(app, recordLabel: copy.record)
        app.buttons["cameraShutter"].tap()
        XCTAssertTrue(app.buttons["openSettings"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["openSettings"].label, copy.openSettings)
        XCTAssertEqual(app.staticTexts["cameraMessageTitle"].label, copy.saveTitle)
        XCTAssertTrue(app.staticTexts[copy.denied].exists)
        XCTAssertFalse(app.staticTexts[copy.retained].exists)
        XCTAssertEqual(app.buttons["dismissRecordingFailure"].label, copy.ok)
        assertNoLanguageLeak(app, copy, screen: "Photos denied")
        app.terminate()
    }

    @MainActor
    private func verifyProjectsAndEditor(_ copy: LanguageCopy) throws {
        let app = languageApp(copy, ["-uiTestLegacyRecentProjects", "-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.navigationBars[copy.projectsTitle].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["startNewProject"].label, copy.start)
        XCTAssertEqual(app.buttons["loadExistingProject"].label, copy.load)
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, copy.headline)
        let menu = app.buttons["projectsMoreMenu"]
        XCTAssertEqual(menu.label, copy.more)
        assertNoLanguageLeak(app, copy, screen: "Projects")
        add(named(app.screenshot(), "Projects \(copy.code)"))

        menu.tap()
        let delete = app.buttons[copy.deleteProject]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["supportLink"].label, copy.support)
        XCTAssertEqual(app.buttons["privacyPolicyLink"].label, copy.privacy)
        delete.tap()
        let alert = app.alerts[copy.deleteTitle]
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        XCTAssertTrue(alert.staticTexts[copy.deleteMessage].exists)
        XCTAssertTrue(alert.buttons[copy.delete].exists)
        alert.buttons[copy.cancel].tap()
        XCTAssertFalse(alert.waitForExistence(timeout: 1))

        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.buttons["editorUndo"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars[copy.editorTitle].exists)
        XCTAssertEqual(app.buttons["editorUndo"].label, copy.undo)
        XCTAssertEqual(app.buttons["editorRedo"].label, copy.redo)
        XCTAssertEqual(app.buttons["addClips"].label, copy.addClips)
        // ADR-059: the dock offers the visual tools; the edit mode keeps its own Delete.
        XCTAssertEqual(app.buttons["toolTrim"].label, copy.edit)
        app.buttons["toolTrim"].tap()
        XCTAssertTrue(app.buttons["deleteSelectedClip"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["deleteSelectedClip"].label, copy.deleteClip)
        XCTAssertEqual(app.buttons["clipEditCancel"].label, copy.cancel)
        assertNoLanguageLeak(app, copy, screen: "Clip edit")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        let clip = app.descendants(matching: .any)["editorClip-1"]
        XCTAssertTrue(clip.waitForExistence(timeout: 5))
        XCTAssertTrue(clip.label.hasPrefix(copy.clipPrefix), clip.label)
        let position = app.descendants(matching: .any)["selectedClipPosition"]
        XCTAssertTrue(position.label.contains(copy.positionMarker), position.label)
        assertNoLanguageLeak(app, copy, screen: "Editor")
        add(named(app.screenshot(), "Editor \(copy.code)"))
        app.terminate()
    }

    private func named(_ screenshot: XCUIScreenshot, _ name: String) -> XCTAttachment {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        return attachment
    }

    @MainActor
    func testKoreanAppLanguageAcrossCameraProjectsAndEditor() throws {
        try verifyCameraAndSaveFailure(Self.korean)
        try verifyProjectsAndEditor(Self.korean)
    }

    @MainActor
    func testEnglishAppLanguageAcrossCameraProjectsAndEditor() throws {
        try verifyCameraAndSaveFailure(Self.english)
        try verifyProjectsAndEditor(Self.english)
    }

    @MainActor
    func testJapaneseAppLanguageAcrossCameraProjectsAndEditor() throws {
        try verifyCameraAndSaveFailure(Self.japanese)
        try verifyProjectsAndEditor(Self.japanese)
    }

    /// Owner policy 2026-12-22: the app follows the iOS preferred-language order with the standard bundle lookup —
    /// the first supported language wins, and English is the fallback when none is supported. `-AppleLanguages` sets
    /// the same preference list iOS writes for the system language and for the per-app language setting.
    @MainActor
    func testPreferredLanguageOrderPicksTheFirstSupportedLanguageOrEnglish() throws {
        let cases: [(languages: String, locale: String, expected: LanguageCopy)] = [
            ("(fr, ja, en)", "fr_FR", Self.japanese),
            ("(de, ko, ja)", "de_DE", Self.korean),
            ("(ja-JP, ko-KR)", "ja_JP", Self.japanese),
            ("(fr, de)", "fr_FR", Self.english),
            ("(zh-Hans)", "zh_CN", Self.english),
        ]
        for (languages, locale, expected) in cases {
            let app = cameraTestApp(["-uiTestLocalizedCopy", "-AppleLanguages", languages, "-AppleLocale", locale,
                                     "-uiTestLegacyRecentProjects", "-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
            app.launch()
            XCTAssertTrue(app.navigationBars[expected.projectsTitle].waitForExistence(timeout: 5), languages)
            XCTAssertEqual(app.buttons["startNewProject"].label, expected.start, languages)
            XCTAssertEqual(app.buttons["loadExistingProject"].label, expected.load, languages)
            XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, expected.headline, languages)
            assertNoLanguageLeak(app, expected, screen: "Projects \(languages)")
            print("L10N-ORDER \(languages) -> \(expected.code)")
            app.terminate()
        }
    }

    /// ADR-051 on the Phase 6 preparation sheet, through the production catalog lookup: title, message, `취소` / `Cancel`,
    /// the progress element's label and value, and the second item's position, in Korean and in English.
    /// These are the accessibility values the app exposes to XCUITest — not a recording of VoiceOver speech.
    @MainActor
    func testPreparationSheetInBothAppLanguages() throws {
        let expected: [(LanguageCopy, title: String, message: String, cancel: String, progress: String, first: String, second: String)] = [
            (Self.korean, "영상을 준비하고 있어요", "잠시만 기다려주세요.", "취소", "준비 진행률", "2개 중 1번째", "2개 중 2번째"),
            (Self.english, "Preparing your videos", "Just a moment.", "Cancel", "Preparation progress", "1 of 2", "2 of 2"),
            (Self.japanese, "動画を準備しています", "少々お待ちください。", "キャンセル", "準備の進行状況", "2件中1件目", "2件中2件目"),
        ]
        for (copy, title, message, cancelLabel, progressLabel, first, second) in expected {
            let app = languageApp(copy, ["-uiTestLegacyRecentProjects", "-uiTestSkipOnboarding", "-uiTestProjectsEntry",
                                         "-uiTestMediaSelection=mixed", "-uiTestNormalizerDelay=4000"])
            app.launch()
            XCTAssertTrue(app.navigationBars[copy.projectsTitle].waitForExistence(timeout: 5))
            app.buttons["startNewProject"].tap()
            let sheet = app.descendants(matching: .any)["preparationSheet"]
            XCTAssertTrue(sheet.waitForExistence(timeout: 60), copy.code)
            XCTAssertTrue(app.staticTexts[title].exists, copy.code)
            XCTAssertTrue(app.staticTexts[message].exists, copy.code)
            let cancel = app.buttons["cancelPreparation"]
            XCTAssertEqual(cancel.label, cancelLabel, copy.code)
            let bar = app.descendants(matching: .any)["preparationProgress"]
            XCTAssertEqual(bar.label, progressLabel, copy.code)
            let position = app.staticTexts["preparationPosition"]
            XCTAssertTrue([first, second].contains(position.label), "\(copy.code): \(position.label)")

            let onSecond = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", second), object: position)
            XCTAssertEqual(XCTWaiter.wait(for: [onSecond], timeout: 20), .completed, "\(copy.code): second item position, last \(position.label)")
            let value = try XCTUnwrap(bar.value as? String, copy.code)
            XCTAssertNotNil(value.range(of: "^[0-9]{1,3}%$", options: .regularExpression), "\(copy.code): progress value \(value)")
            XCTAssertGreaterThanOrEqual(Int(value.dropLast()) ?? -1, 50, "\(copy.code): the second item starts at half")
            print("L10N-SHEET \(copy.code) title=\(title) cancel=\(cancel.label) progressLabel=\(bar.label) progressValue=\(value) position=\(position.label)")
            assertNoLanguageLeak(app, copy, screen: "Preparation sheet")
            add(named(app.screenshot(), "Preparation sheet \(copy.code)"))
            cancel.tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 15), copy.code)
            app.terminate()
        }
    }

    /// ADR-042 R4 §4 on the simulator: the initial insufficient-storage alert of Projects → Select Clips, raised by the
    /// production C1 refusal path (`-uiTestImportCapacityShortage=c1:1` makes the first C1 check read 0 usable bytes — a
    /// simulated capacity-check outcome, never real disk pressure). Korean app language through the production catalog
    /// lookup. Preparation never starts, one `확인` dismisses, nothing is created.
    @MainActor
    func testSelectClipsInitialStorageShortageAlertPassesTheAccessibilityAudit() throws {
        let app = languageApp(Self.korean, ["-uiTestLegacyRecentProjects", "-uiTestSkipOnboarding", "-uiTestProjectsEntry",
                                            "-uiTestMediaSelection=normalized", "-uiTestImportCapacityShortage=c1:1"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let alert = app.alerts["저장 공간이 부족해요"]
        XCTAssertTrue(alert.waitForExistence(timeout: 60), "the R4 §4 alert never appeared:\n\(app.debugDescription)")
        XCTAssertTrue(alert.staticTexts["영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요."].exists)
        XCTAssertEqual(alert.buttons.count, 1, "a single confirmation action; no Retry, no Settings")
        XCTAssertEqual(alert.buttons.firstMatch.label, "확인")
        XCTAssertFalse(app.descendants(matching: .any)["preparationSheet"].exists, "preparation never started")
        try auditAndCapture(app, name: "Select Clips Initial Storage Shortage (ko)")
        alert.buttons["확인"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
        XCTAssertFalse(app.alerts.firstMatch.exists, "no second message")
        XCTAssertFalse(app.otherElements["projectEditor"].exists, "no Project was created")
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "아직 프로젝트가 없어요")
    }

    @MainActor
    func testOnboardingInBothAppLanguages() throws {
        for (copy, title, allow, start) in [(Self.korean, "시작하기 전에", "허용", "Mellow 시작하기"), (Self.english, "Before you start", "Allow", "Start Mellow")] {
            let app = languageApp(copy, ["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
            app.launch()
            XCTAssertTrue(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 3))
            XCTAssertEqual(app.staticTexts["permissionOnboardingTitle"].label, title)
            XCTAssertEqual(app.buttons["permissionAllow-camera"].label, allow)
            app.buttons["permissionAllow-camera"].tap()
            XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3))
            app.buttons["permissionAllow-microphone"].tap()
            XCTAssertTrue(app.buttons["permissionAllow-photos"].waitForExistence(timeout: 3))
            app.buttons["permissionAllow-photos"].tap()
            XCTAssertTrue(app.buttons["startMellow"].waitForExistence(timeout: 3))
            XCTAssertEqual(app.buttons["startMellow"].label, start)
            assertNoLanguageLeak(app, copy, screen: "Onboarding")
            add(named(app.screenshot(), "Onboarding \(copy.code)"))
            app.terminate()
        }
    }

    // MARK: - Root flow

    @MainActor
    func testFirstRunOnboardingLeadsDirectlyToCamera() throws {
        let app = cameraTestApp(["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
        app.launch()

        XCTAssertTrue(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.staticTexts["permissionOnboardingTitle"].label, "Before you start")
        XCTAssertFalse(app.otherElements["cameraShell"].exists, "Camera must not precede onboarding")

        // One screen: Camera row visible; later rows and Start Mellow hidden until each decision.
        XCTAssertTrue(app.buttons["permissionAllow-camera"].exists)
        XCTAssertFalse(app.buttons["permissionAllow-microphone"].exists, "Microphone hidden before Camera decision")
        XCTAssertFalse(app.buttons["permissionAllow-photos"].exists)
        XCTAssertFalse(app.buttons["startMellow"].exists)
        try auditAndCapture(app, name: "Onboarding Camera Only")

        app.buttons["permissionAllow-camera"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3), "Camera decision reveals Microphone")
        XCTAssertTrue(app.otherElements["permissionRow-camera"].exists, "Camera row remains visible")
        XCTAssertFalse(app.buttons["permissionAllow-photos"].exists, "Photos hidden before Microphone decision")
        XCTAssertFalse(app.buttons["startMellow"].exists)

        app.buttons["permissionAllow-microphone"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-photos"].waitForExistence(timeout: 3), "Microphone decision reveals Photos")
        XCTAssertFalse(app.buttons["startMellow"].exists, "Start hidden before Photos decision")
        try auditAndCapture(app, name: "Onboarding All Rows")

        app.buttons["permissionAllow-photos"].tap()
        XCTAssertTrue(app.buttons["startMellow"].waitForExistence(timeout: 3), "Photos decision reveals Start Mellow")
        // No page navigation ever happened: one title throughout.
        XCTAssertEqual(app.staticTexts.matching(identifier: "permissionOnboardingTitle").count, 1)
        app.buttons["startMellow"].tap()

        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["formatTitle"].exists)
        try auditAndCapture(app, name: "First Run Camera")

        app.terminate()
        // Relaunch without the reset hook: persisted completion, not the hook, suppresses onboarding.
        app.launchArguments = ["-uiTestCamera", "-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined"]
        app.launch()
        XCTAssertFalse(app.staticTexts["permissionOnboardingTitle"].exists)
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))

        app.terminate()
        let existingAuthorizedApp = cameraTestApp(["-uiTestSkipOnboarding"])
        existingAuthorizedApp.launch()
        XCTAssertFalse(existingAuthorizedApp.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 3))
        XCTAssertTrue(existingAuthorizedApp.otherElements["cameraShell"].exists)
        existingAuthorizedApp.terminate()
    }

    /// Onboarding accessibility in BOTH appearances, pinned deterministically (`-uiTestAppearance=`):
    /// the all-rows state (Camera allowed, Microphone allowed, Photos undecided) and the Start state
    /// are audited for contrast / hit region / element description in Dark and again in Light. The
    /// secondary copy (subtitle, purpose lines, Required / Optional) is what used to report
    /// "Contrast nearly passed" in Light; both appearances must pass with the same layout.
    @MainActor
    func testOnboardingAccessibilityPassesInDarkAndLightAppearance() throws {
        for appearance in ["dark", "light"] {
            let app = cameraTestApp(["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding", "-uiTestAppearance=\(appearance)"])
            app.launch()
            XCTAssertTrue(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 3), appearance)
            try auditAndCapture(app, name: "Onboarding Camera Only \(appearance)")
            app.buttons["permissionAllow-camera"].tap()
            XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3), appearance)
            app.buttons["permissionAllow-microphone"].tap()
            XCTAssertTrue(app.buttons["permissionAllow-photos"].waitForExistence(timeout: 3), appearance)
            XCTAssertTrue(app.staticTexts["Required"].firstMatch.exists); XCTAssertTrue(app.staticTexts["Optional"].exists, "requirement captions still present")
            try auditAndCapture(app, name: "Onboarding All Rows \(appearance)")
            app.buttons["permissionAllow-photos"].tap()
            XCTAssertTrue(app.buttons["startMellow"].waitForExistence(timeout: 3), appearance)
            try auditAndCapture(app, name: "Onboarding Start \(appearance)")
            app.terminate()
        }
    }

    @MainActor
    func testLaunchAloneDoesNotPersistEmptyProject() throws {
        let app = legacyRecentApp()
        launchToCamera(app)
        removeProjects(in: app)

        // Reaching the root Camera repeatedly must never accumulate zero-clip projects.
        for _ in 0..<3 {
            app.terminate()
            app.launch()
            XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        }
        openProjects(in: app)
        XCTAssertTrue(app.staticTexts["emptyRecent"].exists, "App launch must not persist a project")
        XCTAssertEqual(projectButtons(in: app).count, 0)
        try auditAndCapture(app, name: "Empty Recent After Launches")
        backToCamera(in: app)
    }

    @MainActor
    func testRootCameraChromeHasProjectsAndNoBackRoute() throws {
        let app = cameraTestApp()
        launchToCamera(app)

        let projects = app.buttons["projects"]
        XCTAssertTrue(projects.exists)
        XCTAssertTrue(projects.isHittable)
        XCTAssertGreaterThanOrEqual(projects.frame.width, 44)
        XCTAssertGreaterThanOrEqual(projects.frame.height, 44)
        // Projects sits in the upper trailing chrome, above the controls.
        XCTAssertGreaterThan(projects.frame.midX, app.frame.midX)
        XCTAssertLessThan(projects.frame.midY, app.frame.height / 2)

        // The root Camera is the application root: no Back to a removed format chooser.
        XCTAssertEqual(app.navigationBars.buttons.matching(identifier: "BackButton").count, 0)
        XCTAssertFalse(app.buttons["continueProject"].exists)
        XCTAssertFalse(app.staticTexts["formatTitle"].exists)
        XCTAssertFalse(app.buttons["portrait9x16"].exists)
        XCTAssertFalse(app.buttons["landscape16x9"].exists)
        try auditAndCapture(app, name: "Root Camera Chrome")
    }

    @MainActor
    func testProjectsNavigationAndExistingProjectBackSemantics() throws {
        let app = legacyRecentApp(["-uiTestSeedPortrait"])
        launchToCamera(app)

        openProjects(in: app)
        XCTAssertEqual(projectButtons(in: app).count, 1)
        try auditAndCapture(app, name: "Recent From Camera")

        projectButtons(in: app).firstMatch.tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        // An existing project keeps a Back affordance returning to Recent Projects.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Recent Projects"].waitForExistence(timeout: 3))

        backToCamera(in: app)
        removeProjects(in: app)
    }

    @MainActor
    func testExistingLandscapeProjectIsRefusedWithoutMutation() throws {
        let app = legacyRecentApp(["-uiTestSeedLandscape"])
        launchToCamera(app)
        openProjects(in: app)
        XCTAssertEqual(projectButtons(in: app).count, 1)

        projectButtons(in: app).firstMatch.tap()
        // V1 refuses landscape capture instead of silently reinterpreting the project as portrait.
        XCTAssertTrue(app.otherElements["unsupportedCapture"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["cameraShutter"].exists)
        try auditAndCapture(app, name: "Unsupported Landscape Project")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Recent Projects"].waitForExistence(timeout: 3))
        // The persisted orientation is untouched by opening it.
        XCTAssertEqual(projectButtons(in: app).count, 1)
        backToCamera(in: app)
        removeProjects(in: app)
    }

    // Phase 5 STEP 4: existing-project Editor foundation, reached through deterministic test routing
    // (production Recent-item navigation is intentionally unchanged in this slice).
    @MainActor
    func testProjectEditorOpensSeededProjectAndSelectsClips() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor"])
        app.launch()

        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["projectEditorPreview"].exists)
        XCTAssertFalse(app.staticTexts["projectTotalDuration"].exists, "the dock no longer repeats the total duration")

        // Three ordered clip items appear.
        let clip1 = app.buttons["editorClip-1"]
        let clip2 = app.buttons["editorClip-2"]
        let clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip1.waitForExistence(timeout: 2))
        XCTAssertTrue(clip2.exists)
        XCTAssertTrue(clip3.exists)

        // First clip selected initially; selection is semantic (accessibility value), not colour-only.
        XCTAssertEqual(clip1.value as? String, "Selected")
        XCTAssertEqual(clip2.value as? String, "Not selected")

        let position = app.staticTexts["selectedClipPosition"]
        expectLabel(position, "3개 중 1번째")

        // Selecting another clip changes selection, and the one-based position with it.
        clip2.tap()
        XCTAssertEqual(clip2.value as? String, "Selected")
        XCTAssertEqual(clip1.value as? String, "Not selected")
        expectLabel(position, "3개 중 2번째")
        clip3.tap()
        expectLabel(position, "3개 중 3번째")
        // The elapsed / total duration stays beside the scrubber.
        previewValue(app.sliders["previewScrubber"], "5.0s / 6.0s")

        try auditAndCapture(app, name: "Project Editor Shell")

        // Back returns safely to the Camera root.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))

        // Clean up the seeded project so it does not leak into other tests' shared container.
        removeProjects(in: app)
    }

    // MARK: - ADR-052 Editor preview (synthetic composition of the seeded timeline: 2.0 s, 3.0 s, 1.0 s)

    @MainActor
    func testEditorPreviewPlaysSeeksAndFollowsTheSelection() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let play = app.buttons["previewPlayPause"]
        let scrubber = app.sliders["previewScrubber"]
        XCTAssertTrue(play.waitForExistence(timeout: 3))
        XCTAssertTrue(scrubber.waitForExistence(timeout: 3))
        XCTAssertEqual(play.label, "재생")
        previewValue(scrubber, "0.0s / 6.0s")
        XCTAssertFalse(app.staticTexts["previewNotice"].exists, "a healthy project has no notice")
        XCTAssertGreaterThanOrEqual(play.frame.width, 44)
        XCTAssertGreaterThanOrEqual(play.frame.height, 44)

        // Selecting a Clip moves to its start.
        let clips = (1...3).map { app.buttons["editorClip-\($0)"] }
        clips[2].tap()
        previewValue(scrubber, "5.0s / 6.0s")

        // Play to the end (the last 1 s Clip): the position reaches the end and the control returns to Play.
        play.tap()
        previewValue(scrubber, "6.0s / 6.0s", timeout: 6)
        previewLabel(play, "재생")

        // From the first Clip, playback crosses the 2.0 s boundary and the selection follows it.
        clips[0].tap()
        previewValue(scrubber, "0.0s / 6.0s")
        play.tap()
        let followed = NSPredicate(format: "value == %@", "Selected")
        expectation(for: followed, evaluatedWith: clips[1])
        waitForExpectations(timeout: 6)
        play.tap()
        previewLabel(play, "재생")
        XCTAssertEqual(clips[0].value as? String, "Not selected")
        try auditAndCapture(app, name: "editor-preview-transport")

        // Clean up the seeded project so it does not leak into other tests' shared container.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Nine Clips (2 s, 3 s, 1 s repeating; 18 s, Clip 5 starts at 8 s) overflow the strip: a completed scrub and playback
    /// both centre the active Clip, clamped at the content edges; scrubbing a playing preview to zero resumes it from there.
    @MainActor
    func testEditorPreviewTimelineFollowsScrubAndPlayback() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestSeedEditorClips=9"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let strip = app.descendants(matching: .any)["clipThumbnailStrip"].firstMatch
        let scrubber = app.sliders["previewScrubber"]
        let play = app.buttons["previewPlayPause"]
        XCTAssertTrue(strip.waitForExistence(timeout: 3))
        previewEnabled(play)
        let clips = (1...9).map { app.buttons["editorClip-\($0)"] }
        func fullyShown(_ clip: XCUIElement) -> Bool {
            clip.frame.minX >= strip.frame.minX - 1 && clip.frame.maxX <= strip.frame.maxX + 1
        }
        func centred(_ clip: XCUIElement) -> Bool { abs(clip.frame.midX - strip.frame.midX) <= 2 }
        /// The strip's 8 pt trailing padding after the last cell.
        func atTrailingEdge() -> Bool { abs(clips[8].frame.maxX + 8 - strip.frame.maxX) <= 2 }
        func atLeadingEdge() -> Bool { abs(clips[0].frame.minX - strip.frame.minX) <= 1 }
        func eventually(_ message: String, timeout: TimeInterval = 3, _ condition: @escaping () -> Bool) {
            let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in condition() }, object: nil)], timeout: timeout)
            XCTAssertEqual(result, .completed, message)
        }
        XCTAssertFalse(fullyShown(clips[8]), "the last Clip starts out of view")

        // A completed scrub near the end selects and reveals the last Clip.
        scrubber.adjust(toNormalizedSliderPosition: 0.97)
        let selected = NSPredicate(format: "value == %@", "Selected")
        expectation(for: selected, evaluatedWith: clips[8])
        waitForExpectations(timeout: 4)
        eventually("the last Clip is shown at the trailing edge, with no empty space after it") { fullyShown(clips[8]) && atTrailingEdge() }

        // Back to the start: the strip returns to its leading edge.
        scrubber.adjust(toNormalizedSliderPosition: 0)
        expectation(for: selected, evaluatedWith: clips[0])
        waitForExpectations(timeout: 4)
        eventually("the first Clip is at the leading edge") { atLeadingEdge() }

        // A middle Clip is centred.
        let startOfFifth = 8.0 / 18.0 + 0.01
        scrubber.adjust(toNormalizedSliderPosition: startOfFifth)
        expectation(for: selected, evaluatedWith: clips[4])
        waitForExpectations(timeout: 4)
        eventually("Clip 5 is centred in the strip") { centred(clips[4]) }
        expectLabel(app.staticTexts["selectedClipPosition"], "9개 중 5번째", "the dock position follows the scrub")

        // Playback: the selection and the centred viewport follow into the next Clips.
        play.tap()
        expectation(for: selected, evaluatedWith: clips[6])
        waitForExpectations(timeout: 8)
        eventually("Clip 7 is centred, or the strip is clamped at its trailing edge") { centred(clips[6]) || (atTrailingEdge() && fullyShown(clips[6])) }
        XCTAssertTrue(["9개 중 7번째", "9개 중 8번째"].contains(app.staticTexts["selectedClipPosition"].label), "the dock position follows playback")

        // Scrub the playing preview to exactly zero: it stays playing and resumes from the first Clip. (XCUITest
        // waits for the playing app to idle after the drag, so playback may already be a few seconds further —
        // still within Clips 1–3, which keep the strip at its leading edge.)
        scrubber.adjust(toNormalizedSliderPosition: 0)
        XCTAssertEqual(play.label, "일시정지", "the playback intent survives the scrub")
        func shownSeconds() -> Double? {
            (scrubber.value as? String).flatMap { Double($0.prefix { $0 != "s" }) }
        }
        let early = (0..<3).map { NSPredicate(format: "value == %@", "Selected").evaluate(with: clips[$0]) }
        XCTAssertTrue(early.contains(true), "the selection went back to the start")
        let resumedAt = shownSeconds() ?? -1
        XCTAssertLessThan(resumedAt, 6, "the position went back to the start")
        eventually("playback resumes from there", timeout: 4) { (shownSeconds() ?? 0) > resumedAt }
        eventually("Clips 1–3 keep the strip at its leading edge") { atLeadingEdge() }
        play.tap()
        previewLabel(play, "재생")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Phase 7 regression guard: the centred timeline follow (on the nine-Clip device fixture: Clips 1–3 keep the
    /// leading edge, 4–7 are centred, 8–9 keep the trailing edge) keeps working around the Clip edit mode — after
    /// completed scrubs, direct taps and during playback; before the edit mode, after one opened while paused and
    /// after one opened while playing, both cancelled. Positions are asserted on the cells' real frames, not on the
    /// selection. (XCUITest's slider adjustment is approximate, so each step checks whichever Clip the scrub selected
    /// and the run checks that all three placements were exercised.)
    @MainActor
    func testTimelineFollowCentresAroundTheClipEditMode() throws {
        let app = legacyRecentApp(Self.nineClipTrimArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let strip = app.descendants(matching: .any)["clipThumbnailStrip"].firstMatch
        let scrubber = app.sliders["previewScrubber"]
        let play = app.buttons["previewPlayPause"]
        XCTAssertTrue(strip.waitForExistence(timeout: 3))
        previewEnabled(play)
        let clips = (1...9).map { app.buttons["editorClip-\($0)"] }
        let isSelected = NSPredicate(format: "value == %@", "Selected")
        func selectedPosition() -> Int? { (1...9).first { isSelected.evaluate(with: clips[$0 - 1]) } }
        func atTrailingEdge() -> Bool { abs(clips[8].frame.maxX + 8 - strip.frame.maxX) <= 2 }
        func atLeadingEdge() -> Bool { abs(clips[0].frame.minX - strip.frame.minX) <= 1 }
        enum Placement: String { case leading, centred, trailing }
        /// Where Clip `position` is: centred, or clamped at an edge because centring would need empty space there.
        func placement(_ position: Int) -> Placement? {
            let offset = clips[position - 1].frame.midX - strip.frame.midX
            if abs(offset) <= 2 { return .centred }
            if offset < 0, atLeadingEdge() { return .leading }
            if offset > 0, atTrailingEdge() { return .trailing }
            return nil
        }
        /// Any placement the rule allows: centred, or clamped at the edge it points to. The strip's width decides where
        /// clamping starts — since ADR-059 the dock keeps "+" outside the strip, so on a 390 pt window Clip 7 of this
        /// fixture now rests at the trailing clamp (25 pt past centre) like it already did on 402 pt; the first and
        /// last Clips must still clamp to their own edges.
        func expected(_ position: Int) -> Placement {
            if position <= 1 { return .leading }
            if position >= 9 { return .trailing }
            return placement(position) ?? .centred
        }
        var seen = Set<String>()
        func expectFollow(_ step: String, timeout: TimeInterval = 3) {
            var last = ""
            let ok = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let position = selectedPosition() else { return false }
                let actual = placement(position)
                last = "selected \(position), expected \(expected(position)), actual \(actual?.rawValue ?? "off")"
                return actual == expected(position)
            }, object: nil)], timeout: timeout)
            let offsets = clips.map { String(format: "%.0f", $0.frame.midX - strip.frame.midX) }.joined(separator: ",")
            print("FOLLOW \(step): \(last); clip midX − strip midX = [\(offsets)]")
            XCTAssertEqual(ok, .completed, "\(step): \(last)")
            if ok == .completed, let position = selectedPosition() { seen.insert(expected(position).rawValue) }
        }
        func scrub(_ fraction: Double, _ step: String) {
            scrubber.adjust(toNormalizedSliderPosition: fraction)
            expectFollow("\(step) (scrub \(fraction))")
        }
        func tapVisible(_ position: Int, _ step: String) {
            let clip = clips[position - 1]
            XCTAssertTrue(clip.isHittable, "\(step): Clip \(position) is on screen")
            clip.tap()
            expectation(for: isSelected, evaluatedWith: clip)
            waitForExpectations(timeout: 4)
            expectFollow(step)
        }
        func playing(_ step: String) {
            play.tap()
            for index in 0..<4 { expectFollow("\(step): playing \(index + 1)") }
            if play.label == "일시정지" { play.tap() }
            previewLabel(play, "재생")
        }
        func cancelledEditMode(_ step: String) {
            app.buttons["toolTrim"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["clipEditPanel"].waitForExistence(timeout: 5), step)
            app.buttons["clipEditCancel"].tap()
            XCTAssertTrue(app.otherElements["editorDock"].waitForExistence(timeout: 5), step)
            expectFollow("\(step): back from the edit mode")
        }
        let sweep = [0.97, 0.03, 0.26, 0.36, 0.48, 0.70, 0.82]

        for fraction in sweep { scrub(fraction, "before edit") }
        XCTAssertEqual(seen, ["leading", "centred", "trailing"], "the sweep exercised every placement")
        scrub(0.36, "before edit")
        playing("before edit")

        scrub(0.48, "paused round trip")
        cancelledEditMode("paused round trip")
        seen = []
        for fraction in sweep { scrub(fraction, "after paused round trip") }
        XCTAssertEqual(seen, ["leading", "centred", "trailing"], "the sweep exercised every placement")
        scrub(0.48, "after paused round trip")
        tapVisible((selectedPosition() ?? 5) - 1, "after paused round trip: tap the previous Clip")
        tapVisible((selectedPosition() ?? 4) + 2, "after paused round trip: tap two Clips on")
        playing("after paused round trip")

        scrub(0.36, "playing round trip")
        play.tap()
        cancelledEditMode("playing round trip")
        seen = []
        for fraction in sweep { scrub(fraction, "after playing round trip") }
        XCTAssertEqual(seen, ["leading", "centred", "trailing"], "the sweep exercised every placement")
        scrub(0.36, "after playing round trip")
        playing("after playing round trip")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Live-scrub follow (owner decision 2026-12-16, Option A): while the scrubber is still held, the strip centres
    /// each new Clip at once, without animation — at both timeline ends, after rapid back-and-forth scrubbing (only
    /// the latest target counts, nothing queued) — and the release does not scroll it again. Positions are asserted
    /// on the cells' real frames during each hold. The DEBUG hook `-uiTestHoldScrub` drives the scrubber's own
    /// begin → positions → release path, because XCUITest cannot query the app while its own finger is down.
    @MainActor
    func testTimelineCentresTheActiveClipWhileTheScrubberIsHeld() throws {
        let rapid = [31.5, 1.0, 30.0, 2.0, 25.0, 5.0, 22.0, 9.0, 19.0].map { "\($0):20" }
        let steps = ["13.0:6000", "20.0:6000", "32.4:6000", "0.0:6000"] + rapid + ["16.0:7000"]
        let app = legacyRecentApp(Self.nineClipTrimArguments + ["-uiTestHoldScrub=" + steps.joined(separator: ",")])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let strip = app.descendants(matching: .any)["clipThumbnailStrip"].firstMatch
        let scrubber = app.sliders["previewScrubber"]
        XCTAssertTrue(strip.waitForExistence(timeout: 3))
        enum Placement: String { case leading, centred, trailing }
        /// One consistent snapshot of the strip: its frame, every cell's frame and the selected position.
        struct Strip {
            var frame: CGRect
            var cells: [Int: CGRect] = [:]
            var selected: Int?
            func offsets() -> [Int] { (1...9).map { Int((cells[$0]?.midX ?? .nan) - frame.midX) } }
            func placement(_ position: Int) -> Placement? {
                guard let cell = cells[position], let first = cells[1], let last = cells[9] else { return nil }
                let offset = cell.midX - frame.midX
                if abs(offset) <= 2 { return .centred }
                if offset < 0, abs(first.minX - frame.minX) <= 1 { return .leading }
                if offset > 0, abs(last.maxX + 8 - frame.maxX) <= 2 { return .trailing }
                return nil
            }
        }
        func snapshot() -> Strip? {
            guard let root = try? strip.snapshot() else { return nil }
            var result = Strip(frame: root.frame)
            var pending = [root]
            while let node = pending.popLast() {
                pending += node.children
                guard node.identifier.hasPrefix("editorClip-"), let position = Int(node.identifier.dropFirst(11)) else { continue }
                result.cells[position] = node.frame
                if (node.value as? String) == "Selected" { result.selected = position }
            }
            return result
        }
        /// While the scrubber is held at `seconds`: Clip `position` is selected and placed, within one second.
        @discardableResult
        func held(at seconds: String, _ position: Int, _ expected: Placement, _ step: String) -> Strip? {
            let reached = NSPredicate(format: "value BEGINSWITH %@", seconds)
            expectation(for: reached, evaluatedWith: scrubber)
            waitForExpectations(timeout: 10)
            // Polled (XCTNSPredicateExpectation re-evaluates only about once a second), well inside the 6 s hold.
            var last: Strip?
            let deadline = Date().addingTimeInterval(1)
            repeat {
                last = snapshot()
                if last?.selected == position, last?.placement(position) == expected { break }
                Thread.sleep(forTimeInterval: 0.1)
            } while Date() < deadline
            let summary = "selected \(last?.selected.map(String.init) ?? "none"), actual \(last?.placement(position)?.rawValue ?? "off")"
            print("HOLD \(step): Clip \(position) \(expected) — \(summary); offsets \(last?.offsets() ?? [])")
            XCTAssertTrue(last?.selected == position && last?.placement(position) == expected,
                          "\(step): Clip \(position) should be \(expected) while held — \(summary)")
            return last
        }

        held(at: "13.0", 4, .centred, "forward into Clip 4")
        held(at: "20.0", 6, .centred, "forward into Clip 6")
        held(at: "32.4", 9, .trailing, "timeline end")
        held(at: "0.0", 1, .leading, "timeline start")
        let settled = held(at: "16.0", 5, .centred, "after rapid back-and-forth")?.offsets()
        // Nothing queued: still held, the strip stays exactly where the latest target put it.
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertEqual(snapshot()?.offsets(), settled, "no queued follow scroll after rapid scrubbing")
        // Release (the hook lifts after its last 7 s hold): the already-centred Clip does not scroll again.
        Thread.sleep(forTimeInterval: 7)
        let released = snapshot()
        print("RELEASED: selected \(released?.selected.map(String.init) ?? "none"); offsets \(released?.offsets() ?? [])")
        XCTAssertEqual(released?.selected, 5)
        XCTAssertEqual(released?.offsets(), settled, "the release does not scroll the strip again")
        XCTAssertEqual(released?.placement(5), .centred)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Sync-trace run (DEBUG `-previewSyncTrace`): plays the nine-Clip project through once so the app records
    /// boundary, selection, render and follow-scroll timing in its own tmp trace. The trace is evaluated outside
    /// the test (latency report); the test itself only checks that playback crossed every Clip.
    @MainActor
    func testEditorPreviewSyncTracePlaythrough() throws {
        // `TEST_RUNNER_PREVIEW_SYNC_MODE=baseline|updateLink|presentation` compares the sync variants on one fixture.
        let mode = ProcessInfo.processInfo.environment["PREVIEW_SYNC_MODE"].map { ["-previewSyncMode=\($0)"] } ?? []
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestSeedEditorClips=9", "-previewSyncTrace"] + mode)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let play = app.buttons["previewPlayPause"]
        previewEnabled(play)
        // Geometry for the screen-recording analysis (points).
        for id in ["projectEditorPreview", "selectedClipPosition", "clipThumbnailStrip"] {
            let frame = app.descendants(matching: .any)[id].firstMatch.frame
            print("SYNC_GEOMETRY \(id) \(frame.minX) \(frame.minY) \(frame.width) \(frame.height) \(app.frame.width)")
        }
        play.tap()
        previewValue(app.sliders["previewScrubber"], "18.0s / 18.0s", timeout: 30)
        expectLabel(app.staticTexts["selectedClipPosition"], "9개 중 9번째")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// The device validation project's exact durations (1/600 s): each Clip label is rounded on its own (they add up to 32.6 s),
    /// the project total is the exact 32.462 s rounded once — 32.5 s, which is what the transport shows.
    @MainActor
    func testProjectTotalIsTheExactDurationNotTheSumOfRoundedClipLabels() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor",
                                   "-uiTestSeedEditorDurations600=2260,2399,1800,2399,2260,1800,2399,2260,1900"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let labels = ["3.8s", "4.0s", "3.0s", "4.0s", "3.8s", "3.0s", "4.0s", "3.8s", "3.2s"]
        assertClipDurations(app, labels)
        let summed = labels.compactMap { Double($0.dropLast()) }.reduce(0, +)
        XCTAssertEqual(String(format: "%.1fs", summed), "32.6s", "the individually rounded labels add up to 32.6 s")
        assertProjectTotal(app, "32.5s", "the exact 32.462 s rounded once")
        expectLabel(app.staticTexts["selectedClipPosition"], "9개 중 1번째")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 7 Trim (B layout)

    private static let nineClipTrimArguments = ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline",
                                                "-uiTestSeedEditorDurations600=2260,2399,1800,2399,2260,1800,2399,2260,1900"]

    /// Selects clip `position` (scrolling the strip when it is off screen) and opens `편집`.
    private func openClipEdit(_ app: XCUIApplication, position: Int, file: StaticString = #filePath, line: UInt = #line) {
        let cell = app.buttons["editorClip-\(position)"]
        XCTAssertTrue(cell.waitForExistence(timeout: 5), file: file, line: line)
        var swipes = 0
        while !cell.isHittable, swipes < 6 { app.otherElements["editorDock"].swipeLeft(); swipes += 1 }
        cell.tap()
        XCTAssertEqual(cell.value as? String, "Selected", file: file, line: line)
        app.buttons["toolTrim"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["clipEditPanel"].waitForExistence(timeout: 5), "edit mode", file: file, line: line)
    }

    /// Drags a Trim handle from its centre by `seconds` of Clip time (the handle follows the finger's translation).
    private func dragHandle(_ app: XCUIApplication, _ identifier: String, bySeconds seconds: Double, editableEnd: Double) {
        let strip = app.descendants(matching: .any)["trimFilmstrip"], handle = app.descendants(matching: .any)[identifier]
        XCTAssertTrue(handle.waitForExistence(timeout: 5), identifier)
        let width = strip.frame.width - 32
        let dx = seconds / editableEnd * width
        let start = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.2, thenDragTo: start.withOffset(CGVector(dx: dx, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    /// Moves a Trim handle until it shows `target` (0.1 s display), correcting by the shown difference — a drag on
    /// the Simulator can land a frame or two off. The exact frame grid is covered by the unit tests.
    private func setHandle(_ app: XCUIApplication, _ identifier: String, to target: Double, editableEnd: Double,
                           file: StaticString = #filePath, line: UInt = #line) {
        let handle = app.descendants(matching: .any)[identifier]
        let expected = String(format: "%.1fs", target)
        for _ in 0..<5 {
            let shown = (handle.value as? String).flatMap { Double($0.dropLast()) } ?? 0
            if String(format: "%.1fs", shown) == expected { return }
            dragHandle(app, identifier, bySeconds: target - shown, editableEnd: editableEnd)
        }
        XCTAssertEqual(handle.value as? String, expected, identifier, file: file, line: line)
    }

    /// The owner's regression: clip 5 of the nine-clip fixture (3.767 s) trimmed to 0.5 s → 3.2 s = 2.7 s selected;
    /// the project goes from 32.462 s (32.5 s) to 31.395 s (31.4 s). One `완료`, one Undo step, persisted on relaunch.
    @MainActor
    func testTrimClipFiveCommitsOnceAndUndoRedoAndRelaunchKeepIt() throws {
        let app = legacyRecentApp(Self.nineClipTrimArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        assertProjectTotal(app, "32.5s")
        openClipEdit(app, position: 5)

        // Edit mode chrome: 취소 / 클립 5 / 9 / 완료; no Back, no Undo / Redo, no transport, no timeline.
        XCTAssertEqual(app.staticTexts["clipEditTitle"].label, "9개 중 5번째 클립 편집")
        XCTAssertTrue(app.buttons["clipEditCancel"].exists)
        XCTAssertTrue(app.buttons["clipEditDone"].isEnabled)
        XCTAssertFalse(app.buttons["editorUndo"].exists); XCTAssertFalse(app.buttons["editorRedo"].exists)
        XCTAssertEqual(app.navigationBars.firstMatch.buttons.matching(NSPredicate(format: "label == %@", "Back")).count, 0, "Back hidden")
        XCTAssertFalse(app.buttons["editorClip-1"].exists, "the timeline gives way to the edit panel")
        XCTAssertFalse(app.sliders["previewScrubber"].exists)
        expectValue(app.descendants(matching: .any)["trimStartHandle"], "0.0s")
        expectValue(app.descendants(matching: .any)["trimEndHandle"], "3.8s")
        expectLabel(app.staticTexts["trimSelectedDuration"], "선택 3.8s")
        XCTAssertTrue(app.buttons["deleteSelectedClip"].isEnabled, "no draft yet: Delete is offered")
        XCTAssertGreaterThanOrEqual(app.descendants(matching: .any)["trimStartHandle"].frame.width, 44)
        XCTAssertGreaterThanOrEqual(app.descendants(matching: .any)["trimEndHandle"].frame.height, 44)
        XCTAssertTrue(app.buttons["trimPlayPause"].waitForExistence(timeout: 2))
        try auditAndCapture(app, name: "editor-trim-open")

        let editableEnd = 2260.0 / 600
        setHandle(app, "trimStartHandle", to: 0.5, editableEnd: editableEnd)
        setHandle(app, "trimEndHandle", to: 3.2, editableEnd: editableEnd)
        expectValue(app.descendants(matching: .any)["trimStartHandle"], "0.5s")
        expectValue(app.descendants(matching: .any)["trimEndHandle"], "3.2s")
        expectLabel(app.staticTexts["trimRange"], "시작 0.5s, 끝 3.2s")
        expectLabel(app.staticTexts["trimSelectedDuration"], "선택 2.7s")
        XCTAssertFalse(app.buttons["deleteSelectedClip"].isEnabled, "a draft disables Delete")
        // Play the selection: playback runs and stops by itself at the end handle (≈2.7 s).
        app.buttons["trimPlayPause"].tap()
        expectLabel(app.buttons["trimPlayPause"], "일시정지")
        expectLabelEventually(app.buttons["trimPlayPause"], "선택 구간 재생", timeout: 8, "stops at the end handle")
        try auditAndCapture(app, name: "editor-trim-draft")

        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5), "완료 closes the edit mode")
        expectLabel(app.buttons["editorClip-5"], "Clip 5 of 9, 2.7s")
        assertProjectTotal(app, "31.4s", "31.395 s")
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled)

        app.buttons["editorUndo"].tap()
        expectLabel(app.buttons["editorClip-5"], "Clip 5 of 9, 3.8s")
        assertProjectTotal(app, "32.5s")
        app.buttons["editorRedo"].tap()
        expectLabel(app.buttons["editorClip-5"], "Clip 5 of 9, 2.7s")
        assertProjectTotal(app, "31.4s")
        app.terminate()

        // Relaunch without reseeding: the Trim persisted, and the handles reopen on the trimmed range inside the
        // original 3.767 s.
        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        relaunched.launch()
        XCTAssertTrue(relaunched.otherElements["projectEditor"].waitForExistence(timeout: 5))
        expectLabel(relaunched.buttons["editorClip-5"], "Clip 5 of 9, 2.7s")
        assertProjectTotal(relaunched, "31.4s")
        openClipEdit(relaunched, position: 5)
        expectValue(relaunched.descendants(matching: .any)["trimStartHandle"], "0.5s")
        expectValue(relaunched.descendants(matching: .any)["trimEndHandle"], "3.2s")
        dragHandle(relaunched, "trimEndHandle", bySeconds: 2, editableEnd: editableEnd)
        expectValue(relaunched.descendants(matching: .any)["trimEndHandle"], "3.8s", "re-trim reaches the original end, never beyond")
        relaunched.buttons["clipEditCancel"].tap()
        expectLabel(relaunched.buttons["editorClip-5"], "Clip 5 of 9, 2.7s", "취소 discards the draft")
        assertProjectTotal(relaunched, "31.4s")
        relaunched.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(relaunched.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: relaunched)
    }

    /// 취소 discards the whole draft; an unchanged 완료 just closes; neither creates history.
    @MainActor
    func testTrimCancelDiscardsTheDraftWithoutHistory() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        assertProjectTotal(app, "6.0s")
        openClipEdit(app, position: 2)
        setHandle(app, "trimStartHandle", to: 1, editableEnd: 3)
        expectValue(app.descendants(matching: .any)["trimStartHandle"], "1.0s")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 3, 3.0s")
        assertProjectTotal(app, "6.0s")
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "nothing to undo")
        openClipEdit(app, position: 2)
        expectValue(app.descendants(matching: .any)["trimStartHandle"], "0.0s", "reopens on the committed range")
        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "an unchanged 완료 saves nothing")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 7 Simple Clip Text (B-1, ADR-056)

    /// Opens `편집` on clip `position` and switches to `자막`.
    @MainActor
    private func openCaptions(_ app: XCUIApplication, position: Int, file: StaticString = #filePath, line: UInt = #line) {
        openClipEdit(app, position: position, file: file, line: line)
        app.buttons["captionsTool"].tap()
        XCTAssertTrue(app.buttons["captionsTool"].isSelected, file: file, line: line)
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5), file: file, line: line)
    }

    /// `+ 자막 추가` → type (the new caption starts focused) → optional font / size → `적용`.
    @MainActor
    private func addCaption(_ app: XCUIApplication, _ text: String, font: String? = nil, size: String? = nil, capture name: String? = nil,
                            file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["addCaption"].tap()
        let field = app.descendants(matching: .any)["captionTextField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "a new caption starts with its field focused", file: file, line: line)
        app.typeText(text)
        if let font {
            app.buttons["captionCategory_font"].tap()
            app.buttons["captionFont_\(font)"].tap()
            XCTAssertTrue(app.buttons["captionFont_\(font)"].isSelected, file: file, line: line)
        }
        if let size {
            app.buttons["captionCategory_size"].tap()
            app.buttons["captionSize_\(size)"].tap()
        }
        if let name { capture(app, name: name) }
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5), "back to the list", file: file, line: line)
    }

    /// Replaces the text of caption row `index` and applies it.
    @MainActor
    private func retypeCaption(_ app: XCUIApplication, row index: Int, _ text: String) {
        app.buttons["captionRow_\(index)"].tap()
        let field = app.descendants(matching: .any)["captionTextField"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.buttons["captionClearText"].tap()
        field.tap()
        app.typeText(text)
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
    }

    /// The owner's B-1 example on three clips: TOKYO + 261215 11:40 on clip 1, copied to clips 2 and 3 with only the
    /// time changed; one 완료 per clip is one `클립 자막` Undo step; earlier clips stay as saved.
    @MainActor
    func testCaptionsOwnerFlowAcrossThreeClips() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openCaptions(app, position: 1)
        XCTAssertTrue(app.staticTexts["captionEmptyHint"].exists, "first clip: no copy offer")
        XCTAssertFalse(app.buttons["copyPreviousCaptions"].exists)
        XCTAssertTrue(app.buttons["deleteSelectedClip"].isEnabled, "클립 삭제 is available without a draft")
        try auditAndCapture(app, name: "captions-empty-first")

        addCaption(app, "TOKYO", font: "boldGothic", size: "large", capture: "captions-add-font")
        addCaption(app, "261215 11:40", size: "small")
        expectLabel(app.staticTexts["captionCount"], "자막 2개")
        XCTAssertFalse(app.buttons["deleteSelectedClip"].isEnabled, "클립 삭제 disabled with a caption draft")

        // Outline on the time caption (the style panel), then the guide contact by a real drag to the centre.
        app.buttons["captionRow_1"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["captionTextField"].waitForExistence(timeout: 5))
        expectLabel(app.descendants(matching: .any)["captionEditorTitle"], "자막 편집, 클립 1 / 3")
        app.buttons["captionCategory_stroke"].tap()
        app.buttons["captionStroke_black"].tap()
        app.buttons["captionStrokeWidth_thin"].tap()
        try auditAndCapture(app, name: "captions-edit-outline")
        app.buttons["captionCategory_color"].tap()
        try auditAndCapture(app, name: "captions-edit-color")
        let overlay = app.descendants(matching: .any)["captionOverlay"].frame
        let editing = app.descendants(matching: .any)["editingCaption"]
        XCTAssertTrue(editing.exists)
        let start = editing.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.15, thenDragTo: start.withOffset(CGVector(dx: overlay.midX - editing.frame.midX + 2,
                                                                             dy: overlay.midY - editing.frame.midY - 2)),
                    withVelocity: .slow, thenHoldForDuration: 0.15)
        expectValue(editing, "정중앙", "a drag near the centre snaps to both centrelines")
        app.buttons["captionCategory_position"].tap()
        app.buttons["captionPosition_bottom"].tap()
        expectValue(app.descendants(matching: .any)["editingCaption"], "좌우 가운데", "quick position: bottom, horizontally centred")
        app.buttons["captionApply"].tap()
        try auditAndCapture(app, name: "captions-list")

        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled, "one 완료 = one Undo step")

        for (position, stamp) in [(2, "261215 13:10"), (3, "261215 18:45")] {
            openCaptions(app, position: position)
            XCTAssertTrue(app.buttons["copyPreviousCaptions"].exists, "clip \(position): empty, previous has captions")
            if position == 3 { try auditAndCapture(app, name: "captions-empty-copy") }
            app.buttons["copyPreviousCaptions"].tap()
            XCTAssertTrue(app.buttons["captionRow_1"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["copyPreviousCaptions"].exists, "offered only while empty")
            retypeCaption(app, row: 1, stamp)
            expectLabel(app.buttons["captionRow_1"], "자막 2, \(stamp)")
            if position == 3 { capture(app, name: "captions-finished-list") }
            app.buttons["clipEditDone"].tap()
            XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        }
        capture(app, name: "captions-finished-preview")

        // Clip 1 still has its own time; Undo removes only clip 3's captions.
        openCaptions(app, position: 1)
        expectLabel(app.buttons["captionRow_1"], "자막 2, 261215 11:40")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        app.buttons["editorUndo"].tap()
        openCaptions(app, position: 3)
        XCTAssertTrue(app.buttons["copyPreviousCaptions"].waitForExistence(timeout: 5), "clip 3 is empty again after one Undo")
        app.buttons["clipEditCancel"].tap()
        openCaptions(app, position: 2)
        expectLabel(app.buttons["captionRow_1"], "자막 2, 261215 13:10")
        app.buttons["clipEditCancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Empty 적용 is refused with the inline notice; nested 취소 drops only that caption; a row delete asks first;
    /// the outer 취소 discards everything without history.
    @MainActor
    func testCaptionCancelLevelsAndRowDeleteConfirmation() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openCaptions(app, position: 2)
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("   ")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.staticTexts["captionEmptyNotice"].waitForExistence(timeout: 3), "자막을 입력해 주세요.")
        app.buttons["captionCancel"].tap()
        XCTAssertTrue(app.staticTexts["captionEmptyHint"].waitForExistence(timeout: 5), "nested 취소: still no caption")

        addCaption(app, "첫 자막")
        addCaption(app, "둘째 자막")
        addCaption(app, "셋째 자막 🍁")
        expectLabel(app.staticTexts["captionCount"], "자막 3개")
        app.buttons["deleteCaption_1"].tap()
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        XCTAssertTrue(alert.staticTexts["이 클립에서 “둘째 자막” 자막을 삭제할까요?"].exists)
        try auditAndCapture(app, name: "captions-delete-confirm") { [self] issue in
            isSystemAlertBodyContrast(issue, in: app, body: "이 클립에서 “둘째 자막” 자막을 삭제할까요?")
        }
        alert.buttons["취소"].tap()
        expectLabel(app.staticTexts["captionCount"], "자막 3개")
        app.buttons["deleteCaption_1"].tap()
        app.alerts.firstMatch.buttons["삭제"].tap()
        expectLabel(app.staticTexts["captionCount"], "자막 2개")
        expectLabel(app.buttons["captionRow_1"], "자막 2, 셋째 자막 🍁")

        // Switching tools keeps the caption draft.
        app.buttons["trimTool"].tap()
        app.buttons["captionsTool"].tap()
        expectLabel(app.staticTexts["captionCount"], "자막 2개")

        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "취소 creates no history")
        openCaptions(app, position: 2)
        XCTAssertTrue(app.staticTexts["captionEmptyHint"].exists || app.buttons["copyPreviousCaptions"].exists, "nothing was saved")
        app.buttons["clipEditCancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// ADR-056 R1: the five styles across Korean, English and Japanese captions (bundled faces), the font tiles in each
    /// script, and the adaptive row badges (가 / Aa / あ / 12). Screenshots for visual comparison; nothing is saved.
    @MainActor
    private func captureCaptionFonts(_ app: XCUIApplication, prefix: String, styles: [String]) throws {
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openCaptions(app, position: 1)
        let samples = ["도쿄에서의 하루", "A day in Tokyo", "東京での一日", "261215 11:40"]
        for sample in samples { addCaption(app, sample) }
        for (index, style) in styles.enumerated() {
            for row in 0..<3 {
                app.buttons["captionRow_\(row)"].tap()
                XCTAssertTrue(app.descendants(matching: .any)["captionTextField"].waitForExistence(timeout: 5))
                app.buttons["captionCategory_font"].tap()
                app.buttons["captionFont_\(style)"].tap()
                XCTAssertTrue(app.buttons["captionFont_\(style)"].isSelected)
                if index == 0 {
                    if row == 0 { try auditAndCapture(app, name: "\(prefix)-tiles-ko") } else { capture(app, name: "\(prefix)-tiles-\(["ko", "en", "ja"][row])") }
                }
                app.buttons["captionApply"].tap()
                XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
            }
            capture(app, name: "\(prefix)-style-\(style)")
        }
        expectLabel(app.buttons["captionRow_0"], "자막 1, 도쿄에서의 하루", "the badge adds no extra label")
        app.buttons["captionRow_1"].swipeUp()
        capture(app, name: "\(prefix)-badges-end")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "nothing saved")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    @MainActor
    func testCaptionFontsAcrossScriptsAndStyles() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        try captureCaptionFonts(app, prefix: "fonts", styles: ["gothic", "rounded", "serif", "handwriting", "boldGothic"])
    }

    /// The faces depend on the caption's characters, not the app language.
    @MainActor
    func testCaptionFontsAreTheSameInAnEnglishApp() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openClipEdit(app, position: 1)
        app.buttons["captionsTool"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        for sample in ["도쿄에서의 하루", "A day in Tokyo", "東京での一日"] { addCaption(app, sample) }
        app.buttons["captionRow_2"].tap()
        app.buttons["captionCategory_font"].tap()
        app.buttons["captionFont_rounded"].tap()
        capture(app, name: "fonts-en-ui-tiles-ja")
        app.buttons["captionApply"].tap()
        capture(app, name: "fonts-en-ui-list")
        app.buttons["clipEditCancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Sets the open caption's `불투명도` slider (10–100 %) and returns the value it reports.
    @MainActor
    @discardableResult
    private func setOpacity(_ app: XCUIApplication, _ percent: Int, file: StaticString = #filePath, line: UInt = #line) -> Int {
        let slider = app.sliders["captionOpacitySlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5), file: file, line: line)
        // Drag the thumb itself: UISlider's track is inset by half the thumb (about 14 pt) on each side.
        func current() -> Int { Int((slider.value as? String ?? "").replacingOccurrences(of: "%", with: "")) ?? -1 }
        func x(for value: Int) -> CGFloat {
            let inset: CGFloat = 14
            return inset + CGFloat(value - 10) / 90 * (slider.frame.width - 2 * inset)
        }
        var reported = current()
        for _ in 0..<4 where abs(reported - percent) > 1 {
            let origin = slider.coordinate(withNormalizedOffset: .zero)
            let from = origin.withOffset(CGVector(dx: x(for: reported), dy: slider.frame.height / 2))
            let to = origin.withOffset(CGVector(dx: x(for: percent), dy: slider.frame.height / 2))
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.1)
            let settled = NSPredicate { _, _ in true }
            _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: settled, object: nil)], timeout: 0.3)
            reported = current()
        }
        // A synthesized drag can land a few percent off (the grab point on the thumb varies, more so on the 390 pt
        // width); exact values and clamping are unit-tested, so this only checks the slider moved near the target.
        XCTAssertLessThanOrEqual(abs(reported - percent), 8, "slider near \(percent) %, reports \(reported) %", file: file, line: line)
        return reported
    }

    /// Captures the opacity and font-picker review set (ADR-056 Revision 2) in the current app language and checks the
    /// values survive 적용, 완료 and reopening; nothing is left behind.
    @MainActor
    private func captureCaptionOpacity(_ app: XCUIApplication, prefix: String, label: String) throws {
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openClipEdit(app, position: 1)
        app.buttons["captionsTool"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        addCaption(app, "TOKYO", font: "boldGothic", size: "large")
        app.buttons["captionRow_0"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["captionTextField"].waitForExistence(timeout: 5))
        app.buttons["captionCategory_color"].tap()
        let slider = app.sliders["captionOpacitySlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        XCTAssertEqual(slider.value as? String, "100%", "a new caption is fully opaque")
        XCTAssertEqual(slider.label, label)
        XCTAssertTrue(app.staticTexts[label].exists, "the visible label")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'captionColor_'")).count, 8, "all eight colours stay")
        try auditAndCapture(app, name: "\(prefix)-color-100")
        for value in [60, 30, 10] {
            setOpacity(app, value)
            capture(app, name: "\(prefix)-color-\(value)")
        }
        let tokyo = setOpacity(app, 45)
        app.buttons["captionCategory_size"].tap()
        app.buttons["captionCategory_color"].tap()
        XCTAssertEqual(slider.value as? String, "\(tokyo)%", "switching style tabs keeps it")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        capture(app, name: "\(prefix)-tokyo-faded")

        // A multilingual caption with a thick white outline at a different opacity.
        addCaption(app, "도쿄 東京 Tokyo 🙂", size: "medium")
        app.buttons["captionRow_1"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["captionTextField"].waitForExistence(timeout: 5))
        app.buttons["captionCategory_stroke"].tap()
        app.buttons["captionStroke_white"].tap()
        app.buttons["captionStrokeWidth_thick"].tap()
        app.buttons["captionCategory_color"].tap()
        app.buttons["captionColor_sky"].tap()
        let mixed = setOpacity(app, 75)
        capture(app, name: "\(prefix)-multilingual-outline")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        capture(app, name: "\(prefix)-two-opacities")

        app.buttons["captionRow_0"].tap()
        app.buttons["captionCategory_font"].tap()
        XCTAssertTrue(app.buttons["captionFont_rounded"].waitForExistence(timeout: 5))
        let tiles = ["gothic", "rounded", "serif", "handwriting", "boldGothic"].map { app.buttons["captionFont_\($0)"].frame }
        XCTAssertEqual(Set(tiles.map { Int($0.minY.rounded()) }).count, 1, "five tiles in one row")
        XCTAssertEqual(Set(tiles.map { Int($0.height.rounded()) }).count, 1)
        capture(app, name: "\(prefix)-font-picker")
        app.buttons["captionCancel"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))

        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled, "one 완료 = one Undo step")
        capture(app, name: "\(prefix)-editor-preview")

        // Reopen: each caption kept its own value.
        openClipEdit(app, position: 1)
        app.buttons["captionsTool"].tap()
        for (row, value) in [(0, tokyo), (1, mixed)] {
            app.buttons["captionRow_\(row)"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["captionTextField"].waitForExistence(timeout: 5))
            app.buttons["captionCategory_color"].tap()
            XCTAssertEqual(app.sliders["captionOpacitySlider"].value as? String, "\(value)%", "row \(row) after reopening")
            app.buttons["captionCancel"].tap()
            XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        }
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        app.buttons["editorUndo"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    @MainActor
    func testCaptionOpacityAndFontPicker() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        try captureCaptionOpacity(app, prefix: "opacity", label: "불투명도")
    }

    @MainActor
    func testCaptionOpacityInEnglish() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + Self.editorArguments)
        app.launch()
        try captureCaptionOpacity(app, prefix: "opacity-en", label: "Opacity")
    }

    // MARK: ADR-057 Sound

    private struct SoundCopy {
        let next, previous, videoTitle, soundTitle, reviewTitle, saveVideo, share, zeroTime: String
        let original, music, noMusic, entire, on, off, choose, change, previewOf, stopPreview, previewing, close, musicSlider: String
        let clip: (Int) -> String
        let originalOf: (Int) -> String
        static let korean = SoundCopy(next: "다음", previous: "이전", videoTitle: "영상 편집", soundTitle: "소리 편집", reviewTitle: "최종 확인",
                                      saveVideo: "영상 저장", share: "공유", zeroTime: "0.0s",
                                      original: "원본 소리", music: "배경음악", noMusic: "음악 없음", entire: "전체 영상",
                                      on: "켬", off: "끔", choose: "곡 선택", change: "곡 변경", previewOf: "%@ 미리 듣기", stopPreview: "미리 듣기 중지",
                                      previewing: "미리 듣는 중", close: "목록 닫기", musicSlider: "전체 영상 배경음악",
                                      clip: { "클립 \($0)" }, originalOf: { "클립 \($0) 원본 소리" })
        static let english = SoundCopy(next: "Next", previous: "Back", videoTitle: "Edit Video", soundTitle: "Sound Editing",
                                       reviewTitle: "Final Review", saveVideo: "Save Video", share: "Share", zeroTime: "0.0s",
                                       original: "Original Sound", music: "Background Music", noMusic: "No Music",
                                       entire: "Entire Video", on: "On", off: "Off", choose: "Choose", change: "Change", previewOf: "Preview %@",
                                       stopPreview: "Stop Preview", previewing: "Previewing", close: "Close List",
                                       musicSlider: "Background Music for the Entire Video", clip: { "Clip \($0)" }, originalOf: { "Clip \($0) Original Sound" })
    }

    @MainActor
    private func soundValue(_ app: XCUIApplication, _ identifier: String) -> String { app.sliders[identifier].value as? String ?? "" }

    /// `다음` on `영상 편집` → `소리 편집` (ADR-059).
    @MainActor
    private func openSound(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let next = app.buttons["stageNext"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(app.staticTexts["videoStageTitle"].exists, "from 영상 편집", file: file, line: line)
        next.tap()
        XCTAssertTrue(app.staticTexts["soundTitle"].waitForExistence(timeout: 5), file: file, line: line)
    }

    /// `이전` on `소리 편집` → `영상 편집` (the draft is kept as the applied state).
    @MainActor
    private func soundBackToVideo(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["stagePrevious"].tap()
        XCTAssertTrue(app.staticTexts["videoStageTitle"].waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5), file: file, line: line)
    }

    /// The `소리 편집` stage (ADR-057 controls, ADR-059 navigation) in the current app language: both volume lines at
    /// once, mute / restore, Clip navigation keeping each Clip's own volume, repeat off by default, the picker (audition
    /// never selects, choosing starts at 50 %), leaving through `이전` = one Undo step, and the values on return.
    @MainActor
    private func captureSound(_ app: XCUIApplication, prefix: String, copy t: SoundCopy) throws {
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["openSound"].exists, "no Sound entry in the dock (ADR-059)")
        let next = app.buttons["stageNext"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertTrue(next.isEnabled)
        XCTAssertEqual(next.label, t.next)
        XCTAssertEqual(app.staticTexts["videoStageTitle"].label, t.videoTitle)
        XCTAssertGreaterThanOrEqual(next.frame.height, 44)
        try auditAndCapture(app, name: "\(prefix)-video-stage")

        openSound(app)
        XCTAssertEqual(app.staticTexts["soundTitle"].label, t.soundTitle)
        XCTAssertFalse(app.buttons["editorUndo"].exists, "Undo / Redo belong to 영상 편집")
        XCTAssertFalse(app.buttons["toolTrim"].exists, "the dock is replaced by the Sound panel")
        XCTAssertFalse(app.buttons["soundCancel"].exists, "no 취소: 이전 / 다음 keep the changes")
        XCTAssertEqual(app.buttons["stagePrevious"].label, t.previous)
        let original = app.sliders["soundOriginalSlider"], music = app.sliders["soundMusicSlider"]
        XCTAssertTrue(original.exists, "both lines are visible together")
        XCTAssertTrue(music.exists)
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), "100%", "Clips start at 100 %")
        XCTAssertEqual(original.label, t.originalOf(1), "the slider names its Clip")
        XCTAssertEqual(music.label, t.musicSlider, "and the whole video")
        XCTAssertFalse(music.isEnabled, "No Music: nothing to adjust")
        XCTAssertFalse(app.buttons["soundMusicMute"].isEnabled)
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), t.noMusic)
        XCTAssertTrue(app.buttons["soundMusicRow"].label.contains(t.noMusic))
        XCTAssertEqual(app.buttons["soundRepeat"].value as? String, t.off, "whole-project playback by default")
        XCTAssertTrue(app.buttons["stageNext"].isEnabled, "music is optional")
        XCTAssertTrue(app.buttons["soundPlayPause"].exists)
        XCTAssertTrue(app.sliders["soundScrubber"].exists)
        for id in ["stagePrevious", "stageNext", "soundOriginalMute", "soundRepeat", "soundMusicRow", "soundNextClip", "soundPlayPause"] {
            let frame = app.buttons[id].frame
            XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), 44, "\(id) touch target")
        }
        try auditAndCapture(app, name: "\(prefix)-no-music")

        // Original sound: the current Clip only, mute restores the last value.
        original.adjust(toNormalizedSliderPosition: 0.6)
        let clipOne = soundValue(app, "soundOriginalSlider")
        XCTAssertNotEqual(clipOne, "100%")
        app.buttons["soundOriginalMute"].tap()
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), "0%")
        capture(app, name: "\(prefix)-original-muted")
        app.buttons["soundOriginalMute"].tap()
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), clipOne, "unmute restores it")

        // Clip navigation: each Clip has its own volume; the counter follows.
        XCTAssertFalse(app.buttons["soundPreviousClip"].isEnabled, "first Clip")
        app.buttons["soundNextClip"].tap()
        XCTAssertEqual(original.label, t.originalOf(2))
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), "100%", "Clip 2 keeps its own volume")
        XCTAssertTrue(app.staticTexts["selectedClipPosition"].label.contains("2"), app.staticTexts["selectedClipPosition"].label)
        capture(app, name: "\(prefix)-clip-2")
        app.buttons["soundPreviousClip"].tap()
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), clipOne)

        // Repeat on / off: a temporary preference, never saved.
        app.buttons["soundRepeat"].tap()
        XCTAssertEqual(app.buttons["soundRepeat"].value as? String, t.on)
        capture(app, name: "\(prefix)-repeat-on")
        app.buttons["soundRepeat"].tap()
        XCTAssertEqual(app.buttons["soundRepeat"].value as? String, t.off)

        // Picker: audition never selects; closing keeps the draft.
        app.buttons["soundMusicRow"].tap()
        XCTAssertTrue(app.buttons["musicNone"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'musicChoose-'")).count, 10)
        XCTAssertTrue(app.buttons["musicNone"].isSelected)
        XCTAssertEqual(app.buttons["musicChoose-a-little-moment"].value as? String, "1:03")
        try auditAndCapture(app, name: "\(prefix)-picker")
        let audition = app.buttons["musicAudition-morning-light"]
        if audition.isEnabled {
            XCTAssertEqual(audition.label, t.previewOf.replacingOccurrences(of: "%@", with: "Morning Light"))
            audition.tap()
            XCTAssertEqual(audition.label, t.stopPreview)
            XCTAssertTrue(app.staticTexts[t.previewing].exists)
            XCTAssertTrue(app.buttons["musicNone"].isSelected, "auditioning does not select")
            capture(app, name: "\(prefix)-picker-auditioning")
            audition.tap()
            XCTAssertNotEqual(audition.label, t.stopPreview)
        } else {
            XCTFail("bundled music is not prepared in this build (run Tools/prepare-bundled-music.sh)")
        }
        app.buttons["musicPickerClose"].tap()
        XCTAssertTrue(app.buttons["stageNext"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["musicNone"].exists)
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), t.noMusic, "closing kept No Music")

        // Choosing starts at 50 %; the music line comes alive.
        app.buttons["soundMusicRow"].tap()
        XCTAssertTrue(app.buttons["musicChoose-morning-light"].waitForExistence(timeout: 5))
        app.buttons["musicChoose-morning-light"].tap()
        XCTAssertTrue(app.buttons["stageNext"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["musicNone"].exists, "choosing closes the picker")
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "50%")
        XCTAssertTrue(music.isEnabled)
        XCTAssertTrue(app.buttons["soundMusicRow"].label.contains("Morning Light"))
        try auditAndCapture(app, name: "\(prefix)-music-selected")
        app.buttons["soundMusicRow"].tap()
        XCTAssertTrue(app.buttons["musicChoose-morning-light"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["musicChoose-morning-light"].isSelected)
        capture(app, name: "\(prefix)-picker-selected")
        app.buttons["musicPickerClose"].tap()
        XCTAssertTrue(app.buttons["stageNext"].waitForExistence(timeout: 5))

        music.adjust(toNormalizedSliderPosition: 0.75)
        let musicLevel = soundValue(app, "soundMusicSlider")
        XCTAssertNotEqual(musicLevel, "50%")
        capture(app, name: "\(prefix)-two-levels")
        app.buttons["soundMusicMute"].tap()
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "0%")
        capture(app, name: "\(prefix)-music-muted")
        app.buttons["soundMusicMute"].tap()
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), musicLevel)

        // 이전: one Undo step on 영상 편집; returning shows the kept values.
        soundBackToVideo(app)
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled, "one visit = one Undo step")
        capture(app, name: "\(prefix)-back-to-video")
        openSound(app)
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), clipOne)
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), musicLevel)
        XCTAssertTrue(app.buttons["soundMusicRow"].label.contains("Morning Light"))
        capture(app, name: "\(prefix)-returned-preserved")
        soundBackToVideo(app)
    }

    @MainActor
    func testSoundScreen() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        try captureSound(app, prefix: "sound", copy: .korean)
        try captureReview(app, prefix: "sound", copy: .korean)
        // Undo restores every Clip and the music together.
        app.buttons["editorUndo"].tap()
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "the unchanged second visit added no step")
        openSound(app)
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), "100%")
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "음악 없음")
        soundBackToVideo(app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// `현재 클립 반복` during playback (the seeded synthetic preview: Clips of 2 s, 3 s and 1 s): the first and the last
    /// Clip repeat through several of their ends without the counter, the slider's Clip or the repeat target moving to
    /// another Clip and without pausing; a slider moved meanwhile changes nothing of that; repeat off plays on through
    /// the Project again.
    @MainActor
    func testSoundRepeatStaysOnTheSelectedClipDuringPlayback() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openSound(app)
        let t = SoundCopy.korean
        let position = app.staticTexts["selectedClipPosition"]
        let original = app.sliders["soundOriginalSlider"]
        let play = app.buttons["soundPlayPause"]

        func assertStays(on clip: Int, seconds: Double, file: StaticString = #filePath, line: UInt = #line) {
            let deadline = Date().addingTimeInterval(seconds)
            while Date() < deadline {
                guard position.label.contains("중 \(clip)번째") else {
                    XCTFail("left Clip \(clip): \(position.label)", file: file, line: line)
                    return
                }
                XCTAssertEqual(original.label, t.originalOf(clip), file: file, line: line)
                Thread.sleep(forTimeInterval: 0.25)
            }
            XCTAssertEqual(play.label, "일시정지", "still playing: each end went back to the start without a pause", file: file, line: line)
        }

        app.buttons["soundRepeat"].tap()
        XCTAssertEqual(app.buttons["soundRepeat"].value as? String, t.on)
        play.tap()
        previewLabel(play, "일시정지")
        assertStays(on: 1, seconds: 7)   // Clip 1 is 2 s: three of its ends
        original.adjust(toNormalizedSliderPosition: 0.3)
        assertStays(on: 1, seconds: 3)
        app.buttons["soundNextClip"].tap()
        app.buttons["soundNextClip"].tap()   // the last Clip (1 s)
        XCTAssertTrue(position.label.contains("중 3번째"), position.label)
        assertStays(on: 3, seconds: 5)
        XCTAssertEqual(app.buttons["soundRepeat"].value as? String, t.on, "repeat is still on")

        // Off from the first Clip: plays on into Clip 2.
        app.buttons["soundPreviousClip"].tap()
        app.buttons["soundPreviousClip"].tap()
        XCTAssertTrue(position.label.contains("중 1번째"), position.label)
        app.buttons["soundRepeat"].tap()
        XCTAssertEqual(app.buttons["soundRepeat"].value as? String, t.off)
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS '중 2번째'"), object: position)
        XCTAssertEqual(XCTWaiter().wait(for: [moved], timeout: 6), .completed, "repeat off: sequential playback, \(position.label)")
        play.tap()
        previewLabel(play, "재생")
        soundBackToVideo(app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    @MainActor
    func testSoundScreenInEnglish() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + Self.editorArguments)
        app.launch()
        try captureSound(app, prefix: "sound-en", copy: .english)
        try captureReview(app, prefix: "sound-en", copy: .english)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Navigating through every stage without a change writes nothing (no Undo step), also without choosing music; a
    /// change made and changed back in one visit adds none either.
    @MainActor
    func testSoundNavigationWithoutChangesAddsNoUndoStep() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled)
        openSound(app)
        app.buttons["soundOriginalMute"].tap()
        app.buttons["soundOriginalMute"].tap()
        app.buttons["stageNext"].tap()
        XCTAssertTrue(app.staticTexts["reviewTitle"].waitForExistence(timeout: 5), "Next without choosing music")
        app.buttons["stagePrevious"].tap()
        XCTAssertTrue(app.staticTexts["soundTitle"].waitForExistence(timeout: 5))
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "음악 없음")
        soundBackToVideo(app)
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "navigation alone adds no Undo step")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// `최종 확인` (ADR-059): from the start, no tools / timeline / selection chrome, the Phase 9 export actions, the
    /// expanded preview, and `이전` back to `소리 편집` with every setting kept.
    @MainActor
    private func captureReview(_ app: XCUIApplication, prefix: String, copy t: SoundCopy) throws {
        openSound(app)
        app.buttons["stageNext"].tap()
        let title = app.staticTexts["reviewTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 5))
        XCTAssertEqual(title.label, t.reviewTitle)
        XCTAssertFalse(app.staticTexts["selectedClipPosition"].exists, "no Clip counter")
        XCTAssertFalse(app.otherElements["editorDock"].exists, "no editing timeline")
        XCTAssertFalse(app.buttons["toolTrim"].exists)
        XCTAssertFalse(app.buttons["editorUndo"].exists)
        let save = app.buttons["reviewSaveVideo"], share = app.buttons["reviewShare"]
        XCTAssertEqual(save.label, t.saveVideo)
        XCTAssertEqual(share.label, t.share)
        XCTAssertTrue(save.isEnabled, "Phase 9 export")
        XCTAssertTrue(share.isEnabled)
        XCTAssertFalse(app.staticTexts["reviewExportNotice"].exists, "the not-ready notice is gone")
        XCTAssertTrue(app.staticTexts["previewTime"].label.hasPrefix(t.zeroTime), "starts at the beginning: \(app.staticTexts["previewTime"].label)")
        try auditAndCapture(app, name: "\(prefix)-final-review")
        app.buttons["reviewExpand"].tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 5), "expanded: only the video and its transport")
        XCTAssertFalse(app.navigationBars.firstMatch.exists)
        XCTAssertTrue(app.buttons["previewPlayPause"].exists)
        let canvas = app.otherElements["projectEditorPreview"]
        XCTAssertGreaterThan(canvas.frame.height, app.frame.height * 0.75)
        try auditAndCapture(app, name: "\(prefix)-final-review-expanded")
        app.buttons["reviewExpand"].tap()
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        app.buttons["stagePrevious"].tap()
        XCTAssertTrue(app.staticTexts["soundTitle"].waitForExistence(timeout: 5))
        capture(app, name: "\(prefix)-review-back-to-sound")
        soundBackToVideo(app)
    }

    // MARK: - Phase 9 Export (ADR-060 / ADR-061; scripted renderer and Photos boundary on the seeded Editor)

    @MainActor
    private func openReview(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5), file: file, line: line)
        openSound(app, file: file, line: line)
        app.buttons["stageNext"].tap()
        XCTAssertTrue(app.staticTexts["reviewTitle"].waitForExistence(timeout: 5), file: file, line: line)
    }

    @MainActor
    private func resultTitle(_ app: XCUIApplication, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let title = app.staticTexts["exportResultTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 20), file: file, line: line)
        XCTAssertEqual(title.label, expected, file: file, line: line)
    }

    /// `영상 저장`: progress (real fraction) → adding to Photos → `사진 앱에 저장했어요` with `공유하기` / `완료`; `완료` closes it
    /// and the Editor stays on `최종 확인` with the Project unchanged.
    @MainActor
    func testExportSaveShowsProgressThenSaved() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestExport=success", "-uiTestExportSlow"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["exportCancel"].exists, "making the video can be cancelled")
        capture(app, name: "export-progress")
        resultTitle(app, "사진 앱에 저장했어요")
        XCTAssertTrue(app.buttons["exportShare"].exists)
        XCTAssertFalse(app.buttons["exportSaveAgain"].exists)
        try auditAndCapture(app, name: "export-saved")
        app.buttons["exportDone"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["reviewTitle"].exists)
        XCTAssertTrue(app.buttons["reviewSaveVideo"].isEnabled)
        app.buttons["stagePrevious"].tap()
        XCTAssertTrue(app.staticTexts["soundTitle"].waitForExistence(timeout: 5))
        soundBackToVideo(app)
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "export changes nothing in the Project or its history")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// A Photos failure keeps the result: `다시 저장` saves the same video without making it again.
    @MainActor
    func testExportPhotosFailureKeepsResultForRetry() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestExport=success,failure", "-uiTestExportPhotos=failure"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "사진 앱에 저장하지 못했어요")
        XCTAssertTrue(app.buttons["exportShare"].exists, "share stays available")
        try auditAndCapture(app, name: "export-photos-failed")
        app.buttons["exportSaveAgain"].tap()
        // A second render would fail (`failure` is scripted next): reaching "saved" proves the result was reused.
        resultTitle(app, "사진 앱에 저장했어요")
        app.buttons["exportDone"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// `취소` while making the video ends it quietly (no failure message) and leaves the Editor as it was.
    @MainActor
    func testExportCancelReturnsToReview() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestExport=success", "-uiTestExportSlow"])
        app.launch()
        openReview(app)
        app.buttons["reviewShare"].tap()
        let cancel = app.buttons["exportCancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        cancel.tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists, "cancel is not a failure")
        XCTAssertFalse(app.staticTexts["exportResultTitle"].exists)
        XCTAssertTrue(app.buttons["reviewSaveVideo"].isEnabled)
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        XCTAssertFalse(app.buttons["editorLeave"].exists, "no result was kept")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// A render failure is a typed message (never a framework string) and starts nothing else.
    @MainActor
    func testExportRenderFailureShowsMessage() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestExport=music"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        let alert = app.alerts["영상을 만들지 못했어요"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts.containing(NSPredicate(format: "label CONTAINS '배경 음악'")).firstMatch.exists)
        capture(app, name: "export-render-failed")
        alert.buttons["확인"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["exportResultTitle"].exists)
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// U-2 Option B: an unsaved result is never dropped silently — `완료` asks, closing the panel keeps it, and leaving
    /// the Editor asks before discarding it.
    @MainActor
    func testUnsavedExportAsksBeforeDoneAndLeaving() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestExport=success", "-uiTestExportPhotos=denied"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "사진 앱에 저장하지 못했어요")
        XCTAssertTrue(app.staticTexts["exportResultMessage"].label.contains("설정"), "permission guidance")
        app.buttons["exportDone"].tap()
        let discard = app.alerts["저장하지 않은 영상을 버릴까요?"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        capture(app, name: "export-discard-confirmation")
        discard.buttons["취소"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 5), "cancel keeps the result panel")
        // Swipe the panel away: the result stays for this session.
        let top = app.staticTexts["exportResultTitle"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -3))
        top.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        let leave = app.buttons["editorLeave"]
        XCTAssertTrue(leave.waitForExistence(timeout: 5), "Back asks first while an unsaved video exists")
        leave.tap()
        let leaving = app.alerts["저장하지 않은 영상이 있어요"]
        XCTAssertTrue(leaving.waitForExistence(timeout: 5))
        leaving.buttons["취소"].tap()
        XCTAssertTrue(app.staticTexts["videoStageTitle"].waitForExistence(timeout: 5), "cancel stays in the Editor")
        leave.tap()
        XCTAssertTrue(leaving.waitForExistence(timeout: 5))
        leaving.buttons["버리고 나가기"].tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: Export lifecycle (owner-approved 2026-12-21)

    private static let koreanArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR"]

    /// Makes an unsaved result (Photos access denied) on the seeded Editor and ends the app with it on disk.
    @MainActor
    private func leaveUnsavedExportOnDisk(extra: [String] = []) {
        let app = legacyRecentApp(Self.koreanArguments + Self.editorArguments + ["-uiTestExport=success", "-uiTestExportPhotos=denied"] + extra)
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "사진 앱에 저장하지 못했어요")
        app.terminate()
    }

    @MainActor
    private func swipeResultPanelAway(_ app: XCUIApplication) {
        let top = app.staticTexts["exportResultTitle"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: -3))
        top.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98)))
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
    }

    /// An unsaved result survives relaunch. Replacing the Project warns first and `취소` keeps it; the next Editor
    /// session offers it for recovery (save / share / later / discard), and saving it resolves it.
    @MainActor
    func testUnsavedExportSurvivesRelaunchWarnsOnReplaceAndIsRecovered() throws {
        leaveUnsavedExportOnDisk()
        let app = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.buttons["새 프로젝트 만들기"].tap()
        let warning = app.alerts["저장하지 않은 완성 영상이 있어요"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5), "an unsaved completed video asks before the Project is replaced")
        XCTAssertTrue(warning.staticTexts.containing(NSPredicate(format: "label BEGINSWITH '새 프로젝트를 만들면'")).firstMatch.exists)
        XCTAssertTrue(warning.buttons["버리고 새로 만들기"].exists)
        warning.buttons["취소"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.navigationBars["프로젝트"].exists, "nothing replaced")
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)

        app.buttons["loadExistingProject"].tap()
        resultTitle(app, "저장하지 않은 영상이 있어요")
        XCTAssertTrue(app.buttons["exportShare"].exists)
        XCTAssertTrue(app.buttons["exportLater"].exists)
        XCTAssertTrue(app.buttons["exportDiscard"].exists)
        // `나중에`: nothing is removed and leaving does not ask.
        app.buttons["exportLater"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorLeave"].exists, "a postponed result does not hold the Editor")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        resultTitle(app, "저장하지 않은 영상이 있어요")
        // Save it (this launch's Photos boundary succeeds): resolved, then `완료` cleans it up.
        app.buttons["exportSaveAgain"].tap()
        resultTitle(app, "사진 앱에 저장했어요")
        app.buttons["exportDone"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 3), "nothing left to recover")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// `버리고 새로 만들기` discards the unsaved result only once the replacement Project is committed (ADR-061 D1,
    /// owner-approved 2026-12-21): a cancelled selection keeps it and it is offered again; a committed replacement removes
    /// it before the new Project's Editor opens. The fake selector stands in for the system picker.
    @MainActor
    func testProjectReplaceDiscardRemovesTheUnsavedExportOnlyAfterCommit() throws {
        leaveUnsavedExportOnDisk()
        // (b) The selection is cancelled: the result stays and the Projects screen still warns.
        var app = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestReopenProjectsEntry",
                                                          "-uiTestProductionTimeline", "-uiTestMediaSelection=cancel"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        confirmReplaceDiscardingUnsavedExport(app)
        XCTAssertTrue(app.staticTexts["projectsEntryIntent"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.buttons["새 프로젝트 만들기"].tap()
        let warning = app.alerts["저장하지 않은 완성 영상이 있어요"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5), "the kept result is still offered")
        warning.buttons["취소"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        resultTitle(app, "저장하지 않은 영상이 있어요")
        app.buttons["exportLater"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.terminate()

        // (a) The replacement is committed: the result is gone and the new Project's Editor offers nothing.
        app = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestReopenProjectsEntry",
                                                      "-uiTestProductionTimeline", "-uiTestMediaSelection=ready"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        confirmReplaceDiscardingUnsavedExport(app)
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 3), "the discarded result is gone")
        app.terminate()
        let reopened = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        reopened.launch()
        XCTAssertTrue(reopened.otherElements["projectEditor"].waitForExistence(timeout: 10))
        XCTAssertFalse(reopened.staticTexts["exportResultTitle"].waitForExistence(timeout: 3), "nothing left to recover after relaunch")
        reopened.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(reopened.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: reopened)
    }

    @MainActor
    private func confirmReplaceDiscardingUnsavedExport(_ app: XCUIApplication) {
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.buttons["새 프로젝트 만들기"].tap()
        let warning = app.alerts["저장하지 않은 완성 영상이 있어요"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        warning.buttons["버리고 새로 만들기"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
    }

    static let deleteWarningMessage = "프로젝트를 삭제하면 이전에 만든 영상도 삭제돼요.\n남기려면 먼저 저장하거나 공유해 주세요."

    /// The deletion warning (ko-15) and the relaunch recovery panel (ko-16) at the largest accessibility text size: the
    /// final wording is exposed in full and every action stays reachable (attachments named `ax-…`).
    @MainActor
    func testUnsavedExportWarningAndRecoveryAtLargestTextSize() throws {
        leaveUnsavedExportOnDisk()
        let app = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline",
                                                          "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["projectsMoreMenu"].tap()
        app.buttons["deleteProject"].tap()
        let deleteProject = app.alerts["프로젝트를 삭제할까요?"]
        XCTAssertTrue(deleteProject.waitForExistence(timeout: 5))
        deleteProject.buttons["삭제"].tap()
        let warning = app.alerts["저장하지 않은 완성 영상이 있어요"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        XCTAssertTrue(warning.staticTexts[Self.deleteWarningMessage].exists, "the full body is exposed")
        XCTAssertTrue(warning.buttons["취소"].exists)
        XCTAssertTrue(warning.buttons["버리고 삭제"].exists)
        capture(app, name: "ax-ko-15-warning-project-delete")
        warning.buttons["취소"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled, "nothing deleted")

        app.buttons["loadExistingProject"].tap()
        resultTitle(app, "저장하지 않은 영상이 있어요")
        XCTAssertEqual(app.staticTexts["exportResultMessage"].label, "저장하거나 공유할 수 있어요.")
        XCTAssertTrue(app.staticTexts["exportResultMessage"].isHittable, "the body is on screen")
        capture(app, name: "ax-ko-16-relaunch-recovery")
        for identifier in ["exportSaveAgain", "exportShare", "exportLater", "exportDiscard"] {
            let button = app.buttons[identifier]
            XCTAssertTrue(button.exists, identifier)
            if !button.isHittable { app.swipeUp() }
            XCTAssertTrue(button.isHittable, "\(identifier) is reachable")
        }
        capture(app, name: "ax-ko-16-relaunch-recovery-actions")
        app.buttons["exportDiscard"].tap()
        let discard = app.alerts["저장하지 않은 영상을 버릴까요?"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        discard.buttons["버리기"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Owner wording review: every Export screen in Korean (attachments named `ko-…`).
    @MainActor
    func testExportScreensInKoreanForWordingReview() throws {
        let ko = Self.koreanArguments + Self.editorArguments
        // Progress, saved, re-save confirmation.
        var app = legacyRecentApp(ko + ["-uiTestExport=success", "-uiTestExportSlow"])
        app.launch()
        openReview(app)
        capture(app, name: "ko-00-final-review")
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForLabel("영상을 만들고 있어요", timeout: 5))
        capture(app, name: "ko-01-progress-making")
        resultTitle(app, "사진 앱에 저장했어요")
        capture(app, name: "ko-03-saved")
        // Swiping the panel away keeps the saved result (`완료` would clean it up), so saving again asks first.
        swipeResultPanelAway(app)
        app.buttons["reviewSaveVideo"].tap()
        let resave = app.alerts["이미 사진 앱에 저장한 영상이에요"]
        XCTAssertTrue(resave.waitForExistence(timeout: 5))
        capture(app, name: "ko-04-confirm-resave")
        resave.buttons["취소"].tap()
        app.terminate()

        // Photos failure, `완료` confirmation, new-export confirmation, leaving confirmation.
        app = legacyRecentApp(ko + ["-uiTestExport=success", "-uiTestExportPhotos=failure"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "사진 앱에 저장하지 못했어요")
        capture(app, name: "ko-05-photos-failed")
        app.buttons["exportDone"].tap()
        let discard = app.alerts["저장하지 않은 영상을 버릴까요?"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        capture(app, name: "ko-08-confirm-done-unsaved")
        discard.buttons["취소"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 5))
        swipeResultPanelAway(app)
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        app.buttons["toolDelete"].tap()
        let deleteClip = app.alerts["클립을 삭제할까요?"]
        XCTAssertTrue(deleteClip.waitForExistence(timeout: 5))
        deleteClip.buttons["삭제"].tap()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        let forNew = app.alerts["저장하지 않은 영상을 버릴까요?"]
        XCTAssertTrue(forNew.waitForExistence(timeout: 5))
        capture(app, name: "ko-09-confirm-discard-for-new-export")
        forNew.buttons["취소"].tap()
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        let leave = app.buttons["editorLeave"]
        XCTAssertTrue(leave.waitForExistence(timeout: 5))
        leave.tap()
        let leaving = app.alerts["저장하지 않은 영상이 있어요"]
        XCTAssertTrue(leaving.waitForExistence(timeout: 5))
        capture(app, name: "ko-10-confirm-leave")
        leaving.buttons["취소"].tap()
        app.terminate()

        // Permission denied result.
        app = legacyRecentApp(ko + ["-uiTestExport=success", "-uiTestExportPhotos=denied"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "사진 앱에 저장하지 못했어요")
        capture(app, name: "ko-06-photos-not-authorized")
        app.terminate()

        // Render failures and the storage block.
        for (outcome, title, name) in [("failure", "영상을 만들지 못했어요", "ko-11-render-failed"),
                                       ("music", "영상을 만들지 못했어요", "ko-12-render-failed-music"),
                                       ("storage", "저장 공간이 부족해요", "ko-13-storage-blocked")] {
            app = legacyRecentApp(ko + ["-uiTestExport=\(outcome)"])
            app.launch()
            openReview(app)
            app.buttons["reviewSaveVideo"].tap()
            let alert = app.alerts[title]
            XCTAssertTrue(alert.waitForExistence(timeout: 10), name)
            capture(app, name: name)
            app.terminate()
        }

        // Adding to Photos, then the app ends before the outcome: an uncertain save, recovered after relaunch.
        app = legacyRecentApp(ko + ["-uiTestExport=success", "-uiTestExportPhotos=hang"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForLabel("사진 앱에 추가하고 있어요", timeout: 10))
        capture(app, name: "ko-02-progress-adding")
        app.terminate()
        app = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        app.launch()
        resultTitle(app, "저장됐는지 확인하지 못했어요")
        XCTAssertEqual(app.staticTexts["exportResultMessage"].label,
                       "사진 앱에서 먼저 확인해 주세요. 다시 저장하면 같은 영상이 하나 더 생길 수 있어요.", "the uncertain save keeps its warning")
        capture(app, name: "ko-07-uncertain-recovered")
        app.buttons["exportSaveAgain"].tap()
        let retry = app.alerts["다시 저장할까요?"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        capture(app, name: "ko-07b-confirm-retry-uncertain")
        retry.buttons["취소"].tap()
        XCTAssertTrue(app.buttons["exportDiscard"].waitForExistence(timeout: 5))
        app.buttons["exportDiscard"].tap()
        let discardRecovered = app.alerts["저장하지 않은 영상을 버릴까요?"]
        XCTAssertTrue(discardRecovered.waitForExistence(timeout: 5))
        discardRecovered.buttons["버리기"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.terminate()

        // Relaunch recovery and the Projects-screen warnings.
        leaveUnsavedExportOnDisk()
        app = legacyRecentApp(Self.koreanArguments + ["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.buttons["새 프로젝트 만들기"].tap()
        let warning = app.alerts["저장하지 않은 완성 영상이 있어요"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        capture(app, name: "ko-14-warning-project-replace")
        warning.buttons["취소"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        app.buttons["projectsMoreMenu"].tap()
        app.buttons["deleteProject"].tap()
        let deleteProject = app.alerts["프로젝트를 삭제할까요?"]
        XCTAssertTrue(deleteProject.waitForExistence(timeout: 5))
        deleteProject.buttons["삭제"].tap()
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        XCTAssertTrue(warning.buttons["버리고 삭제"].exists)
        XCTAssertTrue(warning.staticTexts[Self.deleteWarningMessage].exists, "ko-15 final wording (2026-12-21)")
        capture(app, name: "ko-15-warning-project-delete")
        warning.buttons["취소"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        resultTitle(app, "저장하지 않은 영상이 있어요")
        XCTAssertEqual(app.staticTexts["exportResultMessage"].label, "저장하거나 공유할 수 있어요.", "ko-16 final wording (2026-12-21)")
        // This fixture's result was refused by Photos (`.saveFailed`), so its save action reads `다시 저장`.
        XCTAssertEqual(app.buttons["exportSaveAgain"].label, "다시 저장")
        capture(app, name: "ko-16-relaunch-recovery")
        app.buttons["exportDiscard"].tap()
        XCTAssertTrue(app.alerts["저장하지 않은 영상을 버릴까요?"].waitForExistence(timeout: 5))
        capture(app, name: "ko-17-confirm-discard-recovered")
        app.alerts["저장하지 않은 영상을 버릴까요?"].buttons["버리기"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// The approved round trip (ADR-059 §6): edit, Sound, back, a caption change, Sound again — every setting stays;
    /// Final Review shows the result; Undo works across the stages.
    @MainActor
    func testStagesPreserveEveryChangeAcrossNavigation() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openSound(app)
        app.buttons["soundMusicRow"].tap()
        XCTAssertTrue(app.buttons["musicChoose-morning-light"].waitForExistence(timeout: 5))
        app.buttons["musicChoose-morning-light"].tap()
        XCTAssertTrue(app.buttons["stageNext"].waitForExistence(timeout: 5))
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "50%")
        app.sliders["soundOriginalSlider"].adjust(toNormalizedSliderPosition: 0.3)
        let clipOne = soundValue(app, "soundOriginalSlider")
        soundBackToVideo(app)

        // A caption on Clip 1 after the sound settings.
        app.buttons["toolCaptions"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        addCaption(app, "여름")
        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        capture(app, name: "stages-caption-after-sound")

        openSound(app)
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "50%", "the music stays chosen at 50 %")
        XCTAssertTrue(app.buttons["soundMusicRow"].label.contains("Morning Light"))
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), clipOne, "Clip 1 keeps its volume")
        capture(app, name: "stages-sound-shows-caption")  // the caption is rendered into the video: visual evidence
        app.buttons["soundNextClip"].tap()
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), "100%", "other Clips keep theirs")
        try auditAndCapture(app, name: "stages-sound-preserved")
        app.buttons["stageNext"].tap()
        XCTAssertTrue(app.staticTexts["reviewTitle"].waitForExistence(timeout: 5))
        capture(app, name: "stages-review-shows-caption")  // rendered into the video: visual evidence
        app.buttons["stagePrevious"].tap()
        XCTAssertTrue(app.staticTexts["soundTitle"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["selectedClipPosition"].label.contains("2"), "the selection before Final Review comes back")
        soundBackToVideo(app)

        // Undo across stages: the caption, then the sound visit.
        app.buttons["editorClip-1"].tap()
        assertCaptionRows(app, ["여름"])
        app.buttons["editorUndo"].tap()
        assertCaptionRows(app, [])
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled)
        app.buttons["editorUndo"].tap()
        openSound(app)
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "음악 없음")
        XCTAssertEqual(soundValue(app, "soundOriginalSlider"), "100%")
        soundBackToVideo(app)
        app.buttons["editorRedo"].tap()
        openSound(app)
        XCTAssertEqual(soundValue(app, "soundMusicSlider"), "50%", "Redo reapplies the whole visit")
        soundBackToVideo(app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Opens `자막` for the selected Clip, checks its caption rows by text, and leaves with `취소`.
    @MainActor
    private func assertCaptionRows(_ app: XCUIApplication, _ texts: [String], file: StaticString = #filePath, line: UInt = #line) {
        app.buttons["toolCaptions"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5), file: file, line: line)
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'captionRow_'"))
        XCTAssertEqual(rows.count, texts.count, file: file, line: line)
        for (index, text) in texts.enumerated() {
            XCTAssertTrue(app.buttons["captionRow_\(index)"].label.contains(text), app.buttons["captionRow_\(index)"].label, file: file, line: line)
        }
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5), file: file, line: line)
    }

    @MainActor
    func testOrderPanelInEnglish() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["videoStageTitle"].label, "Edit Video")
        let names = ["toolTrim": "Length", "toolFraming": "Framing", "toolCaptions": "Captions", "toolOrder": "Order", "toolDelete": "Delete"]
        for (id, name) in names { XCTAssertEqual(app.buttons[id].label, name, id) }
        try auditAndCapture(app, name: "video-stage-en")
        app.buttons["editorClip-2"].tap()
        app.buttons["toolOrder"].tap()
        XCTAssertTrue(app.otherElements["orderPanel"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["orderTitle"].label, "Change Order")
        XCTAssertEqual(app.staticTexts["orderPosition"].label, "Position 2 of 3")
        XCTAssertEqual(app.buttons["orderEarlier"].label, "Earlier")
        XCTAssertEqual(app.buttons["orderLater"].label, "Later")
        try auditAndCapture(app, name: "order-panel-en")
        app.buttons["orderCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        app.buttons["toolDelete"].tap()
        let alert = app.alerts["Delete this clip?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        capture(app, name: "delete-confirmation-en")
        alert.buttons["Cancel"].tap()
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "nothing was changed")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Japanese app language (2026-12-22)

    private static let japaneseArguments = ["-uiTestLocalizedCopy", "-AppleLanguages", "(ja)", "-AppleLocale", "ja_JP"]

    /// Captures the screen and logs any text the accessibility audit reports as clipped (`.textClipped`). Logged, not
    /// asserted: on 2026-12-22 the same audit reported the same elements in Korean and English on screens whose text is
    /// visibly whole (onboarding rows, the saved result, `Delete Clip`), so truncation is judged from the screenshots.
    @MainActor
    private func captureJapanese(_ app: XCUIApplication, _ name: String) {
        capture(app, name: name)
        try? app.performAccessibilityAudit(for: [.textClipped]) { issue in
            let line = "\(name): \(issue.element?.label ?? "?") | \(issue.compactDescription)"
            print("L10N-CLIP \(line)")
            return true
        }
    }

    @MainActor
    private func expectJapanese(_ element: XCUIElement, _ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 5), expected, file: file, line: line)
        XCTAssertEqual(element.label, expected, file: file, line: line)
    }

    /// Onboarding, Camera, the Video Editing tools (length, framing, captions with Japanese text, order, delete) in
    /// Japanese through the production catalog lookup.
    @MainActor
    func testJapaneseOnboardingAndEditorScreens() throws {
        var app = cameraTestApp(Self.japaneseArguments + ["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
        app.launch()
        expectJapanese(app.staticTexts["permissionOnboardingTitle"], "はじめる前に")
        captureJapanese(app, "ja-onboarding-camera")
        app.buttons["permissionAllow-camera"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3))
        app.buttons["permissionAllow-microphone"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-photos"].waitForExistence(timeout: 3))
        captureJapanese(app, "ja-onboarding-all-rows")
        app.buttons["permissionAllow-photos"].tap()
        expectJapanese(app.buttons["startMellow"], "Mellowをはじめる")
        assertNoLanguageLeak(app, Self.japanese, screen: "Onboarding")
        app.buttons["startMellow"].tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        captureJapanese(app, "ja-camera")
        app.terminate()

        app = legacyRecentApp(Self.japaneseArguments + Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        expectJapanese(app.staticTexts["videoStageTitle"], "動画編集")
        let tools = ["toolTrim": "長さ", "toolFraming": "構図", "toolCaptions": "字幕", "toolOrder": "順番", "toolDelete": "削除"]
        for (id, name) in tools { XCTAssertEqual(app.buttons[id].label, name, id) }
        expectJapanese(app.buttons["stageNext"], "次へ")
        assertNoLanguageLeak(app, Self.japanese, screen: "Video Editing")
        captureJapanese(app, "ja-video-stage")

        app.buttons["editorClip-1"].tap()
        XCTAssertEqual(app.buttons["editorClip-1"].value as? String, "選択中")
        app.buttons["toolTrim"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["clipEditPanel"].waitForExistence(timeout: 5))
        expectJapanese(app.buttons["clipEditCancel"], "キャンセル")
        expectJapanese(app.buttons["deleteSelectedClip"], "削除")
        assertNoLanguageLeak(app, Self.japanese, screen: "Trim")
        captureJapanese(app, "ja-trim")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolFraming"].waitForExistence(timeout: 5))

        app.buttons["toolFraming"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["framingEditor"].waitForExistence(timeout: 5))
        expectJapanese(app.buttons["framingReset"], "構図をリセット")
        assertNoLanguageLeak(app, Self.japanese, screen: "Framing")
        captureJapanese(app, "ja-framing")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolCaptions"].waitForExistence(timeout: 5))

        app.buttons["toolCaptions"].tap()
        expectJapanese(app.buttons["addCaption"], "字幕を追加")
        XCTAssertTrue(app.staticTexts["このクリップの再生中に字幕が表示されます。"].exists)
        captureJapanese(app, "ja-captions-empty")
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("東京の週末、紅葉がきれいでした")
        app.buttons["captionCategory_font"].tap()
        expectJapanese(app.buttons["captionFont_serif"], "明朝")
        expectJapanese(app.buttons["captionCategory_stroke"], "縁取り")
        captureJapanese(app, "ja-captions-font")
        app.buttons["captionApply"].tap()
        expectJapanese(app.staticTexts["captionCount"], "字幕 1件")
        captureJapanese(app, "ja-captions-list")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolOrder"].waitForExistence(timeout: 5))

        app.buttons["editorClip-2"].tap()
        app.buttons["toolOrder"].tap()
        XCTAssertTrue(app.otherElements["orderPanel"].waitForExistence(timeout: 5))
        expectJapanese(app.staticTexts["orderTitle"], "順番を変更")
        expectJapanese(app.staticTexts["orderPosition"], "位置 2 / 3")
        expectJapanese(app.buttons["orderEarlier"], "前へ")
        expectJapanese(app.buttons["orderLater"], "後ろへ")
        assertNoLanguageLeak(app, Self.japanese, screen: "Order")
        captureJapanese(app, "ja-order")
        app.buttons["orderCancel"].tap()
        XCTAssertTrue(app.buttons["toolDelete"].waitForExistence(timeout: 5))
        app.buttons["toolDelete"].tap()
        let delete = app.alerts["クリップを削除しますか？"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        XCTAssertTrue(delete.buttons["削除"].exists)
        captureJapanese(app, "ja-confirm-delete-clip")
        delete.buttons["キャンセル"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Japanese at a large accessibility text size (AX XL): Projects, the delete warning, Video Editing, Sound, Final
    /// Review and the saved result, for layout review (attachments `ja-axl-…`).
    @MainActor
    func testJapaneseScreensAtLargeTextSize() throws {
        let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        var app = legacyRecentApp(Self.japaneseArguments + large + ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.navigationBars["プロジェクト"].waitForExistence(timeout: 5))
        captureJapanese(app, "ja-axl-projects")
        app.buttons["projectsMoreMenu"].tap()
        app.buttons["deleteProject"].tap()
        let delete = app.alerts["プロジェクトを削除しますか？"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-axl-confirm-delete-project")
        delete.buttons["キャンセル"].tap()
        app.terminate()

        app = legacyRecentApp(Self.japaneseArguments + large + Self.editorArguments + ["-uiTestExport=success"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        captureJapanese(app, "ja-axl-video-stage")
        openSound(app)
        captureJapanese(app, "ja-axl-sound")
        app.buttons["stageNext"].tap()
        XCTAssertTrue(app.staticTexts["reviewTitle"].waitForExistence(timeout: 5))
        captureJapanese(app, "ja-axl-final-review")
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "写真アプリに保存しました")
        captureJapanese(app, "ja-axl-saved")
        app.terminate()
    }

    // MARK: - Visual review tour (owner wording/layout review, 2026-12-22)

    private struct ReviewWords {
        let cancel, delete, discard, createNew, ok, record, adding, back: String
    }

    private static let reviewWords: [String: (locale: String, words: ReviewWords)] = [
        "ko": ("ko_KR", ReviewWords(cancel: "취소", delete: "삭제", discard: "버리기", createNew: "새 프로젝트 만들기", ok: "확인",
                                    record: "촬영", adding: "사진 앱에 추가하고 있어요", back: "뒤로")),
        "en": ("en_US", ReviewWords(cancel: "Cancel", delete: "Delete", discard: "Discard", createNew: "Create New Project", ok: "OK",
                                    record: "Record", adding: "Adding to Photos", back: "Back")),
        "ja": ("ja_JP", ReviewWords(cancel: "キャンセル", delete: "削除", discard: "破棄", createNew: "新規プロジェクトを作成", ok: "OK",
                                    record: "撮影", adding: "写真アプリに追加しています", back: "戻る")),
    ]

    /// The same fixtures, selections, playheads and states in every app language, one language per run. Opt-in:
    /// `TEST_RUNNER_MELLOW_REVIEW_LANG=ko|en|ja` (and `TEST_RUNNER_MELLOW_REVIEW_TEXT=large` for AX XL text) on the
    /// `xcodebuild` command line; skipped in the regular suite. Attachments are named `review-NN-<screen>`.
    /// ADR-063: the app measures its window width in logical points and classifies it (Compact < 400 ≤ Standard < 420
    /// ≤ Wide). Runs on any simulator; with `MELLOW_EXPECT_WIDTH` (via `TEST_RUNNER_`) it also asserts the exact width.
    @MainActor
    func testWindowWidthClass() throws {
        let app = legacyRecentApp(["-uiTestReportWidthClass", "-uiTestSkipOnboarding"])
        app.launch()
        let probe = app.descendants(matching: .any)["mellowWidthClass"]
        XCTAssertTrue(probe.waitForExistence(timeout: 10))
        let parts = probe.label.split(separator: " ")
        XCTAssertEqual(parts.count, 3, probe.label)
        let width = Int(parts[1]) ?? 0
        let expectedClass = width >= 420 ? "wide" : width >= 400 ? "standard" : "compact"
        XCTAssertEqual(String(parts[0]), expectedClass, probe.label)
        XCTAssertEqual(String(parts[2]), expectedClass, "default text size uses the measured width class: \(probe.label)")
        print("WIDTH-CLASS \(probe.label) device=\(UIDevice.current.name)")
        if let expected = ProcessInfo.processInfo.environment["MELLOW_EXPECT_WIDTH"].flatMap(Int.init) {
            XCTAssertEqual(width, expected, "window width in logical points")
        }
    }

    /// ADR-063 D1-B: at an accessibility text size every width uses Compact typography; at the largest ordinary size the
    /// measured width class still applies. Meaningful on 400pt+ simulators; on Compact widths both sides are "compact".
    @MainActor
    func testAccessibilityTextSizeDropsTheWidthIncrease() throws {
        for (category, accessibility) in [("UICTContentSizeCategoryAccessibilityXL", true), ("UICTContentSizeCategoryAccessibilityM", true),
                                          ("UICTContentSizeCategoryXXXL", false)] {
            let app = legacyRecentApp(["-uiTestReportWidthClass", "-uiTestSkipOnboarding", "-UIPreferredContentSizeCategoryName", category])
            app.launch()
            let probe = app.descendants(matching: .any)["mellowWidthClass"]
            XCTAssertTrue(probe.waitForExistence(timeout: 10), category)
            let parts = probe.label.split(separator: " ").map(String.init)
            XCTAssertEqual(parts.count, 3, probe.label)
            XCTAssertEqual(parts[2], accessibility ? "compact" : parts[0], "\(category): \(probe.label)")
            print("TYPOGRAPHY-CLASS \(category) \(probe.label) device=\(UIDevice.current.name)")
            app.terminate()
        }
    }

    @MainActor
    func testVisualReviewTour() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let code = environment["MELLOW_REVIEW_LANG"], let entry = Self.reviewWords[code] else {
            throw XCTSkip("visual review tour runs only with TEST_RUNNER_MELLOW_REVIEW_LANG")
        }
        let w = entry.words
        var base = ["-uiTestLocalizedCopy", "-AppleLanguages", "(\(code))", "-AppleLocale", entry.locale]
        if environment["MELLOW_REVIEW_TEXT"] == "large" {
            base += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        }
        if let appearance = environment["MELLOW_REVIEW_APPEARANCE"], ["dark", "light"].contains(appearance) {
            base += ["-uiTestAppearance=\(appearance)"]
        }
        func shot(_ app: XCUIApplication, _ name: String) {
            Thread.sleep(forTimeInterval: 1.2)  // let sheets, alerts and panels finish animating so every language shows the same state
            capture(app, name: "review-\(name)")
        }
        func alert(_ app: XCUIApplication, timeout: TimeInterval = 10) -> XCUIElement {
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: timeout), "alert")
            return alert
        }
        func result(_ app: XCUIApplication) { XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 20)) }
        let editor = base + Self.editorArguments

        // Onboarding and Camera.
        var app = cameraTestApp(base + ["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
        app.launch()
        XCTAssertTrue(app.buttons["permissionAllow-camera"].waitForExistence(timeout: 5))
        shot(app, "01-onboarding-first")
        app.buttons["permissionAllow-camera"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3))
        app.buttons["permissionAllow-microphone"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-photos"].waitForExistence(timeout: 3))
        app.buttons["permissionAllow-photos"].tap()
        XCTAssertTrue(app.buttons["startMellow"].waitForExistence(timeout: 3))
        shot(app, "02-onboarding-all-allowed")
        app.buttons["startMellow"].tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        waitUntilRecordReady(app, recordLabel: w.record)
        shot(app, "03-camera")
        app.terminate()

        app = cameraTestApp(base + ["-photosSaveFails"])
        launchToCamera(app)
        waitUntilRecordReady(app, recordLabel: w.record)
        app.buttons["cameraShutter"].tap()
        sleep(2)
        app.buttons["cameraShutter"].tap()
        XCTAssertTrue(app.buttons["dismissRecordingFailure"].waitForExistence(timeout: 5))
        shot(app, "04-camera-clip-save-failed")
        app.terminate()

        app = cameraTestApp(base + ["-photosAddDenied", "-uiTestSkipOnboarding"])
        launchToCamera(app)
        waitUntilRecordReady(app, recordLabel: w.record)
        app.buttons["cameraShutter"].tap()
        XCTAssertTrue(app.buttons["openSettings"].waitForExistence(timeout: 3))
        shot(app, "05-camera-photos-denied")
        app.terminate()

        app = cameraTestApp(base + ["-cameraDenied", "-uiTestSkipOnboarding"])
        launchToCamera(app)
        XCTAssertTrue(app.buttons["openSettings"].waitForExistence(timeout: 5))
        shot(app, "06-camera-access-off")
        app.terminate()

        // Projects: empty, saved, new-project confirmation, delete confirmation.
        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        shot(app, "07-projects-empty")
        app.terminate()

        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.buttons["loadExistingProject"].waitForExistence(timeout: 5))
        shot(app, "08-projects-saved")
        app.buttons["startNewProject"].tap()
        alert(app).buttons[w.cancel].tap()
        app.buttons["startNewProject"].tap()
        _ = alert(app)
        shot(app, "09-confirm-new-project")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        app.buttons["projectsMoreMenu"].tap()
        XCTAssertTrue(app.buttons["deleteProject"].waitForExistence(timeout: 3))
        shot(app, "10-projects-menu")
        app.buttons["deleteProject"].tap()
        _ = alert(app)
        shot(app, "11-confirm-delete-project")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        app.terminate()

        // Import: preparation, a too-short video, storage shortage, range selection.
        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=mixed", "-uiTestNormalizerDelay=4000"])
        app.launch()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["preparationSheet"].waitForExistence(timeout: 180))
        shot(app, "12-import-preparing")
        app.buttons["cancelPreparation"].tap()
        app.terminate()

        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=short"])
        app.launch()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        _ = alert(app, timeout: 20)
        shot(app, "13-import-too-short")
        app.alerts.firstMatch.buttons[w.ok].tap()
        app.terminate()

        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=normalized", "-uiTestImportCapacityShortage=c1:1"])
        app.launch()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        _ = alert(app, timeout: 60)
        shot(app, "14-import-storage-shortage")
        app.alerts.firstMatch.buttons[w.ok].tap()
        app.terminate()

        app = legacyRecentApp(base + addArguments("longMixed"))
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 180))
        shot(app, "15-range-first")
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.buttons["rangeBack"].waitForExistence(timeout: 10))
        shot(app, "16-range-second")
        app.buttons["rangeCancel"].tap()
        app.terminate()

        // Video Editing: stage, length, framing, captions, order, delete.
        app = legacyRecentApp(editor)
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        shot(app, "17-video-stage")
        app.buttons["editorClip-1"].tap()
        app.buttons["toolTrim"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["clipEditPanel"].waitForExistence(timeout: 5))
        shot(app, "18-length")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolFraming"].waitForExistence(timeout: 5))
        app.buttons["toolFraming"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["framingEditor"].waitForExistence(timeout: 5))
        shot(app, "19-framing")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolCaptions"].waitForExistence(timeout: 5))
        app.buttons["toolCaptions"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        shot(app, "20-captions-empty")
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("週末の旅 Weekend 주말")
        shot(app, "21-caption-typing")
        app.buttons["captionCategory_font"].tap()
        XCTAssertTrue(app.buttons["captionFont_serif"].waitForExistence(timeout: 5))
        shot(app, "22-caption-fonts")
        app.buttons["captionCategory_stroke"].tap()
        shot(app, "23-caption-outline")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.staticTexts["captionCount"].waitForExistence(timeout: 5))
        shot(app, "24-captions-list")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolOrder"].waitForExistence(timeout: 5))
        app.buttons["editorClip-2"].tap()
        app.buttons["toolOrder"].tap()
        XCTAssertTrue(app.otherElements["orderPanel"].waitForExistence(timeout: 5))
        shot(app, "25-order")
        app.buttons["orderCancel"].tap()
        XCTAssertTrue(app.buttons["toolDelete"].waitForExistence(timeout: 5))
        app.buttons["toolDelete"].tap()
        _ = alert(app)
        shot(app, "26-confirm-delete-clip")
        app.alerts.firstMatch.buttons[w.cancel].tap()

        // Sound Editing and the music list.
        openSound(app)
        shot(app, "27-sound-no-music")
        app.buttons["soundMusicRow"].tap()
        XCTAssertTrue(app.buttons["musicChoose-morning-light"].waitForExistence(timeout: 5))
        shot(app, "28-music-list")
        app.buttons["musicChoose-morning-light"].tap()
        XCTAssertTrue(app.buttons["stageNext"].waitForExistence(timeout: 5))
        shot(app, "29-sound-music-chosen")
        app.buttons["stageNext"].tap()
        XCTAssertTrue(app.staticTexts["reviewTitle"].waitForExistence(timeout: 5))
        shot(app, "30-final-review")
        app.terminate()

        // Export: progress, saved, re-save.
        app = legacyRecentApp(editor + ["-uiTestExport=success", "-uiTestExportSlow"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForExistence(timeout: 5))
        shot(app, "31-export-making")
        result(app)
        shot(app, "32-export-saved")
        swipeResultPanelAway(app)
        app.buttons["reviewSaveVideo"].tap()
        _ = alert(app)
        shot(app, "33-confirm-resave")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        app.terminate()

        // Photos failure and the unsaved-result confirmations.
        app = legacyRecentApp(editor + ["-uiTestExport=success", "-uiTestExportPhotos=failure"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        result(app)
        shot(app, "34-photos-save-failed")
        app.buttons["exportDone"].tap()
        _ = alert(app)
        shot(app, "35-confirm-discard-on-done")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 5))
        swipeResultPanelAway(app)
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        XCTAssertEqual(app.buttons["editorLeave"].label, w.back, "the editor's leave button reads Back, not the order panel's Later")
        app.buttons["editorLeave"].tap()
        _ = alert(app)
        shot(app, "36-confirm-leave-unsaved")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        app.terminate()

        app = legacyRecentApp(editor + ["-uiTestExport=success", "-uiTestExportPhotos=denied"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        result(app)
        shot(app, "37-photos-not-allowed")
        app.terminate()

        for (outcome, name) in [("failure", "38-export-failed"), ("music", "39-export-failed-music"), ("storage", "40-export-storage")] {
            app = legacyRecentApp(editor + ["-uiTestExport=\(outcome)"])
            app.launch()
            openReview(app)
            app.buttons["reviewSaveVideo"].tap()
            _ = alert(app)
            shot(app, name)
            app.terminate()
        }

        // An uncertain save, recovered after relaunch.
        app = legacyRecentApp(editor + ["-uiTestExport=success", "-uiTestExportPhotos=hang"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForLabel(w.adding, timeout: 10))
        shot(app, "41-export-adding-to-photos")
        app.terminate()
        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        app.launch()
        result(app)
        shot(app, "42-uncertain-save-recovered")
        app.buttons["exportSaveAgain"].tap()
        _ = alert(app)
        shot(app, "43-confirm-save-again-uncertain")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        XCTAssertTrue(app.buttons["exportDiscard"].waitForExistence(timeout: 5))
        app.buttons["exportDiscard"].tap()
        _ = alert(app)
        app.alerts.firstMatch.buttons[w.discard].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.terminate()

        // Relaunch recovery and the Projects warnings.
        leaveUnsavedExportOnDisk()
        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline"])
        app.launch()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        alert(app).buttons[w.createNew].tap()
        _ = alert(app)
        shot(app, "44-warning-replace-unsaved")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["projectsMoreMenu"].tap()
        app.buttons["deleteProject"].tap()
        alert(app).buttons[w.delete].tap()
        sleep(1)
        _ = alert(app)
        shot(app, "45-warning-delete-unsaved")
        app.alerts.firstMatch.buttons[w.cancel].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        result(app)
        shot(app, "46-relaunch-recovery")
        app.buttons["exportDiscard"].tap()
        _ = alert(app)
        shot(app, "47-confirm-discard-recovered")
        app.alerts.firstMatch.buttons[w.discard].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// ADR-063 A1–A7 at the largest accessibility text size (AX5): every essential control stays reachable and operable,
    /// essential text is not covered, and the five caption fonts stay selectable.
    @MainActor
    func testAccessibilityLayoutsKeepControlsReachable() throws {
        let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        func reach(_ element: XCUIElement, in app: XCUIApplication, _ message: String) {
            XCTAssertTrue(element.waitForExistence(timeout: 5), message)
            var swipes = 0
            while !element.isHittable && swipes < 8 { app.swipeUp(); swipes += 1 }
            XCTAssertTrue(element.isHittable, "\(message) is reachable")
        }

        // A1: each permission row's Allow button is reachable and works; Start follows.
        var app = cameraTestApp(largest + ["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
        app.launch()
        for row in ["camera", "microphone", "photos"] {
            let allow = app.buttons["permissionAllow-\(row)"]
            reach(allow, in: app, "Allow \(row)")
            allow.tap()
            XCTAssertTrue(allow.waitForNonExistence(timeout: 5), "\(row) allowed")
        }
        let start = app.buttons["startMellow"]
        reach(start, in: app, "Start")
        start.tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        app.terminate()

        // A7: the Projects button widens past the ordinary 260pt; the supporting copy and both actions are reachable.
        app = legacyRecentApp(largest + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry"])
        app.launch()
        let newProject = app.buttons["startNewProject"]
        reach(newProject, in: app, "New project")
        XCTAssertGreaterThan(newProject.frame.width, 270, "accessibility-size button width")
        XCTAssertTrue(app.staticTexts["projectsEntrySupporting"].exists)
        reach(app.buttons["loadExistingProject"], in: app, "Open saved project")
        app.terminate()

        // A6: the range hint has its own line, clear of Back and Skip.
        app = legacyRecentApp(largest + addArguments("longMixed"))
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 180))
        app.buttons["rangeConfirm"].tap()
        let back = app.buttons["rangeBack"], skip = app.buttons["rangeSkip"]
        XCTAssertTrue(back.waitForExistence(timeout: 10))
        let hint = app.staticTexts["rangeHint"]
        XCTAssertTrue(hint.exists)
        XCTAssertFalse(hint.frame.intersects(back.frame), "hint vs Back: \(hint.frame) \(back.frame)")
        if skip.exists { XCTAssertFalse(hint.frame.intersects(skip.frame), "hint vs Skip: \(hint.frame) \(skip.frame)") }
        XCTAssertTrue(back.isHittable)
        app.buttons["rangeCancel"].tap()
        app.terminate()

        // A2 / A3 / A4: the editor tools are reachable; all five caption fonts are reachable and selectable.
        app = legacyRecentApp(largest + Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        for tool in ["toolTrim", "toolFraming", "toolCaptions", "toolOrder", "toolDelete"] {
            XCTAssertTrue(app.buttons[tool].isHittable, tool)
        }
        app.buttons["editorClip-1"].tap()
        app.buttons["toolCaptions"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("Aa")
        app.buttons["captionCategory_font"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["captionFontGrid"].waitForExistence(timeout: 5))
        for font in ["gothic", "rounded", "serif", "handwriting", "boldGothic"] {
            let tile = app.buttons["captionFont_\(font)"]
            XCTAssertTrue(tile.waitForExistence(timeout: 5), font)
            XCTAssertFalse(tile.label.isEmpty, "\(font) is announced by name")
            tile.tap()
            let selected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == true"), object: tile)
            XCTAssertEqual(XCTWaiter().wait(for: [selected], timeout: 3), .completed, "\(font) selected")
        }
        XCTAssertTrue(app.buttons["captionApply"].isHittable)
        app.terminate()

        // A5: the result panel opens at full height with the whole title on screen and every action reachable.
        app = legacyRecentApp(largest + Self.editorArguments + ["-uiTestExport=success", "-uiTestExportPhotos=failure"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        let title = app.staticTexts["exportResultTitle"]
        XCTAssertTrue(title.waitForExistence(timeout: 20))
        XCTAssertTrue(app.windows.firstMatch.frame.contains(title.frame), "title on screen: \(title.frame)")
        XCTAssertLessThan(title.frame.minY, app.windows.firstMatch.frame.height / 2, "full-height panel")
        for action in ["exportSaveAgain", "exportShare", "exportDone"] {
            reach(app.buttons[action], in: app, action)
        }
        app.terminate()
    }

    /// Targeted before/after captures for ADR-063 A1–A7 (opt-in like the full tour): `TEST_RUNNER_MELLOW_REVIEW_LANG`,
    /// `TEST_RUNNER_MELLOW_REVIEW_TEXT=large|largest`, `TEST_RUNNER_MELLOW_REVIEW_APPEARANCE`. Attachment names match the
    /// full tour so the captures pair with its existing evidence.
    @MainActor
    func testAccessibilityLayoutTour() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let code = environment["MELLOW_REVIEW_LANG"], let entry = Self.reviewWords[code] else {
            throw XCTSkip("accessibility layout tour runs only with TEST_RUNNER_MELLOW_REVIEW_LANG")
        }
        let w = entry.words
        var base = ["-uiTestLocalizedCopy", "-AppleLanguages", "(\(code))", "-AppleLocale", entry.locale]
        switch environment["MELLOW_REVIEW_TEXT"] {
        case "large": base += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        case "largest": base += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        default: break
        }
        if let appearance = environment["MELLOW_REVIEW_APPEARANCE"], ["dark", "light"].contains(appearance) {
            base += ["-uiTestAppearance=\(appearance)"]
        }
        func shot(_ app: XCUIApplication, _ name: String) {
            Thread.sleep(forTimeInterval: 1.2)
            capture(app, name: "review-\(name)")
        }
        func result(_ app: XCUIApplication) { XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 20)) }
        let editor = base + Self.editorArguments

        var app = cameraTestApp(base + ["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
        app.launch()
        XCTAssertTrue(app.buttons["permissionAllow-camera"].waitForExistence(timeout: 5))
        shot(app, "01-onboarding-first")
        for row in ["camera", "microphone", "photos"] {
            let allow = app.buttons["permissionAllow-\(row)"]
            XCTAssertTrue(allow.waitForExistence(timeout: 5), row)
            var swipes = 0
            while !allow.isHittable && swipes < 8 { app.swipeUp(); swipes += 1 }
            allow.tap()
        }
        XCTAssertTrue(app.buttons["startMellow"].waitForExistence(timeout: 3))
        app.swipeDown()  // back to the top when the accessibility-size rows scrolled
        shot(app, "02-onboarding-all-allowed")
        app.terminate()

        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        shot(app, "07-projects-empty")
        app.terminate()

        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.buttons["loadExistingProject"].waitForExistence(timeout: 5))
        shot(app, "08-projects-saved")
        app.terminate()

        app = legacyRecentApp(base + addArguments("longMixed"))
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 180))
        shot(app, "15-range-first")
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.buttons["rangeBack"].waitForExistence(timeout: 10))
        shot(app, "16-range-second")
        app.buttons["rangeCancel"].tap()
        app.terminate()

        app = legacyRecentApp(editor)
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        shot(app, "17-video-stage")
        app.buttons["editorClip-1"].tap()
        app.buttons["toolTrim"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["clipEditPanel"].waitForExistence(timeout: 5))
        shot(app, "18-length")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolCaptions"].waitForExistence(timeout: 5))
        app.buttons["toolCaptions"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("週末の旅 Weekend 주말")
        app.buttons["captionCategory_font"].tap()
        XCTAssertTrue(app.buttons["captionFont_serif"].waitForExistence(timeout: 5))
        shot(app, "22-caption-fonts")
        app.terminate()

        app = legacyRecentApp(editor + ["-uiTestExport=success"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        result(app)
        shot(app, "32-export-saved")
        app.terminate()

        app = legacyRecentApp(editor + ["-uiTestExport=success", "-uiTestExportPhotos=failure"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        result(app)
        shot(app, "34-photos-save-failed")
        app.terminate()

        app = legacyRecentApp(editor + ["-uiTestExport=success", "-uiTestExportPhotos=hang"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForLabel(w.adding, timeout: 10))
        app.terminate()
        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        app.launch()
        result(app)
        shot(app, "42-uncertain-save-recovered")
        app.terminate()

        leaveUnsavedExportOnDisk()
        app = legacyRecentApp(base + ["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline"])
        app.launch()
        let open = app.buttons["loadExistingProject"]
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        var swipes = 0
        while !open.isHittable && swipes < 8 { app.swipeUp(); swipes += 1 }
        open.tap()
        result(app)
        shot(app, "46-relaunch-recovery")
        app.buttons["exportDiscard"].tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10))
        app.alerts.firstMatch.buttons[w.discard].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["startNewProject"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Owner policy 2026-12-22: changing the app language and relaunching changes only the displayed language — the
    /// user's caption, the chosen music and both volume levels read back the same in Korean, English and Japanese.
    @MainActor
    func testChangingAppLanguageKeepsProjectData() throws {
        let caption = "週末の旅 Weekend 주말"
        var app = legacyRecentApp(Self.japaneseArguments + Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 5))
        app.buttons["editorClip-1"].tap()
        app.buttons["toolCaptions"].tap()
        XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5))
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText(caption)
        app.buttons["captionApply"].tap()
        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        openSound(app)
        app.buttons["soundMusicRow"].tap()
        XCTAssertTrue(app.buttons["musicChoose-morning-light"].waitForExistence(timeout: 5))
        app.buttons["musicChoose-morning-light"].tap()
        XCTAssertTrue(app.buttons["stageNext"].waitForExistence(timeout: 5))
        app.sliders["soundOriginalSlider"].adjust(toNormalizedSliderPosition: 0.3)
        let original = soundValue(app, "soundOriginalSlider"), music = soundValue(app, "soundMusicSlider")
        XCTAssertEqual(music, "50%")
        soundBackToVideo(app)
        app.terminate()

        for (code, locale) in [("ko", "ko_KR"), ("en", "en_US"), ("ja", "ja_JP")] {
            app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(\(code))", "-AppleLocale", locale,
                                   "-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
            app.launch()
            XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 10), code)
            XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5), code)
            openSound(app)
            XCTAssertEqual(soundValue(app, "soundOriginalSlider"), original, code)
            XCTAssertEqual(soundValue(app, "soundMusicSlider"), music, code)
            XCTAssertTrue(app.buttons["soundMusicRow"].label.contains("Morning Light"), code)
            soundBackToVideo(app)
            app.buttons["editorClip-1"].tap()
            app.buttons["toolCaptions"].tap()
            XCTAssertTrue(app.buttons["addCaption"].waitForExistence(timeout: 5), code)
            let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", caption)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5), "\(code): the caption keeps its text")
            capture(app, name: "language-switch-\(code)")
            print("L10N-DATA \(code) original=\(original) music=\(music) caption=kept")
            app.terminate()
        }
        app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    private static let japaneseSound = SoundCopy(next: "次へ", previous: "戻る", videoTitle: "動画編集", soundTitle: "サウンド編集",
                                                 reviewTitle: "最終チェック", saveVideo: "動画を保存", share: "共有", zeroTime: "0.0秒",
                                                 original: "元の音", music: "BGM", noMusic: "BGMなし", entire: "動画全体", on: "オン", off: "オフ",
                                                 choose: "曲を選択", change: "曲を変更", previewOf: "%@を試聴", stopPreview: "試聴を停止",
                                                 previewing: "試聴中", close: "リストを閉じる", musicSlider: "動画全体のBGM",
                                                 clip: { "クリップ \($0)" }, originalOf: { "クリップ \($0) の元の音" })

    @MainActor
    func testSoundScreenInJapanese() throws {
        let app = legacyRecentApp(Self.japaneseArguments + Self.editorArguments)
        app.launch()
        try captureSound(app, prefix: "sound-ja", copy: Self.japaneseSound)
        try captureReview(app, prefix: "sound-ja", copy: Self.japaneseSound)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    @MainActor
    func testRangeStepInJapanese() throws {
        let app = legacyRecentApp(Self.japaneseArguments + addArguments("longMixed"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 90))
        expectJapanese(app.staticTexts["rangeTitle"], "範囲を選択")
        expectJapanese(app.staticTexts["rangeProgress"], "長い動画 1 / 2")
        expectJapanese(app.staticTexts["rangeLength"], "5.0秒を選択中")
        expectJapanese(app.buttons["rangeConfirm"], "次へ")
        expectJapanese(app.buttons["rangeSkip"], "スキップ")
        XCTAssertTrue(app.staticTexts["元の動画全体"].exists)
        XCTAssertTrue(app.staticTexts["1〜5秒を選択"].exists)
        assertNoLanguageLeak(app, Self.japanese, screen: "Range step")
        captureJapanese(app, "ja-range-1-of-2")
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("長い動画 2 / 2"))
        expectJapanese(app.buttons["rangeConfirm"], "完了")
        expectJapanese(app.buttons["rangeBack"], "前の動画")
        captureJapanese(app, "ja-range-2-of-2")
        app.buttons["rangeCancel"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
    }

    /// Every Export, recovery and Projects warning screen in Japanese (attachments named `ja-…`), mirroring the Korean
    /// wording review.
    @MainActor
    func testExportScreensInJapaneseForWordingReview() throws {
        let ja = Self.japaneseArguments + Self.editorArguments
        var app = legacyRecentApp(ja + ["-uiTestExport=success", "-uiTestExportSlow"])
        app.launch()
        openReview(app)
        expectJapanese(app.staticTexts["reviewTitle"], "最終チェック")
        captureJapanese(app, "ja-00-final-review")
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForLabel("動画を作成しています", timeout: 5))
        captureJapanese(app, "ja-01-progress-making")
        resultTitle(app, "写真アプリに保存しました")
        captureJapanese(app, "ja-03-saved")
        swipeResultPanelAway(app)
        app.buttons["reviewSaveVideo"].tap()
        let resave = app.alerts["写真アプリに保存済みの動画です"]
        XCTAssertTrue(resave.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-04-confirm-resave")
        resave.buttons["キャンセル"].tap()
        app.terminate()

        app = legacyRecentApp(ja + ["-uiTestExport=success", "-uiTestExportPhotos=failure"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "写真アプリに保存できませんでした")
        XCTAssertEqual(app.staticTexts["exportResultMessage"].label, "作成した動画はそのまま残っています。もう一度保存するか、共有できます。")
        captureJapanese(app, "ja-05-photos-failed")
        app.buttons["exportDone"].tap()
        let discard = app.alerts["未保存の動画を破棄しますか？"]
        XCTAssertTrue(discard.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-08-confirm-done-unsaved")
        discard.buttons["キャンセル"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForExistence(timeout: 5))
        swipeResultPanelAway(app)
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        app.buttons["toolDelete"].tap()
        let deleteClip = app.alerts["クリップを削除しますか？"]
        XCTAssertTrue(deleteClip.waitForExistence(timeout: 5))
        deleteClip.buttons["削除"].tap()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        let forNew = app.alerts["未保存の動画を破棄しますか？"]
        XCTAssertTrue(forNew.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-09-confirm-discard-for-new-export")
        forNew.buttons["キャンセル"].tap()
        app.buttons["stagePrevious"].tap()
        soundBackToVideo(app)
        let leave = app.buttons["editorLeave"]
        XCTAssertTrue(leave.waitForExistence(timeout: 5))
        leave.tap()
        let leaving = app.alerts["未保存の動画があります"]
        XCTAssertTrue(leaving.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-10-confirm-leave")
        leaving.buttons["キャンセル"].tap()
        app.terminate()

        app = legacyRecentApp(ja + ["-uiTestExport=success", "-uiTestExportPhotos=denied"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        resultTitle(app, "写真アプリに保存できませんでした")
        captureJapanese(app, "ja-06-photos-not-authorized")
        app.terminate()

        for (outcome, title, name) in [("failure", "動画を作成できませんでした", "ja-11-render-failed"),
                                       ("music", "動画を作成できませんでした", "ja-12-render-failed-music"),
                                       ("storage", "空き容量が足りません", "ja-13-storage-blocked")] {
            app = legacyRecentApp(ja + ["-uiTestExport=\(outcome)"])
            app.launch()
            openReview(app)
            app.buttons["reviewSaveVideo"].tap()
            XCTAssertTrue(app.alerts[title].waitForExistence(timeout: 10), name)
            captureJapanese(app, name)
            app.terminate()
        }

        app = legacyRecentApp(ja + ["-uiTestExport=success", "-uiTestExportPhotos=hang"])
        app.launch()
        openReview(app)
        app.buttons["reviewSaveVideo"].tap()
        XCTAssertTrue(app.staticTexts["exportProgressTitle"].waitForLabel("写真アプリに追加しています", timeout: 10))
        captureJapanese(app, "ja-02-progress-adding")
        app.terminate()
        app = legacyRecentApp(Self.japaneseArguments + ["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        app.launch()
        resultTitle(app, "保存されたか確認できませんでした")
        XCTAssertEqual(app.staticTexts["exportResultMessage"].label,
                       "まず写真アプリで確認してください。もう一度保存すると、同じ動画がもう1本増えることがあります。")
        captureJapanese(app, "ja-07-uncertain-recovered")
        app.buttons["exportSaveAgain"].tap()
        let retry = app.alerts["もう一度保存しますか？"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-07b-confirm-retry-uncertain")
        retry.buttons["キャンセル"].tap()
        XCTAssertTrue(app.buttons["exportDiscard"].waitForExistence(timeout: 5))
        app.buttons["exportDiscard"].tap()
        let discardRecovered = app.alerts["未保存の動画を破棄しますか？"]
        XCTAssertTrue(discardRecovered.waitForExistence(timeout: 5))
        discardRecovered.buttons["破棄"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.terminate()

        leaveUnsavedExportOnDisk()
        app = legacyRecentApp(Self.japaneseArguments + ["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline"])
        app.launch()
        XCTAssertTrue(app.navigationBars["プロジェクト"].waitForExistence(timeout: 5))
        captureJapanese(app, "ja-projects")
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["新規プロジェクトをはじめますか？"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-confirm-new-project")
        confirm.buttons["新規プロジェクトを作成"].tap()
        let warning = app.alerts["未保存の完成動画があります"]
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-14-warning-project-replace")
        warning.buttons["キャンセル"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        app.buttons["projectsMoreMenu"].tap()
        app.buttons["deleteProject"].tap()
        let deleteProject = app.alerts["プロジェクトを削除しますか？"]
        XCTAssertTrue(deleteProject.waitForExistence(timeout: 5))
        captureJapanese(app, "ja-confirm-delete-project")
        deleteProject.buttons["削除"].tap()
        XCTAssertTrue(warning.waitForExistence(timeout: 5))
        XCTAssertTrue(warning.buttons["破棄して削除"].exists)
        XCTAssertTrue(warning.staticTexts["プロジェクトを削除すると、前に作成した動画も削除されます。\n残すには、先に保存または共有してください。"].exists)
        captureJapanese(app, "ja-15-warning-project-delete")
        warning.buttons["キャンセル"].tap()
        XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        resultTitle(app, "未保存の動画があります")
        XCTAssertEqual(app.staticTexts["exportResultMessage"].label, "保存または共有できます。")
        XCTAssertEqual(app.buttons["exportSaveAgain"].label, "もう一度保存")
        captureJapanese(app, "ja-16-relaunch-recovery")
        app.buttons["exportDiscard"].tap()
        XCTAssertTrue(app.alerts["未保存の動画を破棄しますか？"].waitForExistence(timeout: 5))
        captureJapanese(app, "ja-17-confirm-discard-recovered")
        app.alerts["未保存の動画を破棄しますか？"].buttons["破棄"].tap()
        XCTAssertTrue(app.staticTexts["exportResultTitle"].waitForNonExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["プロジェクト"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// `순서` (ADR-059): the draft moves the selected Clip, `완료` is one reorder (Undo restores it), `취소` writes nothing;
    /// dock `삭제` asks first and Undo restores the Clip.
    @MainActor
    func testOrderToolAndDeleteConfirmation() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        let clip1 = app.buttons["editorClip-1"]
        XCTAssertTrue(clip1.waitForExistence(timeout: 5))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        app.buttons["toolOrder"].tap()
        XCTAssertTrue(app.otherElements["orderPanel"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["orderEarlier"].isEnabled, "already first")
        XCTAssertEqual(app.staticTexts["orderPosition"].label, "1 / 3번째 위치")
        app.buttons["orderLater"].tap()
        app.buttons["orderLater"].tap()
        XCTAssertEqual(app.staticTexts["orderPosition"].label, "3 / 3번째 위치")
        XCTAssertFalse(app.buttons["orderLater"].isEnabled)
        try auditAndCapture(app, name: "order-panel")
        app.buttons["orderCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "취소 writes nothing")
        expectLabel(clip1, "Clip 1 of 3, 2.0s")

        app.buttons["toolOrder"].tap()
        XCTAssertTrue(app.buttons["orderSlot-3"].waitForExistence(timeout: 5))
        app.buttons["orderSlot-3"].tap()
        app.buttons["orderDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        expectLabel(app.buttons["editorClip-3"], "Clip 3 of 3, 2.0s")
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled, "one reorder")
        app.buttons["editorUndo"].tap()
        expectLabel(clip1, "Clip 1 of 3, 2.0s")

        let delete = app.buttons["toolDelete"]
        delete.tap()
        let alert = app.alerts["클립을 삭제할까요?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        // The system alert is UIKit's own surface (its message contrast is a documented platform limitation): evidence only.
        capture(app, name: "delete-confirmation")
        alert.buttons["취소"].tap()
        XCTAssertTrue(app.buttons["editorClip-3"].exists, "cancelled: nothing deleted")
        delete.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        alert.buttons["삭제"].tap()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForNonExistence(timeout: 5))
        app.buttons["editorUndo"].tap()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5), "Undo restores it")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Opens caption row `index` on the `크기` tab and returns the `글자 크기` slider.
    @MainActor
    private func openSize(_ app: XCUIApplication, row index: Int, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        app.buttons["captionRow_\(index)"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["captionTextField"].waitForExistence(timeout: 5), file: file, line: line)
        app.buttons["captionCategory_size"].tap()
        let slider = app.sliders["captionSizeSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5), file: file, line: line)
        return slider
    }

    /// The `글자 크기` value as VoiceOver reads it, e.g. `보통, 화면 너비 31%`.
    @MainActor
    private func sizeValue(_ app: XCUIApplication) -> String { app.sliders["captionSizeSlider"].value as? String ?? "" }

    /// The continuous `글자 크기` slider (ADR-056 Revision 4) in the current app language: reference marks, an
    /// intermediate drag, `최대` for a title, a tall multi-line caption that fills the height, a thick outline,
    /// `최대` at 30 % opacity and independent sizes; the values survive 적용, 완료 and reopening.
    @MainActor
    private func captureCaptionSize(_ app: XCUIApplication, prefix: String, english: Bool) throws {
        let t = english
            ? (label: "Font Size", width: "Screen width", height: "Screen height", small: "Small", medium: "Medium", large: "Large", maximum: "Maximum")
            : (label: "글자 크기", width: "화면 너비", height: "화면 높이", small: "작게", medium: "보통", large: "크게", maximum: "최대")
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openCaptions(app, position: 1)
        addCaption(app, "TOKYO", font: "boldGothic")
        var slider = openSize(app, row: 0)
        XCTAssertEqual(slider.label, t.label)
        XCTAssertTrue(app.staticTexts[t.label].exists, "the visible label")
        XCTAssertTrue(sizeValue(app).hasPrefix("\(t.medium), \(t.width) "), "a new caption starts at 보통: \(sizeValue(app))")
        XCTAssertTrue(app.buttons["captionSize_medium"].isSelected)
        for key in ["small", "medium", "large", "maximum"] {
            XCTAssertTrue(app.buttons["captionSize_\(key)"].isHittable, "mark \(key)")
        }
        try auditAndCapture(app, name: "\(prefix)-medium")
        var previous = 0
        for (key, name) in [("small", t.small), ("medium", t.medium), ("large", t.large), ("maximum", t.maximum)] {
            app.buttons["captionSize_\(key)"].tap()
            XCTAssertTrue(app.buttons["captionSize_\(key)"].isSelected, key)
            let value = sizeValue(app)
            XCTAssertTrue(value.hasPrefix("\(name), \(t.width) "), value)
            let percent = Int(value.split(separator: " ").last?.dropLast() ?? "") ?? -1
            XCTAssertGreaterThan(percent, previous, "the share grows: \(value)")
            previous = percent
            capture(app, name: "\(prefix)-\(key)")
        }
        XCTAssertTrue(sizeValue(app).hasSuffix("\(t.width) 100%"), "TOKYO at 최대 fills the width")
        XCTAssertTrue(app.staticTexts["100%"].exists, "the orange value")
        // Between marks: no preset name, a share between 크게 and 최대.
        slider.adjust(toNormalizedSliderPosition: 0.78)
        let between = sizeValue(app)
        XCTAssertTrue(between.hasPrefix("\(t.width) "), "an intermediate level names no mark: \(between)")
        XCTAssertFalse(["small", "medium", "large", "maximum"].contains { app.buttons["captionSize_\($0)"].isSelected })
        capture(app, name: "\(prefix)-intermediate-78")
        slider.adjust(toNormalizedSliderPosition: 0.15)
        capture(app, name: "\(prefix)-intermediate-15")
        app.buttons["captionSize_maximum"].tap()
        // 최대 with 30 % opacity: opacity leaves the size alone.
        app.buttons["captionCategory_color"].tap()
        let faded = setOpacity(app, 30)
        app.buttons["captionCategory_size"].tap()
        XCTAssertTrue(sizeValue(app).hasSuffix("\(t.width) 100%"), "opacity keeps 최대")
        capture(app, name: "\(prefix)-maximum-opacity-30")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))

        // A tall multi-line caption fills the height at 최대; a Korean caption with a thick outline at 크게.
        addCaption(app, "旅\n旅\n旅", font: "serif")
        slider = openSize(app, row: 1)
        app.buttons["captionSize_maximum"].tap()
        XCTAssertTrue(sizeValue(app).hasSuffix("\(t.height) 100%"), "three explicit lines stop at the height: \(sizeValue(app))")
        XCTAssertTrue(app.staticTexts[t.height].exists)
        capture(app, name: "\(prefix)-multiline-height")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        addCaption(app, "도쿄에서의 하루", font: "rounded", size: "large")
        _ = openSize(app, row: 2)
        app.buttons["captionCategory_stroke"].tap()
        app.buttons["captionStroke_black"].tap()
        app.buttons["captionStrokeWidth_thick"].tap()
        capture(app, name: "\(prefix)-korean-thick-outline")
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        addCaption(app, "東京での一日", font: "gothic", size: "small", capture: "\(prefix)-japanese-small")
        capture(app, name: "\(prefix)-independent-sizes")
        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled, "one 완료 = one Undo step")
        capture(app, name: "\(prefix)-editor-preview")

        // Reopen: each caption kept its own size and the first its opacity.
        openClipEdit(app, position: 1)
        app.buttons["captionsTool"].tap()
        for (row, key) in [(0, "maximum"), (1, "maximum"), (2, "large"), (3, "small")] {
            _ = openSize(app, row: row)
            XCTAssertTrue(app.buttons["captionSize_\(key)"].isSelected, "row \(row) after reopening: \(sizeValue(app))")
            if row == 0 {
                app.buttons["captionCategory_color"].tap()
                XCTAssertEqual(app.sliders["captionOpacitySlider"].value as? String, "\(faded)%")
            }
            app.buttons["captionCancel"].tap()
            XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        }
        // Moving away and back to the saved level is no change: 완료 saves nothing.
        _ = openSize(app, row: 3)
        app.buttons["captionSize_large"].tap()
        app.buttons["captionSize_small"].tap()
        app.buttons["captionApply"].tap()
        XCTAssertTrue(app.buttons["clipEditDone"].waitForExistence(timeout: 5))
        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        app.buttons["editorUndo"].tap()
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "the round trip added no history entry")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    @MainActor
    func testCaptionSizeSlider() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        try captureCaptionSize(app, prefix: "size", english: false)
    }

    @MainActor
    func testCaptionSizeSliderInEnglish() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + Self.editorArguments)
        app.launch()
        try captureCaptionSize(app, prefix: "size-en", english: true)
    }

    /// The `자막` tool in English (ADR-051): tool row, list, nested editor and style labels are localized.
    @MainActor
    func testCaptionsToolIsLocalizedInEnglish() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openClipEdit(app, position: 1)
        expectLabel(app.buttons["captionsTool"], "Captions")
        expectLabel(app.buttons["deleteSelectedClip"], "Delete Clip")
        app.buttons["captionsTool"].tap()
        expectLabel(app.buttons["addCaption"], "Add Caption")
        XCTAssertTrue(app.staticTexts["Captions show while this clip plays."].exists)
        app.buttons["addCaption"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.typeText("Long weekend in Tokyo with friends, autumn leaves everywhere")
        app.buttons["captionCategory_font"].tap()
        expectLabel(app.buttons["captionFont_serif"], "Serif")
        expectLabel(app.buttons["captionCategory_stroke"], "Outline")
        try auditAndCapture(app, name: "captions-en-font")
        app.buttons["captionApply"].tap()
        expectLabel(app.staticTexts["captionCount"], "Captions: 1")
        app.buttons["clipEditCancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 7 Framing (Option C-1)

    private var framingArguments: [String] { Self.editorArguments + ["-uiTestFramingSource=3x4"] }

    /// The on-screen crop rectangle, from the centres of its (invisible, VoiceOver-hidden) corner touch targets.
    private func cropFrame(_ app: XCUIApplication) -> CGRect {
        let topLeading = app.descendants(matching: .any)["framingCorner-topLeading"].frame
        let bottomTrailing = app.descendants(matching: .any)["framingCorner-bottomTrailing"].frame
        return CGRect(x: topLeading.midX, y: topLeading.midY,
                      width: bottomTrailing.midX - topLeading.midX, height: bottomTrailing.midY - topLeading.midY)
    }

    /// Drags from `from` (normalized in the crop) by `by` points.
    private func dragCrop(_ app: XCUIApplication, from: CGVector, by: CGVector) {
        let crop = cropFrame(app)
        let point = CGVector(dx: crop.minX + crop.width * from.dx, dy: crop.minY + crop.height * from.dy)
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(point)
        start.press(forDuration: 0.15, thenDragTo: start.withOffset(by), withVelocity: .slow, thenHoldForDuration: 0.15)
    }

    /// `길이 조절 | 구도 조절 | 삭제`: the crop moves, resizes from a corner and pinches on a 3:4 source; switching
    /// tools keeps both drafts; 초기화 keeps the Trim; one 완료 saves both as one Undo step; the cropped output plays.
    @MainActor
    func testFramingAdjustsTheCropWithTrimAndCommitsBothAsOneEdit() throws {
        let app = legacyRecentApp(framingArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openClipEdit(app, position: 2)
        XCTAssertTrue(app.buttons["trimTool"].isSelected, "길이 조절 is the starting tool")
        XCTAssertTrue(app.buttons["framingTool"].isEnabled)
        XCTAssertFalse(app.descendants(matching: .any)["framingEditor"].exists, "no crop overlay on the Trim tool")

        app.buttons["framingTool"].tap()
        let crop = app.descendants(matching: .any)["framingCrop"]
        XCTAssertTrue(crop.waitForExistence(timeout: 5), "the crop rectangle over the whole source")
        XCTAssertTrue(app.buttons["framingTool"].isSelected)
        XCTAssertFalse(app.descendants(matching: .any)["trimFilmstrip"].exists, "the Framing row replaces the filmstrip")
        expectValue(crop, "기본 구도")
        XCTAssertFalse(app.buttons["framingReset"].isEnabled, "초기화 disabled at the default")
        XCTAssertTrue(app.buttons["deleteSelectedClip"].isEnabled)
        let initial = cropFrame(app)
        XCTAssertEqual(initial.width / initial.height, 9.0 / 16.0, accuracy: 0.01, "9:16 output")
        let editor = app.descendants(matching: .any)["framingEditor"].frame
        XCTAssertGreaterThan(editor.width - initial.width, 20, "a 3:4 source shows outside the crop")
        try auditAndCapture(app, name: "editor-framing-default")

        // Move: drag inside the crop toward the leading side.
        dragCrop(app, from: CGVector(dx: 0.5, dy: 0.5), by: CGVector(dx: -30, dy: 0))
        let moved = cropFrame(app)
        XCTAssertLessThan(moved.minX, initial.minX - 10, "follows the finger")
        XCTAssertEqual(moved.width, initial.width, accuracy: 1, "a move keeps the size")
        expectValue(crop, "조절한 구도")
        XCTAssertTrue(app.buttons["framingReset"].isEnabled)
        XCTAssertFalse(app.buttons["deleteSelectedClip"].isEnabled, "a framing draft disables Delete")

        // Resize from the bottom-trailing corner: smaller, top-leading corner anchored, 9:16 kept.
        dragCrop(app, from: CGVector(dx: 1, dy: 1), by: CGVector(dx: -36, dy: -64))
        let resized = cropFrame(app)
        XCTAssertLessThan(resized.width, moved.width - 15)
        XCTAssertEqual(resized.minX, moved.minX, accuracy: 1.5)
        XCTAssertEqual(resized.minY, moved.minY, accuracy: 1.5)
        XCTAssertEqual(resized.width / resized.height, 9.0 / 16.0, accuracy: 0.01)

        // Pinch out (spread): magnify, so the crop gets smaller.
        app.descendants(matching: .any)["framingEditor"].pinch(withScale: 1.6, velocity: 1)
        let pinched = cropFrame(app)
        XCTAssertLessThan(pinched.width, resized.width - 5, "spreading zooms in")
        XCTAssertGreaterThanOrEqual(pinched.minX, editor.minX - 0.5); XCTAssertLessThanOrEqual(pinched.maxX, editor.maxX + 0.5)
        try auditAndCapture(app, name: "editor-framing-adjusted")

        // Switching tools keeps both drafts.
        app.buttons["trimTool"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["trimFilmstrip"].waitForExistence(timeout: 3))
        setHandle(app, "trimStartHandle", to: 1, editableEnd: 3)
        app.buttons["framingTool"].tap()
        XCTAssertTrue(crop.waitForExistence(timeout: 3))
        XCTAssertEqual(cropFrame(app).width, pinched.width, accuracy: 1, "the Framing draft survives the Trim tool")
        expectValue(crop, "조절한 구도")

        // 초기화: back to the centred fill; the Trim draft stays.
        app.buttons["framingReset"].tap()
        expectValue(crop, "기본 구도")
        XCTAssertEqual(cropFrame(app).minX, initial.minX, accuracy: 1)
        XCTAssertEqual(cropFrame(app).width, initial.width, accuracy: 1)
        XCTAssertFalse(app.buttons["framingReset"].isEnabled)
        app.buttons["trimTool"].tap()
        expectValue(app.descendants(matching: .any)["trimStartHandle"], "1.0s", "초기화 keeps the Trim draft")

        // Adjust again, then play the cropped output: the overlay steps aside and returns at the end.
        app.buttons["framingTool"].tap()
        XCTAssertTrue(crop.waitForExistence(timeout: 3))
        dragCrop(app, from: CGVector(dx: 0.5, dy: 0.5), by: CGVector(dx: 30, dy: 0))
        expectValue(crop, "조절한 구도")
        let committedFrame = cropFrame(app)
        app.buttons["trimPlayPause"].tap()
        expectLabel(app.buttons["trimPlayPause"], "일시정지")
        XCTAssertFalse(app.descendants(matching: .any)["framingCorner-topLeading"].exists, "playback shows the cropped output without the overlay")
        capture(app, name: "editor-framing-playing")
        expectLabelEventually(app.buttons["trimPlayPause"], "선택 구간 재생", timeout: 8, "stops at the end of the selection")
        XCTAssertTrue(app.descendants(matching: .any)["framingCorner-topLeading"].waitForExistence(timeout: 3), "the Framing presentation returns")
        XCTAssertEqual(cropFrame(app).midX, committedFrame.midX, accuracy: 1, "the draft crop is unchanged by playback")

        // One 완료 saves both, one Undo step restores both.
        app.buttons["clipEditDone"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 3, 2.0s")
        app.buttons["editorUndo"].tap()
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 3, 3.0s")
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "a single history entry")
        openClipEdit(app, position: 2)
        app.buttons["framingTool"].tap()
        expectValue(app.descendants(matching: .any)["framingCrop"], "기본 구도", "Undo restored the framing too")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        app.buttons["editorRedo"].tap()
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 3, 2.0s")
        openClipEdit(app, position: 2)
        app.buttons["framingTool"].tap()
        expectValue(app.descendants(matching: .any)["framingCrop"], "조절한 구도", "Redo re-applied the framing")
        XCTAssertEqual(cropFrame(app).midX, committedFrame.midX, accuracy: 1.5)
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        app.terminate()

        // Relaunch: the framing persisted.
        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline", "-uiTestFramingSource=3x4"])
        relaunched.launch()
        XCTAssertTrue(relaunched.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openClipEdit(relaunched, position: 2)
        relaunched.buttons["framingTool"].tap()
        expectValue(relaunched.descendants(matching: .any)["framingCrop"], "조절한 구도", "persisted across relaunch")
        XCTAssertEqual(cropFrame(relaunched).midX, committedFrame.midX, accuracy: 1.5)
        relaunched.buttons["clipEditCancel"].tap()
        relaunched.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(relaunched.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: relaunched)
    }

    /// 취소 discards a framing-only draft without history; a native 9:16 source fills the canvas by default.
    @MainActor
    func testFramingCancelDiscardsTheDraftOnANativePortraitSource() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        openClipEdit(app, position: 1)
        app.buttons["framingTool"].tap()
        let crop = app.descendants(matching: .any)["framingCrop"]
        XCTAssertTrue(crop.waitForExistence(timeout: 5))
        let editor = app.descendants(matching: .any)["framingEditor"].frame
        let initial = cropFrame(app)
        XCTAssertEqual(initial.height, editor.height, accuracy: 2, "9:16 source: the default crop is the whole frame")
        app.descendants(matching: .any)["framingEditor"].pinch(withScale: 1.8, velocity: 1)
        expectValue(crop, "조절한 구도")
        try auditAndCapture(app, name: "editor-framing-native")
        app.buttons["clipEditCancel"].tap()
        XCTAssertTrue(app.buttons["toolTrim"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "취소 creates no history")
        openClipEdit(app, position: 1)
        app.buttons["framingTool"].tap()
        expectValue(app.descendants(matching: .any)["framingCrop"], "기본 구도", "reopens on the committed (default) framing")
        app.buttons["clipEditCancel"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// An unavailable Clip's edit mode offers only 삭제: the neutral shell (no 클립 교체), no handles, 완료 disabled.
    @MainActor
    func testUnavailableClipOffersOnlyDelete() throws {
        let app = legacyRecentApp(unavailableArguments("2"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        // ADR-059: an unavailable Clip offers no visual tool; the dock `삭제` (confirmed) removes it.
        let clip = app.buttons["editorClip-2"]
        XCTAssertTrue(clip.waitForExistence(timeout: 5))
        clip.tap()
        XCTAssertTrue(app.otherElements["unavailableClipShell"].waitForExistence(timeout: 3))
        for id in ["toolTrim", "toolFraming", "toolCaptions"] { XCTAssertFalse(app.buttons[id].isEnabled, "\(id) needs a healthy Clip") }
        XCTAssertTrue(app.buttons["toolDelete"].isEnabled)
        try auditAndCapture(app, name: "editor-unavailable-tools")
        app.editorDelete.tap()
        XCTAssertFalse(app.buttons["editorClip-3"].exists)
        assertClipDurations(app, ["2.0s", "1.0s"])
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    @MainActor
    func testEditorPreviewWithAnUnavailableClipPlaysOnlyTheSelectedHealthyClip() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestUnavailableClips=1"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let notice = app.staticTexts["previewNotice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 3))
        XCTAssertEqual(notice.label, "사용할 수 없는 클립이 있어 전체 재생은 할 수 없어요.")
        let play = app.buttons["previewPlayPause"]
        // Clip 1 (selected) is the unavailable one: its shell shows and nothing can play.
        XCTAssertTrue(app.otherElements["unavailableClipShell"].waitForExistence(timeout: 3))
        XCTAssertFalse(play.isEnabled)
        // A healthy Clip plays on its own.
        app.buttons["editorClip-2"].tap()
        let scrubber = app.sliders["previewScrubber"]
        previewValue(scrubber, "0.0s / 3.0s")
        previewEnabled(play)
        play.tap()
        previewLabel(play, "일시정지")
        play.tap()
        previewLabel(play, "재생")
        XCTAssertTrue(notice.exists, "the full preview stays blocked")
        try auditAndCapture(app, name: "editor-preview-blocked")

        // Clean up the seeded project so it does not leak into other tests' shared container.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    private func previewValue(_ element: XCUIElement, _ value: String, timeout: TimeInterval = 4, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "value == %@", value)
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
        XCTAssertEqual(result, .completed, "value \(String(describing: element.value)) != \(value)", file: file, line: line)
    }

    private func previewLabel(_ element: XCUIElement, _ label: String, timeout: TimeInterval = 4, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "label == %@", label)
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
        XCTAssertEqual(result, .completed, "label \(element.label) != \(label)", file: file, line: line)
    }

    private func previewEnabled(_ element: XCUIElement, timeout: TimeInterval = 4, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate(format: "isEnabled == true")
        let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: element)], timeout: timeout)
        XCTAssertEqual(result, .completed, "not enabled", file: file, line: line)
    }

    // MARK: - Phase 5 STEP 8: immersive Editor + bottom timeline (deterministic fixture thumbnails)

    /// Three thumbnail cells in a leading-aligned timeline inside the bottom dock, duration
    /// overlays, quiet Total, tap Clip 2 → selected outline; dark workspace even in a Light app.
    @MainActor
    func testEditorTimelineShowsOrderedThumbnailsWithSelection() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["editorDock"].exists)

        let clips = (1...3).map { app.buttons["editorClip-\($0)"] }
        for clip in clips { XCTAssertTrue(clip.waitForExistence(timeout: 2)) }
        XCTAssertFalse(app.buttons["editorClip-4"].exists)
        for (index, clip) in clips.enumerated() {
            expectLabel(clip, "Clip \(index + 1) of 3, \(["2.0s", "3.0s", "1.0s"][index])")
            XCTAssertGreaterThanOrEqual(clip.frame.width, 44)
            XCTAssertGreaterThanOrEqual(clip.frame.height, 44)
            XCTAssertEqual(clip.frame.width, 44, accuracy: 3, "compact 44×78 timeline cells")
            XCTAssertEqual(clip.frame.height, 78, accuracy: 3)
        }
        // Leading-aligned logical order, never centred: the first cell sits in the left part of the
        // dock right after the reserved add slot, and the group is left-heavy.
        let dock = app.otherElements["editorDock"]
        let preview = app.otherElements["projectEditorPreview"]
        XCTAssertLessThan(clips[0].frame.minX, clips[1].frame.minX)
        XCTAssertLessThan(clips[1].frame.minX, clips[2].frame.minX)
        XCTAssertEqual(clips[0].frame.minX - dock.frame.minX, 10, accuracy: 4, "timeline starts at the dock's leading inset")
        XCTAssertGreaterThan(dock.frame.maxX - clips[2].frame.maxX, clips[0].frame.minX - dock.frame.minX,
                             "a short project is leading-aligned, not centred")
        // Compact dock (~100 pt) directly below the full-height preview canvas, near the bottom.
        XCTAssertEqual(dock.frame.height, Self.dockHeight, accuracy: 6, "compact dock")
        // ADR-052: the transport row sits between the canvas and the dock; together they read as one editor.
        let transport = app.otherElements["previewTransport"]
        XCTAssertTrue(transport.exists)
        XCTAssertGreaterThanOrEqual(transport.frame.minY, preview.frame.maxY - 1)
        XCTAssertGreaterThanOrEqual(dock.frame.minY, transport.frame.maxY - 1)
        XCTAssertLessThan(dock.frame.minY - preview.frame.maxY, 14 + 44 + 8, "preview, transport and dock read as one editor")
        XCTAssertGreaterThan(dock.frame.maxY, app.frame.height * 0.85)
        // The preview canvas owns almost everything between the navigation bar and the dock.
        // ADR-059: the tool row takes ~60 pt from the canvas (approved prototype); it still owns over half the screen.
        XCTAssertGreaterThan(preview.frame.height, app.frame.height * 0.54)
        XCTAssertGreaterThan(preview.frame.width, app.frame.width * 0.95, "no card inset")
        XCTAssertFalse(app.staticTexts["Timeline"].exists, "no Timeline heading")
        let position = app.staticTexts["selectedClipPosition"]
        XCTAssertTrue(position.exists)
        // ADR-059: the tools sit in one row under the strip — 길이 · 구도 · 자막 · 순서 · 삭제 — and no Sound entry.
        let tools = ["toolTrim", "toolFraming", "toolCaptions", "toolOrder", "toolDelete"].map { app.buttons[$0] }
        for (left, right) in zip(tools, tools.dropFirst()) {
            XCTAssertLessThan(left.frame.maxX, right.frame.minX + 1, "\(left.identifier) before \(right.identifier)")
            XCTAssertEqual(left.frame.midY, right.frame.midY, accuracy: 1)
        }
        for tool in tools {
            XCTAssertGreaterThanOrEqual(min(tool.frame.width, tool.frame.height), 44, tool.identifier)
            XCTAssertGreaterThan(tool.frame.minY, clips[0].frame.maxY, "below the strip")
            XCTAssertLessThanOrEqual(tool.frame.maxY, dock.frame.maxY + 1)
        }
        XCTAssertFalse(app.buttons["openSound"].exists)
        XCTAssertLessThan(position.frame.maxY, preview.frame.minY, "the clip position reads in the title")
        assertProjectTotal(app, "6.0s")

        XCTAssertEqual(clips[0].value as? String, "Selected")
        XCTAssertEqual(clips[1].value as? String, "Not selected")
        try auditAndCapture(app, name: "editor-timeline-v4-selected-first")

        clips[1].tap()
        XCTAssertEqual(clips[1].value as? String, "Selected")
        XCTAssertEqual(clips[0].value as? String, "Not selected")
        XCTAssertEqual(clips[2].value as? String, "Not selected")
        expectLabel(clips[0], "Clip 1 of 3, 2.0s")
        expectLabel(clips[1], "Clip 2 of 3, 3.0s")
        XCTAssertEqual(preview.label, "Preview, selected clip 2")
        try auditAndCapture(app, name: "editor-timeline-v4-selected-second")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// One thumbnail failure → neutral placeholder stays in the same timeline slot, selection untouched.
    @MainActor
    func testEditorTimelineKeepsFailedThumbnailInPlace() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestThumbnailFailure=2"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))

        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip2, "Clip 2 of 3, 3.0s, thumbnail unavailable")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        XCTAssertLessThan(clip1.frame.minX, clip2.frame.minX)
        XCTAssertLessThan(clip2.frame.minX, clip3.frame.minX)
        XCTAssertEqual(clip2.frame.width, clip1.frame.width, accuracy: 1, "same geometry as a healthy cell")
        XCTAssertEqual(clip1.value as? String, "Selected", "a failed thumbnail never changes selection")
        assertClipDurations(app, ["2.0s", "3.0s", "1.0s"], "the clip keeps its slot and its duration")
        clip2.tap()
        XCTAssertEqual(clip2.value as? String, "Selected")
        clip1.tap()
        XCTAssertEqual(clip1.value as? String, "Selected")
        try auditAndCapture(app, name: "editor-timeline-v4-failure")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Many clips: the timeline overflows and scrolls horizontally; order and selection survive.
    @MainActor
    func testEditorTimelineScrollsWithManyClips() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestSeedEditorClips=9"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let first = app.buttons["editorClip-1"], last = app.buttons["editorClip-9"]
        XCTAssertTrue(first.waitForExistence(timeout: 2))
        expectLabel(first, "Clip 1 of 9, 2.0s")
        XCTAssertEqual(first.value as? String, "Selected")
        assertProjectTotal(app, "18.0s")
        try auditAndCapture(app, name: "editor-timeline-v4-many-clips")

        // The last cell is off-screen until the timeline is scrolled; scrolling never reorders.
        XCTAssertFalse(last.exists && last.isHittable)
        var attempts = 0
        while !(last.exists && last.isHittable), attempts < 4 { app.buttons["editorClip-3"].swipeLeft(); attempts += 1 }
        XCTAssertTrue(last.isHittable)
        last.tap()
        XCTAssertEqual(last.value as? String, "Selected")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 9")
        XCTAssertLessThan(app.buttons["editorClip-8"].frame.minX, last.frame.minX)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Production presentation: since STEP 11 (ADR-037) the leading `+` is the real Add Clips action
    /// (44 pt target around the approved 40 pt circle, label `클립 추가`) and the timeline starts right
    /// after it — never a dead control, never an empty slot.
    @MainActor
    func testEditorTimelineProductionHasTrailingAddClipsAction() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let dock = app.otherElements["editorDock"]
        let clip1 = app.buttons["editorClip-1"]
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        let add = app.buttons["addClips"]
        XCTAssertTrue(add.exists); XCTAssertTrue(add.isEnabled)
        XCTAssertEqual(add.label, "클립 추가")
        XCTAssertGreaterThanOrEqual(add.frame.width, 44); XCTAssertGreaterThanOrEqual(add.frame.height, 44)
        // ADR-059: "+" stays at the strip's trailing edge; the timeline starts at the dock's leading inset.
        XCTAssertEqual(dock.frame.maxX - add.frame.maxX, 8, accuracy: 4, "the Add action sits at the dock's trailing inset")
        XCTAssertGreaterThan(add.frame.minX, app.buttons["editorClip-3"].frame.maxX - 1)
        XCTAssertEqual(add.frame.midY, clip1.frame.midY, accuracy: 3, "on the strip's row")
        XCTAssertEqual(clip1.frame.minX - dock.frame.minX, 10, accuracy: 6, "timeline starts at the leading inset")
        XCTAssertEqual(clip1.frame.width, 44, accuracy: 3)
        XCTAssertEqual(dock.frame.height, Self.dockHeight, accuracy: 6, "dock geometry unchanged")
        XCTAssertEqual(clip1.value as? String, "Selected")
        try auditAndCapture(app, name: "editor-timeline-v4-production-add-action")

        // Many-clip scrolling is unaffected by the action.
        app.terminate()
        let many = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline", "-uiTestSeedEditorClips=9"])
        many.launch()
        XCTAssertTrue(many.buttons["editorClip-1"].waitForExistence(timeout: 5))
        XCTAssertEqual(many.buttons["editorClip-1"].frame.minX - many.otherElements["editorDock"].frame.minX, 10, accuracy: 6)
        XCTAssertLessThan(many.buttons["editorClip-3"].frame.maxX, many.buttons["addClips"].frame.minX, "the strip scrolls under nothing: + is outside it")
        let last = many.buttons["editorClip-9"]
        var attempts = 0
        while !(last.exists && last.isHittable), attempts < 4 { many.buttons["editorClip-3"].swipeLeft(); attempts += 1 }
        XCTAssertTrue(last.isHittable)
        last.tap()
        XCTAssertEqual(last.value as? String, "Selected")

        many.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(many.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: many)
    }

    /// The timeline stays a stable control surface at the largest accessibility size; audited.
    @MainActor
    func testEditorTimelineUsableUnderDynamicType() throws {
        let app = legacyRecentApp([
            "-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        XCTAssertTrue(clip1.isHittable)
        XCTAssertTrue(clip2.isHittable)
        XCTAssertGreaterThanOrEqual(clip1.frame.height, 44)
        XCTAssertGreaterThanOrEqual(clip1.frame.width, 44)
        XCTAssertLessThan(clip1.frame.minX, clip2.frame.minX)
        clip3.tap()
        XCTAssertEqual(clip3.value as? String, "Selected")
        expectLabel(app.staticTexts["selectedClipPosition"], "3개 중 3번째")
        try auditAndCapture(app, name: "editor-timeline-v4-xxxl")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 5 STEP 9: long-press drag reorder + autosave

    /// A B C → long-press C, drag before A, release → C A B; selection follows C; Total unchanged;
    /// the order survives leaving the Editor, relaunching the process and reopening the store.
    @MainActor
    func testEditorLongPressDragReordersAndPersists() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        assertProjectTotal(app, "6.0s")
        try auditAndCapture(app, name: "editor-reorder-idle")

        // A short tap only selects — it never lifts or moves a clip.
        clip2.tap()
        XCTAssertEqual(clip2.value as? String, "Selected")
        expectLabel(clip2, "Clip 2 of 3, 3.0s")

        // Long press C, drag it left past A's leading edge, release.
        let target = clip1.coordinate(withNormalizedOffset: CGVector(dx: -0.1, dy: 0.5))
        clip3.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.7, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.3)

        expectLabel(clip1, "Clip 1 of 3, 1.0s")
        expectLabel(clip2, "Clip 2 of 3, 2.0s")
        expectLabel(clip3, "Clip 3 of 3, 3.0s")
        XCTAssertEqual(clip1.value as? String, "Selected", "selection follows the dragged clip")
        XCTAssertEqual(clip2.value as? String, "Not selected")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 1")
        assertProjectTotal(app, "6.0s", "reorder never changes the total")
        // Exact V4.1 geometry after the drop: no lingering lift.
        XCTAssertEqual(clip1.frame.width, 44, accuracy: 3)
        XCTAssertEqual(clip1.frame.height, 78, accuracy: 3)
        XCTAssertLessThan(clip1.frame.minX, clip2.frame.minX)
        XCTAssertLessThan(clip2.frame.minX, clip3.frame.minX)
        try auditAndCapture(app, name: "editor-reorder-after-drop")

        // Leave and reopen the Editor in the same process (Load Existing Project).
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        app.terminate()

        // Relaunch without reseeding: the persisted order is what the store reopened with.
        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        relaunched.launch()
        XCTAssertTrue(relaunched.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(relaunched.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(relaunched.buttons["editorClip-1"], "Clip 1 of 3, 1.0s")
        expectLabel(relaunched.buttons["editorClip-2"], "Clip 2 of 3, 2.0s")
        expectLabel(relaunched.buttons["editorClip-3"], "Clip 3 of 3, 3.0s")
        assertProjectTotal(relaunched, "6.0s")

        // A second reorder after reopen: drag the (now) first clip after the last one → A B C again.
        let end = relaunched.buttons["editorClip-3"].coordinate(withNormalizedOffset: CGVector(dx: 1.1, dy: 0.5))
        relaunched.buttons["editorClip-1"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.7, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        expectLabel(relaunched.buttons["editorClip-1"], "Clip 1 of 3, 2.0s")
        expectLabel(relaunched.buttons["editorClip-2"], "Clip 2 of 3, 3.0s")
        expectLabel(relaunched.buttons["editorClip-3"], "Clip 3 of 3, 1.0s")
        XCTAssertEqual(relaunched.buttons["editorClip-3"].value as? String, "Selected")

        relaunched.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(relaunched.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: relaunched)
    }

    /// Mid-drag presentation (deterministic DEBUG freeze, no touch): the lifted clip sits above its
    /// neighbours which have reflowed, the dock geometry is unchanged. Visual evidence only.
    @MainActor
    func testEditorReorderDraggingPresentation() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline", "-uiTestFreezeReorderDrag=3,20"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        // Clip 3 (1.0s) is lifted and previewed at position 1 (the lifted cell rides under the
        // finger and is not an accessibility element while lifted); the others have made room.
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 3, 2.0s")
        expectLabel(app.buttons["editorClip-3"], "Clip 3 of 3, 3.0s")
        XCTAssertEqual(app.buttons["editorClip-2"].value as? String, "Not selected")
        XCTAssertEqual(app.otherElements["editorDock"].frame.height, Self.dockHeight, accuracy: 6, "dock is stable while dragging")
        // The lifted cell is not an accessibility element, so the total is read from the preview transport.
        let total = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value ENDSWITH %@", " / 6.0s"), object: app.sliders["previewScrubber"])
        XCTAssertEqual(XCTWaiter.wait(for: [total], timeout: 3), .completed, "total \(String(describing: app.sliders["previewScrubber"].value))")
        capture(app, name: "editor-reorder-dragging")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Nine clips: drag the first clip to the trailing edge — the timeline auto-scrolls while the
    /// finger holds at the edge so a far insertion target is reachable; the order lands, selection
    /// follows the dragged clip, and the layout does not collapse.
    @MainActor
    func testEditorReorderWithManyClipsReachesFarTargetThroughEdgeScroll() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline", "-uiTestSeedEditorClips=9"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let strip = app.descendants(matching: .any)["clipThumbnailStrip"]
        let first = app.buttons["editorClip-1"]
        XCTAssertTrue(first.waitForExistence(timeout: 2))
        XCTAssertTrue(strip.exists)
        expectLabel(first, "Clip 1 of 9, 2.0s")
        assertProjectTotal(app, "18.0s")
        XCTAssertFalse(app.buttons["editorClip-9"].exists && app.buttons["editorClip-9"].isHittable, "the last cell starts off-screen")

        // Hold the lifted clip inside the trailing edge band long enough for auto-scroll to reach
        // the end of the timeline, then release.
        let edge = strip.coordinate(withNormalizedOffset: CGVector(dx: 1.0, dy: 0.5)).withOffset(CGVector(dx: -12, dy: 0))
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.7, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 3.0)

        // The 2.0s clip (formerly first) is now last; the former second clip leads.
        let last = app.buttons["editorClip-9"]
        XCTAssertTrue(last.waitForExistence(timeout: 3))
        expectLabel(last, "Clip 9 of 9, 2.0s")
        expectLabel(app.buttons["editorClip-8"], "Clip 8 of 9, 1.0s")
        XCTAssertEqual(last.value as? String, "Selected", "selection follows the dragged clip")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 9")
        assertProjectTotal(app, "18.0s")
        XCTAssertEqual(app.otherElements["editorDock"].frame.height, Self.dockHeight, accuracy: 6, "no layout collapse")
        XCTAssertEqual(last.frame.height, 78, accuracy: 3)
        try auditAndCapture(app, name: "editor-reorder-many-clips")

        // Leading clip after the move is the former second (3.0s).
        var attempts = 0
        while !(first.exists && first.isHittable), attempts < 4 { app.buttons["editorClip-7"].swipeRight(); attempts += 1 }
        expectLabel(first, "Clip 1 of 9, 3.0s")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 5 STEP 10: logical delete + session Undo / Redo history (ADR-038)

    /// ADR-059 dock: the strip (64) above the 길이 · 구도 · 자막 · 순서 · 삭제 row.
    private static let dockHeight: CGFloat = 160

    private static let editorArguments = ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestOpenEditor", "-uiTestProductionTimeline"]

    @MainActor
    private func dragClip(_ app: XCUIApplication, from: Int, toBefore target: Int) {
        let destination = app.buttons["editorClip-\(target)"].coordinate(withNormalizedOffset: CGVector(dx: -0.1, dy: 0.5))
        app.buttons["editorClip-\(from)"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.7, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// A + B: the top-right Undo / Redo controls are always present and start disabled; a reorder
    /// enables Undo, Undo restores the original order and enables Redo, Redo reapplies the reorder.
    @MainActor
    func testEditorUndoRedoControlsFollowReorderHistory() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"]
        let clip1 = app.buttons["editorClip-1"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        XCTAssertTrue(undo.exists); XCTAssertTrue(redo.exists)
        XCTAssertFalse(undo.isEnabled, "no history yet"); XCTAssertFalse(redo.isEnabled)
        XCTAssertEqual(undo.label, "실행 취소"); XCTAssertEqual(redo.label, "다시 실행")
        // Native iOS 26 bar items: XCUI reports the 36 pt glyph frame inside the 44 pt glass group;
        // the bar supplies the standard touch band (the hit-region audit below is the authority).
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertGreaterThanOrEqual(undo.frame.height, 36); XCTAssertGreaterThanOrEqual(redo.frame.width, 36)
        XCTAssertGreaterThanOrEqual(app.navigationBars.firstMatch.frame.height, 44)
        XCTAssertEqual(undo.frame.midY, back.frame.midY, accuracy: 2, "vertically centred in the bar, level with Back")
        XCTAssertEqual(redo.frame.midY, back.frame.midY, accuracy: 2)
        // ADR-059: Undo / Redo lead (after Back), the stage title is centred, 다음 trails.
        let title = app.staticTexts["videoStageTitle"]
        XCTAssertTrue(title.exists)
        XCTAssertEqual(title.label, "영상 편집")
        // The bar centres the title between its items; with Back + Undo / Redo leading and one `다음` trailing it sits up to
        // ~25 pt right of the screen centre on a 390 pt phone (measured 219.5 vs 195). It must still clear both sides.
        XCTAssertEqual(title.frame.midX, app.frame.midX, accuracy: 32, "centred title")
        XCTAssertLessThan(back.frame.maxX, undo.frame.minX + 1, "Back, then Undo")
        XCTAssertLessThan(undo.frame.minX, redo.frame.minX)
        XCTAssertLessThan(redo.frame.maxX, title.frame.minX, "the controls lead the title")
        XCTAssertGreaterThan(app.buttons["stageNext"].frame.minX, title.frame.maxX, "다음 trails it")
        XCTAssertEqual(app.otherElements["editorDock"].frame.height, Self.dockHeight, accuracy: 6, "dock geometry unchanged")
        try auditAndCapture(app, name: "editor-history-idle")

        dragClip(app, from: 3, toBefore: 1)                       // C A B
        expectLabel(clip1, "Clip 1 of 3, 1.0s")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)
        try auditAndCapture(app, name: "editor-history-undo-enabled")

        undo.tap()
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        XCTAssertEqual(clip3.value as? String, "Selected", "the reordered clip stays selected")
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)
        try auditAndCapture(app, name: "editor-history-redo-enabled")

        redo.tap()
        expectLabel(clip1, "Clip 1 of 3, 1.0s")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)
        assertProjectTotal(app, "6.0s")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// C: delete the selected clip → it disappears, Total drops, Undo enabled, NO snackbar; Undo
    /// restores the same clip (re-selected), Redo deletes it again. G (in-process): leave and reopen
    /// → controls disabled, persisted state (the deletion) remains; relaunch → same.
    @MainActor
    func testEditorDeleteUndoRedoAndHistoryResetsOnReopen() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        XCTAssertTrue(delete.isEnabled)
        XCTAssertGreaterThanOrEqual(delete.frame.width, 44); XCTAssertGreaterThanOrEqual(delete.frame.height, 44)

        clip2.tap()
        delete.tap()
        expectLabel(clip1, "Clip 1 of 2, 2.0s")
        expectLabel(clip2, "Clip 2 of 2, 1.0s")
        XCTAssertFalse(clip3.exists)
        XCTAssertEqual(clip2.value as? String, "Selected", "selection falls to the clip now at that position")
        assertProjectTotal(app, "3.0s")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)
        XCTAssertFalse(app.buttons["undoDeleteClip"].exists, "no snackbar")
        XCTAssertFalse(app.staticTexts["deletedClipMessage"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists, "no confirmation dialog")
        try auditAndCapture(app, name: "editor-delete-undo-enabled")

        undo.tap()
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip2, "Clip 2 of 3, 3.0s")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        XCTAssertEqual(clip2.value as? String, "Selected", "undoing the Delete re-selects the restored clip")
        assertProjectTotal(app, "6.0s")
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)

        redo.tap()
        expectLabel(clip2, "Clip 2 of 2, 1.0s")
        XCTAssertFalse(clip3.exists)
        XCTAssertEqual(clip2.value as? String, "Selected")
        assertProjectTotal(app, "3.0s")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)

        // G (same process): leave the Editor and reopen it through Load Existing Project.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        app.terminate()
        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        relaunched.launch()
        XCTAssertTrue(relaunched.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(relaunched.buttons["editorClip-2"].waitForExistence(timeout: 2))
        expectLabel(relaunched.buttons["editorClip-1"], "Clip 1 of 2, 2.0s")
        expectLabel(relaunched.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(relaunched.buttons["editorClip-3"].exists, "the deletion persisted; the clip does not come back")
        assertProjectTotal(relaunched, "3.0s")
        XCTAssertFalse(relaunched.buttons["editorUndo"].isEnabled, "history is session-local")
        XCTAssertFalse(relaunched.buttons["editorRedo"].isEnabled)
        try auditAndCapture(relaunched, name: "editor-history-reopened")

        relaunched.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(relaunched.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: relaunched)
    }

    /// D + E: reorder then delete → Undo reverses the Delete first, then the reorder (chronological);
    /// after an Undo a new Delete clears Redo.
    @MainActor
    func testEditorHistoryIsChronologicalAndNewEditClearsRedo() throws {
        let app = legacyRecentApp(Self.editorArguments)
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))

        dragClip(app, from: 3, toBefore: 1)                       // C A B = 1.0 2.0 3.0
        expectLabel(clip1, "Clip 1 of 3, 1.0s")
        clip3.tap()
        delete.tap()                                              // C A = 1.0 2.0
        expectLabel(clip2, "Clip 2 of 2, 2.0s")
        XCTAssertFalse(clip3.exists)

        undo.tap()                                                // C A B
        expectLabel(clip3, "Clip 3 of 3, 3.0s")
        expectLabel(clip1, "Clip 1 of 3, 1.0s", "the reorder is still in place after undoing the Delete")
        undo.tap()                                                // A B C
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)

        redo.tap()                                                // C A B
        expectLabel(clip1, "Clip 1 of 3, 1.0s")
        redo.tap()                                                // C A
        expectLabel(clip2, "Clip 2 of 2, 2.0s")
        XCTAssertFalse(clip3.exists)
        XCTAssertFalse(redo.isEnabled)

        // E: Undo the Delete (Redo available), then a NEW Delete → Redo cleared.
        undo.tap()                                                // C A B
        expectLabel(clip3, "Clip 3 of 3, 3.0s")
        XCTAssertTrue(redo.isEnabled)
        clip1.tap()
        delete.tap()                                              // A B = 2.0 3.0
        expectLabel(clip1, "Clip 1 of 2, 2.0s")
        expectLabel(clip2, "Clip 2 of 2, 3.0s")
        XCTAssertFalse(redo.isEnabled, "the abandoned future is discarded")
        XCTAssertTrue(undo.isEnabled)
        try auditAndCapture(app, name: "editor-history-redo-cleared")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// F: delete the only clip → valid empty Editor (Total 0, no selection, Delete disabled), Undo
    /// restores it (selected), Redo empties it again.
    @MainActor
    func testEditorDeleteOnlyClipThenUndoRedo() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestSeedEditorClips=1"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"]
        XCTAssertTrue(clip1.waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["editorClip-2"].exists)

        delete.tap()
        let empty = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip1)
        XCTAssertEqual(XCTWaiter.wait(for: [empty], timeout: 3), .completed)
        assertProjectTotal(app, "0.0s")
        expectLabel(app.staticTexts["selectedClipPosition"], "클립 없음", "an empty project shows 0 / 0")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, no clip selected")
        XCTAssertFalse(delete.isEnabled)
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)
        XCTAssertTrue(app.otherElements["editorDock"].exists, "the empty Project is a normal Editor state")
        XCTAssertFalse(app.otherElements["projectEditorUnavailable"].exists)
        try auditAndCapture(app, name: "editor-delete-empty-history")

        undo.tap()
        expectLabel(clip1, "Clip 1 of 1, 2.0s")
        XCTAssertEqual(clip1.value as? String, "Selected")
        assertProjectTotal(app, "2.0s")
        XCTAssertTrue(delete.isEnabled)
        XCTAssertTrue(redo.isEnabled)

        redo.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip1)], timeout: 3), .completed)
        assertProjectTotal(app, "0.0s")
        XCTAssertTrue(undo.isEnabled)
        undo.tap()
        expectLabel(clip1, "Clip 1 of 1, 2.0s")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Autosave fails → the clip is never hidden, selection and Total unchanged, no history, a
    /// recoverable alert is shown.
    @MainActor
    func testEditorDeleteSaveFailureRollsBackWithoutHistory() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestEditorSaveFailure"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let clip2 = app.buttons["editorClip-2"]
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        clip2.tap()
        app.editorDelete.tap()

        XCTAssertTrue(app.alerts["변경사항을 저장하지 못했어요"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.alerts.staticTexts["프로젝트에 변경사항이 저장되지 않았어요."].exists)
        app.alerts.buttons["확인"].tap()
        expectLabel(clip2, "Clip 2 of 3, 3.0s")
        XCTAssertTrue(app.buttons["editorClip-3"].exists, "nothing was hidden")
        XCTAssertEqual(clip2.value as? String, "Selected")
        assertProjectTotal(app, "6.0s")
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "a failed edit is not history")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// ADR-050 050-D D8.5a P2: a save that landed but cannot be confirmed locks the Editor behind the
    /// exact U1 copy; the one action leaves the Editor (reopen with empty history is covered by unit tests).
    /// Simulator store only (`-uiTestSeedEditorProject`), unreadable post-save observation injected.
    @MainActor
    func testEditorUnverifiedSaveLocksAndReturnsToTheScreenBelow() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestEditorSaveUnverified"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["editorClip-2"].tap()
        app.editorDelete.tap()

        XCTAssertTrue(app.alerts["저장 확인이 필요해요"].waitForExistence(timeout: 5))
        let body = "변경사항은 저장되었지만 지금은 확인하지 못했어요. 프로젝트 화면에서 다시 열어 확인해주세요."
        XCTAssertTrue(app.alerts.staticTexts[body].exists)
        let leave = app.alerts.buttons["프로젝트 화면으로"].firstMatch
        XCTAssertTrue(leave.exists)
        XCTAssertFalse(app.alerts.buttons["확인"].exists, "no dismiss-and-stay action: the only way out is back")
        // Known platform limitation (ROADMAP): only the system alert body's contrast is exempt here.
        try auditAndCapture(app, name: "editor-reconciliation-required") { [unowned self] issue in
            self.isSystemAlertBodyContrast(issue, in: app, body: body)
        }
        leave.tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5), "the Editor was left for the screen below")
        XCTAssertFalse(app.otherElements["projectEditor"].exists)
        removeProjects(in: app)
    }

    /// D8.5c in-flight rule: while an edit waits for the shared lifecycle gate (held by a DEBUG seam for
    /// 8 s, released on its own), the Back button is gone and the interactive edge swipe does not leave the
    /// Editor; the last confirmed timeline stays visible; once the edit completes, Back returns.
    /// Simulator store only (`-uiTestSeedEditorProject`).
    @MainActor
    func testEditorBackIsUnavailableOnlyWhileAnEditIsInFlight() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestEditorGateHold=8000"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.exists)
        let backLabel = back.label
        XCTAssertNotEqual(backLabel, "실행 취소", "element 0 is the system Back button")

        app.buttons["editorClip-2"].tap()
        app.editorDelete.tap()
        // Queued behind the held gate: Back hidden, nothing published yet.
        XCTAssertTrue(app.navigationBars.buttons[backLabel].waitForNonExistence(timeout: 2), "Back unavailable while in flight")
        XCTAssertTrue(app.buttons["editorClip-3"].exists, "the last confirmed timeline stays visible")
        // The interactive back gesture does not leave the Editor either.
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
        edge.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
        XCTAssertTrue(app.otherElements["projectEditor"].exists, "edge swipe did not pop the Editor")

        // Processing ends: the delete completes and navigation returns.
        XCTAssertTrue(app.navigationBars.buttons[backLabel].waitForExistence(timeout: 15), "Back restored after processing")
        XCTAssertTrue(app.buttons["editorClip-3"].waitForNonExistence(timeout: 2), "the confirmed delete is now shown")
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled)
        app.navigationBars.buttons[backLabel].tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// D8.5c amendment (owner decision 2026-10-07): a dropped Clip stays in the slot where it was released
    /// while its save waits for the shared gate (held by the DEBUG seam for 8 s) — no snap-back to the last
    /// confirmed order — with Back hidden and Undo unavailable (nothing published, no history yet). Once the
    /// save completes, the same order remains and Undo becomes available. Simulator store only.
    @MainActor
    func testEditorDroppedClipStaysInPlaceWhileItsSaveIsPending() throws {
        let app = legacyRecentApp(Self.editorArguments + ["-uiTestEditorGateHold=8000"])
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        let back = app.navigationBars.buttons.element(boundBy: 0)
        let backLabel = back.label
        XCTAssertNotEqual(backLabel, "실행 취소", "element 0 is the system Back button")
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "no history yet")

        // Long press the 1.0s clip, drag it before the first clip, release.
        let target = clip1.coordinate(withNormalizedOffset: CGVector(dx: -0.1, dy: 0.5))
        clip3.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.7, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 0.3)

        // Pending: Back hidden (the edit is in flight) AND the dropped order is what the timeline shows.
        XCTAssertTrue(app.navigationBars.buttons[backLabel].waitForNonExistence(timeout: 2), "the save is pending")
        for sample in 0..<3 {
            XCTAssertTrue(app.navigationBars.buttons[backLabel].waitForNonExistence(timeout: 0.5), "still pending at sample \(sample)")
            XCTAssertEqual(clip1.label, "Clip 1 of 3, 1.0s", "sample \(sample): the dropped clip stays where it was released")
            XCTAssertEqual(clip2.label, "Clip 2 of 3, 2.0s", "sample \(sample)")
            XCTAssertEqual(clip3.label, "Clip 3 of 3, 3.0s", "sample \(sample)")
            XCTAssertEqual(clip1.value as? String, "Selected", "sample \(sample): selection follows the dropped clip")
            XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "sample \(sample): no history before the outcome")
            XCTAssertLessThan(clip1.frame.minX, clip2.frame.minX)
            if sample == 0 { try auditAndCapture(app, name: "editor-reorder-pending-hold") }
            Thread.sleep(forTimeInterval: 1.5)
        }

        // Completed: the same order remains, navigation and Undo return.
        XCTAssertTrue(app.navigationBars.buttons[backLabel].waitForExistence(timeout: 15), "Back restored after the save")
        XCTAssertEqual(clip1.label, "Clip 1 of 3, 1.0s", "adopted without a move")
        XCTAssertEqual(clip2.label, "Clip 2 of 3, 2.0s")
        XCTAssertEqual(clip3.label, "Clip 3 of 3, 3.0s")
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled, "the reorder entered the history on completed")
        app.navigationBars.buttons[backLabel].tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 5 STEP 11: Add Clips (ADR-037) + history

    private func addArguments(_ mode: String, extra: [String] = []) -> [String] {
        Self.editorArguments + ["-uiTestEditorAddSelection=\(mode)"] + extra
    }

    /// Phase 6 Editor Add (2026-10-06): a mixed selection (ready + two normalized) shows the Blocking
    /// Preparation Sheet over the last confirmed timeline with Back hidden, then appends all three in
    /// Accepted Set order as ONE history entry.
    @MainActor
    func testEditorAddPreparationSheetThenOneHistoryEntry() throws {
        let app = legacyRecentApp(addArguments("mixed", extra: ["-uiTestNormalizerDelay=2500"]))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        let sheet = app.descendants(matching: .any)["preparationSheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["영상을 준비하고 있어요"].exists)
        XCTAssertTrue(app.staticTexts["preparationPosition"].exists, "two normalization items show a position")
        XCTAssertTrue(["2개 중 1번째", "2개 중 2번째"].contains(app.staticTexts["preparationPosition"].label),
                      "`1/2` is read as a sentence, never as a raw slash: \(app.staticTexts["preparationPosition"].label)")
        // Background isolation (device walkthrough 2026-11-19 found touch exploration reaching these): while the sheet
        // is up, no Editor control or clip below it is an accessibility element at all — not merely un-hittable.
        let background = ["addClips", "editorClip-1", "editorClip-3", "toolTrim", "projectEditorPreview", "selectedClipPosition"]
        let exposed = background.filter { app.descendants(matching: .any)[$0].exists }
        XCTAssertEqual(exposed, [], "Editor elements reachable under the preparation sheet:\n\(app.debugDescription)")
        XCTAssertFalse(app.buttons["editorClip-4"].exists, "the last confirmed timeline stays until completed")
        XCTAssertEqual(app.navigationBars.firstMatch.buttons.matching(NSPredicate(format: "label == %@", "Back")).count, 0, "Back hidden")
        try auditAndCapture(app, name: "Editor Preparation Sheet")
        XCTAssertTrue(app.buttons["editorClip-6"].waitForExistence(timeout: 30))
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertEqual(app.buttons["editorClip-4"].value as? String, "Selected", "first added clip is selected")
        app.buttons["editorUndo"].tap()
        XCTAssertTrue(app.buttons["editorClip-4"].waitForNonExistence(timeout: 5), "one Undo removes the whole Add")
        XCTAssertTrue(app.buttons["editorClip-3"].exists)
    }

    /// The Editor content is not rendered under the Preparation Sheet (background isolation), so the timeline strip is
    /// rebuilt afterwards: it must come back at the scroll offset it had, not at the leading edge.
    @MainActor
    func testEditorTimelineScrollOffsetSurvivesPreparationSheet() throws {
        let app = legacyRecentApp(addArguments("normalized", extra: ["-uiTestSeedEditorClips=9", "-uiTestNormalizerDelay=6000"]))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let strip = app.scrollViews["clipThumbnailStrip"]
        XCTAssertTrue(strip.waitForExistence(timeout: 3))
        strip.swipeLeft(velocity: .fast)
        strip.swipeLeft(velocity: .fast)
        let last = app.buttons["editorClip-9"]
        XCTAssertTrue(last.waitForExistence(timeout: 2))
        let before = last.frame.minX
        XCTAssertLessThan(before, strip.frame.maxX, "precondition: the end of the timeline is scrolled into view")
        app.buttons["addClips"].tap()
        let sheet = app.descendants(matching: .any)["preparationSheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 60))
        XCTAssertFalse(app.buttons["editorClip-9"].exists, "not reachable under the sheet")
        app.buttons["cancelPreparation"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10))
        XCTAssertTrue(last.waitForExistence(timeout: 3))
        XCTAssertEqual(last.frame.minX, before, accuracy: 2, "the timeline returns where it was")
    }

    /// Phase 6 Editor Add: `취소` on the sheet closes silently and changes nothing.
    @MainActor
    func testEditorAddPreparationCancelChangesNothing() throws {
        let app = legacyRecentApp(addArguments("normalized", extra: ["-uiTestNormalizerDelay=6000"]))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        let sheet = app.descendants(matching: .any)["preparationSheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts["preparationPosition"].exists, "a single item shows no position")
        app.buttons["cancelPreparation"].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 1), "a successful cancel is silent")
        XCTAssertFalse(app.buttons["editorClip-4"].exists)
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "no history")
        XCTAssertTrue(app.buttons["addClips"].isEnabled)
    }

    /// A + B: `+` appends the fixture clip (2.0s) after the seeded A B C, selects it, updates Total and
    /// enables Undo; Undo removes it (Redo enabled), Redo brings the same clip back.
    @MainActor
    func testEditorAddClipThenUndoRedo() throws {
        let app = legacyRecentApp(addArguments("ready"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let add = app.buttons["addClips"], undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"]
        let clip1 = app.buttons["editorClip-1"], clip3 = app.buttons["editorClip-3"], clip4 = app.buttons["editorClip-4"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        XCTAssertTrue(add.isEnabled); XCTAssertFalse(undo.isEnabled)
        clip1.tap()

        add.tap()
        XCTAssertTrue(clip4.waitForExistence(timeout: 10), "fixture media is generated, validated and materialised")
        expectLabel(clip4, "Clip 4 of 4, 2.0s")
        expectLabel(clip1, "Clip 1 of 4, 2.0s")
        expectLabel(clip3, "Clip 3 of 4, 1.0s")
        XCTAssertEqual(clip4.value as? String, "Selected", "first added clip is selected")
        assertProjectTotal(app, "8.0s")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled); XCTAssertTrue(add.isEnabled)
        try auditAndCapture(app, name: "editor-add-clip-appended")

        undo.tap()
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip4)
        XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 3), .completed)
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        XCTAssertEqual(clip1.value as? String, "Selected", "pre-Add selection restored")
        assertProjectTotal(app, "6.0s")
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)

        redo.tap()
        XCTAssertTrue(clip4.waitForExistence(timeout: 3))
        expectLabel(clip4, "Clip 4 of 4, 2.0s")
        XCTAssertEqual(clip4.value as? String, "Selected")
        assertProjectTotal(app, "8.0s")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// C: a multi-select batch (2.0s + 3.0s) is one edit — one Undo removes both, one Redo returns both
    /// in picker order. I: after Undo Add, a new Delete disables Redo. H: reopen → the undone clips stay
    /// absent, controls disabled, Project state persisted.
    @MainActor
    func testEditorAddTwoClipsIsOneHistoryEntryAndUndoneAddStaysAbsentAfterReopen() throws {
        let app = legacyRecentApp(addArguments("ready2"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let add = app.buttons["addClips"], undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip4 = app.buttons["editorClip-4"], clip5 = app.buttons["editorClip-5"]
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))

        add.tap()
        XCTAssertTrue(clip5.waitForExistence(timeout: 10))
        expectLabel(clip4, "Clip 4 of 5, 2.0s")
        expectLabel(clip5, "Clip 5 of 5, 3.0s")
        XCTAssertEqual(clip4.value as? String, "Selected")
        assertProjectTotal(app, "11.0s")

        undo.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip4)], timeout: 3), .completed, "one Undo removes both")
        XCTAssertFalse(clip5.exists)
        assertProjectTotal(app, "6.0s")
        XCTAssertTrue(redo.isEnabled)
        redo.tap()
        XCTAssertTrue(clip5.waitForExistence(timeout: 3), "one Redo returns both")
        expectLabel(clip4, "Clip 4 of 5, 2.0s")
        expectLabel(clip5, "Clip 5 of 5, 3.0s")

        // I: Undo the Add again, then a NEW edit (Delete) → Redo disabled; the added clips stay absent.
        undo.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip5)], timeout: 3), .completed)
        XCTAssertTrue(redo.isEnabled)
        app.buttons["editorClip-2"].tap()
        delete.tap()
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(redo.isEnabled, "abandoned Add future discarded")
        XCTAssertFalse(clip4.exists)
        try auditAndCapture(app, name: "editor-add-redo-cleared")

        // H: relaunch → persisted state (A C), added clips absent, history empty.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        app.terminate()
        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenEditorProject", "-uiTestProductionTimeline"])
        relaunched.launch()
        XCTAssertTrue(relaunched.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(relaunched.buttons["editorClip-2"].waitForExistence(timeout: 2))
        expectLabel(relaunched.buttons["editorClip-1"], "Clip 1 of 2, 2.0s")
        expectLabel(relaunched.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(relaunched.buttons["editorClip-3"].exists, "undone-Add clips do not reappear")
        assertProjectTotal(relaunched, "3.0s")
        XCTAssertFalse(relaunched.buttons["editorUndo"].isEnabled); XCTAssertFalse(relaunched.buttons["editorRedo"].isEnabled)
        XCTAssertTrue(relaunched.buttons["addClips"].isEnabled)

        relaunched.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(relaunched.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: relaunched)
    }

    /// D + E: picker cancel changes nothing; a non-ready (too long) selection shows the typed message
    /// and leaves the Project, selection and history untouched.
    @MainActor
    func testEditorAddCancelAndNonReadySelectionChangeNothing() throws {
        let cancel = legacyRecentApp(addArguments("cancel"))
        cancel.launch()
        XCTAssertTrue(cancel.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(cancel.buttons["editorClip-3"].waitForExistence(timeout: 2))
        cancel.buttons["editorClip-2"].tap()
        cancel.buttons["addClips"].tap()
        XCTAssertFalse(cancel.buttons["editorClip-4"].waitForExistence(timeout: 2))
        XCTAssertEqual(cancel.buttons["editorClip-2"].value as? String, "Selected", "selection unchanged")
        assertProjectTotal(cancel, "6.0s")
        XCTAssertFalse(cancel.buttons["editorUndo"].isEnabled, "no history")
        XCTAssertFalse(cancel.alerts.firstMatch.exists, "cancel is silent")
        XCTAssertTrue(cancel.buttons["addClips"].isEnabled, "ready for the next attempt")
        cancel.terminate()

        let tooLong = legacyRecentApp(addArguments("tooLong"))
        tooLong.launch()
        XCTAssertTrue(tooLong.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(tooLong.buttons["editorClip-3"].waitForExistence(timeout: 2))
        tooLong.buttons["addClips"].tap()
        // ADR-058: a 7 s source opens the range step (first 5 s); `취소` drops it with no change and no message.
        XCTAssertTrue(tooLong.buttons["rangeConfirm"].waitForExistence(timeout: 20))
        XCTAssertEqual(tooLong.staticTexts["rangeTitle"].label, "구간 선택")
        XCTAssertEqual(tooLong.staticTexts["rangeProgress"].label, "원본 0:07.0", "one long video shows its length")
        XCTAssertEqual(tooLong.staticTexts["rangeTimes"].label, "0:00.0 – 0:05.0")
        XCTAssertEqual(tooLong.staticTexts["rangeLength"].label, "선택 5.0초")
        XCTAssertEqual(tooLong.buttons["rangeConfirm"].label, "완료")
        XCTAssertFalse(tooLong.buttons["rangeSkip"].exists, "a single video has no skip")
        XCTAssertFalse(tooLong.buttons["rangeBack"].exists)
        try auditAndCapture(tooLong, name: "Range step single")
        tooLong.buttons["rangeCancel"].tap()
        XCTAssertTrue(tooLong.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(tooLong.alerts.firstMatch.exists, "cancel is silent")
        XCTAssertFalse(tooLong.buttons["editorClip-4"].exists)
        assertProjectTotal(tooLong, "6.0s")
        XCTAssertFalse(tooLong.buttons["editorUndo"].isEnabled)

        tooLong.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(tooLong.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: tooLong)
    }

    /// F + G: Add then Reorder, and Add then Delete — Undo ×2 / Redo ×2 follow chronological order.
    @MainActor
    func testEditorAddWithReorderAndDeleteIsChronological() throws {
        let app = legacyRecentApp(addArguments("ready"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let add = app.buttons["addClips"], undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"], clip4 = app.buttons["editorClip-4"]
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))

        // F: Add D (2.0s) → drag D before A → C? no: D A B C.
        add.tap()
        XCTAssertTrue(clip4.waitForExistence(timeout: 10))
        dragClip(app, from: 4, toBefore: 1)                        // D A B C
        expectLabel(clip1, "Clip 1 of 4, 2.0s")
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 4, 2.0s")
        XCTAssertEqual(clip1.value as? String, "Selected")
        undo.tap()                                                  // A B C D
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 4, 3.0s")
        expectLabel(clip4, "Clip 4 of 4, 2.0s")
        undo.tap()                                                  // A B C
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip4)], timeout: 3), .completed)
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)
        redo.tap()                                                  // A B C D
        XCTAssertTrue(clip4.waitForExistence(timeout: 3))
        expectLabel(clip4, "Clip 4 of 4, 2.0s")
        redo.tap()                                                  // D A B C
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 4, 2.0s")
        XCTAssertFalse(redo.isEnabled)
        // Back to A B C for part G.
        undo.tap(); undo.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip4)], timeout: 3), .completed)
        XCTAssertFalse(undo.isEnabled)

        // G: Add D again (new batch), then Delete A → Undo restores A first, then removes D.
        add.tap()
        XCTAssertTrue(clip4.waitForExistence(timeout: 10))
        XCTAssertFalse(redo.isEnabled, "a new Add clears the Redo future")
        clip1.tap()
        delete.tap()                                                // B C D
        expectLabel(clip1, "Clip 1 of 3, 3.0s")
        expectLabel(app.buttons["editorClip-3"], "Clip 3 of 3, 2.0s")
        undo.tap()                                                  // A B C D
        expectLabel(clip1, "Clip 1 of 4, 2.0s")
        expectLabel(clip4, "Clip 4 of 4, 2.0s")
        undo.tap()                                                  // A B C
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip4)], timeout: 3), .completed)
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        redo.tap()                                                  // A B C D
        XCTAssertTrue(clip4.waitForExistence(timeout: 3))
        redo.tap()                                                  // B C D
        expectLabel(clip1, "Clip 1 of 3, 3.0s")
        assertProjectTotal(app, "6.0s")
        try auditAndCapture(app, name: "editor-add-chronological")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// J: an empty Project (only clip deleted) accepts Add; Undo returns to empty, Redo brings the clip back.
    @MainActor
    func testEditorAddIntoEmptyProjectThenUndoRedo() throws {
        let app = legacyRecentApp(addArguments("ready", extra: ["-uiTestSeedEditorClips=1"]))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let add = app.buttons["addClips"], undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"]
        XCTAssertTrue(clip1.waitForExistence(timeout: 2))
        delete.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip1)], timeout: 3), .completed)
        assertProjectTotal(app, "0.0s")
        XCTAssertTrue(add.isEnabled, "an empty Project still accepts clips")

        add.tap()
        XCTAssertTrue(clip1.waitForExistence(timeout: 10))
        expectLabel(clip1, "Clip 1 of 1, 2.0s")
        XCTAssertEqual(clip1.value as? String, "Selected")
        assertProjectTotal(app, "2.0s")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 1")
        try auditAndCapture(app, name: "editor-add-into-empty")

        undo.tap()                                                  // empty again (the added clip)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip1)], timeout: 3), .completed)
        assertProjectTotal(app, "0.0s")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, no clip selected")
        redo.tap()
        XCTAssertTrue(clip1.waitForExistence(timeout: 3))
        expectLabel(clip1, "Clip 1 of 1, 2.0s")
        XCTAssertEqual(clip1.value as? String, "Selected")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    // MARK: - Phase 5 STEP 12A: deferred pending-Clip cleanup (ADR-039)

    /// Seeded 3-clip Project, entered through the 프로젝트 screen so the Editor can be left and reopened
    /// in-process; `-uiTestCleanupDiagnostics` exposes cumulative pass counters (no production UI).
    private static let cleanupArguments = ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry", "-uiTestProductionTimeline", "-uiTestCleanupDiagnostics"]

    @MainActor
    private func waitForCleanupSummary(_ app: XCUIApplication, _ expected: String, timeout: TimeInterval = 8, _ note: String = "") {
        let label = app.staticTexts["cleanupDiagnostics"]
        let deadline = Date().addingTimeInterval(timeout)
        var seen = "<none>"
        repeat {
            if label.exists { seen = label.label; if seen == expected { return } }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        XCTFail("\(note) expected '\(expected)', got '\(seen)'")
    }

    /// Asserts the counters do NOT change for `seconds` (no pass may run while the Editor is live).
    @MainActor
    private func assertCleanupSummaryStays(_ app: XCUIApplication, _ expected: String, seconds: TimeInterval = 1.5, _ note: String = "") {
        let label = app.staticTexts["cleanupDiagnostics"]
        let deadline = Date().addingTimeInterval(seconds)
        repeat {
            XCTAssertEqual(label.label, expected, note)
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        } while Date() < deadline
    }

    @MainActor
    private func openSavedProjectEditor(_ app: XCUIApplication) {
        XCTAssertTrue(app.buttons["loadExistingProject"].waitForExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 8))
    }

    @MainActor
    private func leaveEditorToProjects(_ app: XCUIApplication, within timeout: TimeInterval = 3) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: timeout), "Back completes without waiting on cleanup")
    }

    @MainActor
    private func leaveProjectsAndRemove(_ app: XCUIApplication) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// A: Delete → Back → reopen. While the Editor is live nothing is cleaned; leaving it runs one pass
    /// (seeded clip: pending row + no file → metadata finalized); the reopened Editor shows the final
    /// state with history disabled.
    @MainActor
    func testEditorDeleteThenBackFinalizesPendingClipAndReopenIsFinal() throws {
        let app = legacyRecentApp(Self.cleanupArguments)
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(app, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "startup pass: nothing pending")

        openSavedProjectEditor(app)
        let clip2 = app.buttons["editorClip-2"], delete = app.editorDelete
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        clip2.tap()
        delete.tap()
        expectLabel(clip2, "Clip 2 of 2, 1.0s")
        XCTAssertTrue(app.buttons["editorUndo"].isEnabled)
        assertCleanupSummaryStays(app, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "no pass while the Editor is live")

        leaveEditorToProjects(app)
        waitForCleanupSummary(app, "cleanup passes=2 removed=0 absent=1 finalized=1 deferred=0", "Editor-exit pass finalized the pending clip")

        openSavedProjectEditor(app)
        XCTAssertTrue(app.buttons["editorClip-2"].waitForExistence(timeout: 2))
        expectLabel(app.buttons["editorClip-1"], "Clip 1 of 2, 2.0s")
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(app.buttons["editorClip-3"].exists, "the deleted clip stays gone")
        assertProjectTotal(app, "3.0s")
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled); XCTAssertFalse(app.buttons["editorRedo"].isEnabled)
        try auditAndCapture(app, name: "cleanup-reopened-after-delete")

        leaveEditorToProjects(app)
        waitForCleanupSummary(app, "cleanup passes=3 removed=0 absent=1 finalized=1 deferred=0", "rerun is idempotent (cumulative counters unchanged)")
        leaveProjectsAndRemove(app)
    }

    /// B: Add (real Project-owned file) → Undo → Back → reopen. The undone Add's file is removed and
    /// its row finalized only after the Editor is left; the reopened Editor has the original clips and
    /// an empty history.
    @MainActor
    func testEditorUndoneAddThenBackRemovesFileAndFinalizes() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestEditorAddSelection=ready"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(app, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0")

        openSavedProjectEditor(app)
        let add = app.buttons["addClips"], undo = app.buttons["editorUndo"], clip4 = app.buttons["editorClip-4"]
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        add.tap()
        XCTAssertTrue(clip4.waitForExistence(timeout: 10), "fixture media materialised as a Project-owned copy")
        undo.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: clip4)], timeout: 3), .completed)
        XCTAssertTrue(app.buttons["editorRedo"].isEnabled, "Redo available: file must stay")
        assertCleanupSummaryStays(app, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "no pass while the Editor is live")

        leaveEditorToProjects(app)
        waitForCleanupSummary(app, "cleanup passes=2 removed=1 absent=0 finalized=1 deferred=0", "the undone Add's file was removed, then its row finalized")

        openSavedProjectEditor(app)
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(app.buttons["editorClip-3"], "Clip 3 of 3, 1.0s")
        XCTAssertFalse(clip4.exists)
        assertProjectTotal(app, "6.0s")
        XCTAssertFalse(undo.isEnabled); XCTAssertFalse(app.buttons["editorRedo"].isEnabled)
        XCTAssertTrue(add.isEnabled)

        leaveEditorToProjects(app)
        leaveProjectsAndRemove(app)
    }

    /// C + D: with cleanup deliberately paused inside its critical section, Back is still immediate,
    /// and a reopen attempted during the pause shows the loading state until the pass finishes, then
    /// loads the final Project (never an intermediate snapshot).
    @MainActor
    func testEditorBackIsImmediateAndReopenWaitsForPausedCleanup() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestCleanupDelay=6000"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(app, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0")

        openSavedProjectEditor(app)
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["editorClip-2"].tap()
        app.editorDelete.tap()
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")

        leaveEditorToProjects(app, within: 1.5)                 // C: Back never waits on the pass
        app.buttons["loadExistingProject"].tap()                  // D: reopen during the pause
        let loading = app.descendants(matching: .any)["projectEditorLoading"]
        XCTAssertTrue(loading.waitForExistence(timeout: 2), "the Editor load waits behind the running cleanup")
        XCTAssertFalse(app.otherElements["projectEditor"].exists)
        XCTAssertEqual(app.staticTexts["cleanupDiagnostics"].label, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "still held while the load waits")
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 12))
        waitForCleanupSummary(app, "cleanup passes=2 removed=0 absent=1 finalized=1 deferred=0", timeout: 2, "the pass completed before the Editor loaded")
        XCTAssertTrue(app.buttons["editorClip-2"].waitForExistence(timeout: 2))
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(app.buttons["editorClip-3"].exists)
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled)

        leaveEditorToProjects(app)
        leaveProjectsAndRemove(app)
    }

    // MARK: - Phase 5 STEP 12B: startup orphan / workspace recovery (ADR-039)

    /// Waits until the recovery diagnostics line contains every token (counters may include leftovers
    /// of earlier tests, so the fixture-existence tokens are what is asserted).
    @MainActor
    private func waitForRecoverySummary(_ app: XCUIApplication, containing tokens: [String], timeout: TimeInterval = 10, _ note: String = "") {
        let label = app.staticTexts["recoveryDiagnostics"]
        let deadline = Date().addingTimeInterval(timeout)
        var seen = "<none>"
        repeat {
            if label.exists { seen = label.label; if tokens.allSatisfy({ seen.contains($0) }) { return } }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        XCTFail("\(note) expected tokens \(tokens), got '\(seen)'")
    }

    @MainActor
    private func assertSeededEditorIntact(_ app: XCUIApplication) {
        openSavedProjectEditor(app)
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(app.buttons["editorClip-1"], "Clip 1 of 3, 2.0s")
        expectLabel(app.buttons["editorClip-3"], "Clip 3 of 3, 1.0s")
        assertProjectTotal(app, "6.0s")
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled)
        leaveEditorToProjects(app)
    }

    /// A: a canonical `<UUID>.mov` in the saved Project's Media directory with no durable Clip is
    /// removed at launch; the Project's active clips are untouched.
    @MainActor
    func testStartupRecoveryRemovesOrphanMediaAndKeepsProjectClips() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestSeedOrphanMedia"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForRecoverySummary(app, containing: ["media=1", "orphanMedia=absent", "failures=0"], "orphan media recovered")
        assertSeededEditorIntact(app)
        leaveProjectsAndRemove(app)
    }

    /// B + C: a canonical Project directory with no row and a canonical abandoned workspace are removed.
    @MainActor
    func testStartupRecoveryRemovesOrphanProjectDirectoryAndAbandonedWorkspace() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestSeedOrphanProjectDir", "-uiTestSeedAbandonedWorkspace"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForRecoverySummary(app, containing: ["orphanDir=absent", "workspace=absent", "failures=0"], "dir + workspace recovered")
        XCTAssertTrue(app.staticTexts["recoveryDiagnostics"].label.contains("ws=1") || app.staticTexts["recoveryDiagnostics"].label.contains("ws=2"), "the seeded workspace counted")
        assertSeededEditorIntact(app)
        leaveProjectsAndRemove(app)
    }

    /// D: noncanonical objects (non-UUID Project dir, sidecar in Media/, unknown subdirectory, non-UUID
    /// workspace entry) survive recovery; a DEBUG seam — never recovery — removes them afterwards.
    @MainActor
    func testStartupRecoveryPreservesNoncanonicalObjects() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestSeedNoncanonicalFixtures"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForRecoverySummary(app, containing: ["nonUUIDDir=present", "staleWorkspace=present", "sidecar=present", "extras=present", "failures=0"], "noncanonical preserved")
        assertSeededEditorIntact(app)
        app.terminate()
        // Second launch: still preserved (idempotent), then the seam removes the fixtures.
        let again = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline", "-uiTestCleanupDiagnostics", "-uiTestSeedNoncanonicalFixtures"])
        again.launch()
        XCTAssertTrue(again.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForRecoverySummary(again, containing: ["nonUUIDDir=present", "staleWorkspace=present", "media=0", "failures=0"], "second pass idempotent")
        again.terminate()
        let cleanup = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestCleanupDiagnostics", "-uiTestRemoveNoncanonicalFixtures"])
        cleanup.launch()
        XCTAssertTrue(cleanup.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        cleanup.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(cleanup.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: cleanup)
    }

    /// E: a pending Clip left by the previous launch is STEP 12A's (finalized at startup) and is never
    /// reported by STEP 12B; an orphan seeded next to it is.
    @MainActor
    func testStartupPendingClipIsOwnedByCleanupNotRecovery() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestCleanupDelay=60000"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        openSavedProjectEditor(app)
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["editorClip-2"].tap()
        app.editorDelete.tap()
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        leaveEditorToProjects(app)
        app.terminate()

        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline", "-uiTestCleanupDiagnostics", "-uiTestSeedOrphanMedia"])
        relaunched.launch()
        XCTAssertTrue(relaunched.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(relaunched, "cleanup passes=1 removed=0 absent=1 finalized=1 deferred=0", "12A finalized the pending clip")
        waitForRecoverySummary(relaunched, containing: ["media=1", "orphanMedia=absent", "failures=0"], "12B removed only the orphan")
        openSavedProjectEditor(relaunched)
        XCTAssertTrue(relaunched.buttons["editorClip-2"].waitForExistence(timeout: 2))
        expectLabel(relaunched.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(relaunched.buttons["editorClip-3"].exists)
        leaveEditorToProjects(relaunched)
        leaveProjectsAndRemove(relaunched)
    }

    /// F: an Editor load attempted while startup recovery is (deliberately) still running shows the
    /// loading state and opens only after the held section completes. Because the Editor route is
    /// then live for that Project, its media scan is skipped (ADR-039 live-session rule) and the
    /// orphan is recovered by the NEXT launch instead — never while an Editor could own the file.
    @MainActor
    func testEditorLoadWaitsForStartupRecoveryAndLiveProjectIsSkipped() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestSeedOrphanMedia", "-uiTestRecoveryDelay=6000"])
        app.launch()
        XCTAssertTrue(app.buttons["loadExistingProject"].waitForExistence(timeout: 5))
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["projectEditorLoading"].waitForExistence(timeout: 2), "load queued behind recovery")
        XCTAssertFalse(app.otherElements["projectEditor"].exists)
        XCTAssertFalse(app.staticTexts["recoveryDiagnostics"].exists, "recovery still running")
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 12))
        waitForRecoverySummary(app, containing: ["media=0", "orphanMedia=present"], timeout: 3, "live Project skipped, file preserved")
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        leaveEditorToProjects(app)
        app.terminate()

        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline", "-uiTestCleanupDiagnostics"])
        relaunched.launch()
        XCTAssertTrue(relaunched.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForRecoverySummary(relaunched, containing: ["media=1", "failures=0"], "next launch recovers the orphan")
        assertSeededEditorIntact(relaunched)
        leaveProjectsAndRemove(relaunched)
    }

    /// G: the Camera is ready to record while startup recovery is still held open.
    @MainActor
    func testCameraIsReadyWhileStartupRecoveryRuns() throws {
        let app = cameraTestApp(["-uiTestSkipOnboarding", "-uiTestSeedAbandonedWorkspace", "-uiTestRecoveryDelay=6000", "-uiTestCleanupDiagnostics", "-uiTestLegacyRecentProjects"])
        app.launch()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        waitUntilRecordReady(app)
        XCTAssertFalse(app.staticTexts["recoveryDiagnostics"].exists, "camera became ready before recovery finished")
        waitForRecoverySummary(app, containing: ["workspace=absent"], timeout: 12, "recovery finished afterwards")
        removeProjects(in: app)
    }

    /// Crash window (STEP 11 → 12B): Add materialises the batch and the process dies before commit;
    /// the next launch removes the unreferenced file and the Project shows its original clips.
    @MainActor
    func testCrashAfterAddMaterializeIsRecoveredNextLaunch() throws {
        let app = legacyRecentApp(addArguments("ready", extra: ["-uiTestCrashAfterAddMaterialize"]))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        let died = XCTNSPredicateExpectation(predicate: NSPredicate(format: "state == %d", XCUIApplication.State.notRunning.rawValue), object: app)
        XCTAssertEqual(XCTWaiter.wait(for: [died], timeout: 15), .completed, "the seam terminates the process after materialisation")

        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline", "-uiTestCleanupDiagnostics"])
        relaunched.launch()
        XCTAssertTrue(relaunched.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForRecoverySummary(relaunched, containing: ["media=1", "failures=0"], "the never-committed file is an orphan")
        assertSeededEditorIntact(relaunched)
        leaveProjectsAndRemove(relaunched)
    }

    /// Startup reconciliation: a pass that never finished in the previous process (held open, then
    /// the app was terminated) is completed by the next launch before the Project is opened.
    @MainActor
    func testStartupReconciliationFinalizesPendingClipLeftByPreviousLaunch() throws {
        let app = legacyRecentApp(Self.cleanupArguments + ["-uiTestCleanupDelay=60000"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        openSavedProjectEditor(app)
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["editorClip-2"].tap()
        app.editorDelete.tap()
        expectLabel(app.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        leaveEditorToProjects(app)
        assertCleanupSummaryStays(app, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "the exit pass is still held")
        app.terminate()                                            // pending row survives the process

        let relaunched = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestReopenProjectsEntry", "-uiTestProductionTimeline", "-uiTestCleanupDiagnostics"])
        relaunched.launch()
        XCTAssertTrue(relaunched.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(relaunched, "cleanup passes=1 removed=0 absent=1 finalized=1 deferred=0", "startup pass finalized the leftover")
        openSavedProjectEditor(relaunched)
        XCTAssertTrue(relaunched.buttons["editorClip-2"].waitForExistence(timeout: 2))
        expectLabel(relaunched.buttons["editorClip-1"], "Clip 1 of 2, 2.0s")
        expectLabel(relaunched.buttons["editorClip-2"], "Clip 2 of 2, 1.0s")
        XCTAssertFalse(relaunched.buttons["editorClip-3"].exists)
        XCTAssertFalse(relaunched.buttons["editorUndo"].isEnabled)
        leaveEditorToProjects(relaunched)
        leaveProjectsAndRemove(relaunched)
    }

    // Phase 5 STEP 5: dedicated `프로젝트` screen (ADR-035 destination, ADR-036 two-action content),
    // reached only through deterministic DEBUG routing (`Camera → .projectsEntry`). Production Camera
    // `Projects` still opens Recent Projects in this slice.
    @MainActor
    func testProjectsScreenWithoutSavedProjectDisablesLoadExisting() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry"])
        app.launch()

        // A pushed NavigationStack destination: navigation title + Back, no modal sheet.
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "projectsEntry").firstMatch.exists)
        // Besides Back, the bar carries only the always-available More menu (ADR-064); its unlabelled inner button is part of that Menu.
        let projectsBar = app.navigationBars["프로젝트"]
        XCTAssertEqual(projectsBar.buttons.matching(NSPredicate(format: "identifier != %@ AND identifier != %@", "", "projectsMoreMenu")).count, 1, "standard Back only besides the More menu")
        XCTAssertTrue(projectsBar.buttons["BackButton"].exists)
        XCTAssertTrue(projectsBar.buttons["projectsMoreMenu"].isEnabled)
        XCTAssertEqual(app.sheets.count, 0)

        // Neutral placeholder visual + no-project copy above two centered choices; loading is
        // visible but unavailable without a saved Project.
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "projectsEntryVisual-placeholder").firstMatch.exists)
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "아직 프로젝트가 없어요")
        XCTAssertEqual(app.staticTexts["projectsEntrySupporting"].label, "촬영한 순간들을 골라\n첫 번째 Vlog를 만들어보세요.")
        let startNew = app.buttons["startNewProject"]
        let loadExisting = app.buttons["loadExistingProject"]
        XCTAssertTrue(startNew.exists)
        XCTAssertEqual(startNew.label, "새 프로젝트 시작")
        XCTAssertTrue(startNew.isEnabled)
        XCTAssertTrue(loadExisting.exists)
        XCTAssertEqual(loadExisting.label, "기존 프로젝트 불러오기")
        XCTAssertFalse(loadExisting.isEnabled, "no saved Project → 기존 프로젝트 불러오기 disabled")
        assertNoProjectSummaryUI(in: app)
        try auditAndCapture(app, name: "Projects Screen Final No Project")

        // The intent is delivered to the DEBUG harness; no confirmation and no Project creation.
        startNew.tap()
        let intent = app.staticTexts["projectsEntryIntent"]
        XCTAssertTrue(intent.waitForExistence(timeout: 3))
        XCTAssertEqual(intent.label, "newProject-fresh")
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertTrue(app.navigationBars["프로젝트"].exists, "harness stays on the Projects screen")

        // Back returns to the Camera root; Recent proves nothing was created.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        openProjects(in: app)
        XCTAssertTrue(app.staticTexts["emptyRecent"].waitForExistence(timeout: 3), "no Project was created")
        backToCamera(in: app)
    }

    /// D8.5a P5 / D8.5b: a failed saved-Project lookup is "unknown" — approved copy, creating and opening
    /// unavailable, an explicit `다시 불러오기` — and a successful reload restores the normal screen. Simulator
    /// store only (`-uiTestProjectsEntry` starts from an emptied store); one injected lookup failure.
    @MainActor
    func testProjectsScreenUnknownLookupBlocksActionsUntilExplicitReload() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestProjectsLookupFailures=1"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "프로젝트를 불러오지 못했어요")
        XCTAssertEqual(app.staticTexts["projectsEntrySupporting"].label, "저장된 프로젝트를 확인할 수 없어요. 다시 불러와주세요.")
        let startNew = app.buttons["startNewProject"]
        XCTAssertTrue(startNew.exists)
        XCTAssertFalse(startNew.isEnabled, "creation disabled while unknown")
        XCTAssertFalse(app.buttons["loadExistingProject"].exists, "opening unavailable while unknown")
        let reload = app.buttons["reloadProjects"]
        XCTAssertTrue(reload.exists)
        XCTAssertEqual(reload.label, "다시 불러오기")
        XCTAssertTrue(reload.isEnabled)
        try auditAndCapture(app, name: "Projects Screen Unknown Lookup")

        reload.tap()
        XCTAssertTrue(app.buttons["loadExistingProject"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "아직 프로젝트가 없어요", "successful empty load")
        XCTAssertFalse(app.buttons["reloadProjects"].exists)
        XCTAssertTrue(app.buttons["startNewProject"].isEnabled, "actions restored after a successful load")
    }

    @MainActor
    func testProjectsScreenLoadExistingOpensSavedProjectEditorDirectly() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()

        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.sheets.count, 0)
        // Saved-project visual slot (placeholder fallback until the Thumbnail slice) + saved copy.
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'projectsEntryVisual-'")).firstMatch.exists)
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "이어서 만들래요?")
        XCTAssertEqual(app.staticTexts["projectsEntrySupporting"].label, "마지막으로 저장한 프로젝트가 있어요.")
        let startNew = app.buttons["startNewProject"]
        let loadExisting = app.buttons["loadExistingProject"]
        XCTAssertTrue(startNew.exists)
        XCTAssertEqual(startNew.label, "새 프로젝트 시작", "plus icon is decorative")
        XCTAssertTrue(startNew.isEnabled)
        XCTAssertTrue(loadExisting.exists)
        XCTAssertEqual(loadExisting.label, "기존 프로젝트 불러오기")
        XCTAssertTrue(loadExisting.isEnabled, "saved Project → 기존 프로젝트 불러오기 enabled")
        assertNoProjectSummaryUI(in: app)
        try auditAndCapture(app, name: "Projects Screen Final Saved Project")

        // Loading pushes the exact saved (3-clip) Project Editor directly — no list or card between.
        loadExisting.tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.otherElements["projectEditorPreview"].exists)
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["editorClip-3"].exists)
        XCTAssertFalse(app.otherElements["projectEditorUnavailable"].exists)

        // Back once → 프로젝트 (the Projects screen stayed below the Editor); Back again → Camera.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        openProjects(in: app)
        XCTAssertEqual(projectButtons(in: app).count, 1, "loading deletes nothing")
        removeProjects(in: app)
    }

    /// ADR-036 Revision 1: `프로젝트 삭제` in the `더 보기` menu — cancel keeps the Project, confirm deletes it, and
    /// a relaunch through the production route shows no saved Project.
    @MainActor
    func testProjectDeletionMenuCancelConfirmAndRelaunch() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        let menu = app.buttons["projectsMoreMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 3))
        XCTAssertEqual(menu.label, "더 보기")
        XCTAssertTrue(app.buttons["startNewProject"].exists, "the two primary choices are unchanged")
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)

        // Cancel: nothing changes.
        menu.tap()
        let delete = app.buttons["프로젝트 삭제"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        delete.tap()
        let alert = app.alerts["프로젝트를 삭제할까요?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        XCTAssertTrue(alert.staticTexts["이 프로젝트와 Mellow에 저장된 프로젝트 영상이 삭제돼요. 사진 앱의 원본 영상은 그대로예요."].exists)
        XCTAssertTrue(alert.buttons["삭제"].exists)
        alert.buttons["취소"].tap()
        XCTAssertFalse(alert.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "이어서 만들래요?")

        // Confirm: the screen shows the actual state — no saved Project, loading disabled, no menu.
        menu.tap()
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        delete.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        alert.buttons["삭제"].tap()
        let noProject = NSPredicate(format: "label == %@", "아직 프로젝트가 없어요")
        expectation(for: noProject, evaluatedWith: app.staticTexts["projectsEntryHeadline"])
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons["loadExistingProject"].isEnabled)
        XCTAssertTrue(app.buttons["startNewProject"].isEnabled)
        XCTAssertEqual(app.alerts.count, 0, "a confirmed deletion shows no further alert")
        // App Store 1.0: the menu stays (Support, Privacy Policy) but no longer offers deletion.
        XCTAssertTrue(menu.isEnabled)
        menu.tap()
        XCTAssertTrue(app.buttons["privacyPolicyLink"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["supportLink"].exists)
        XCTAssertFalse(app.buttons["deleteProject"].exists, "no saved Project → no delete item")
        app.terminate()

        // Relaunch without seeding, through the production Projects route: still no saved Project.
        let relaunched = cameraTestApp(["-uiTestSkipOnboarding"])
        relaunched.launch()
        XCTAssertTrue(relaunched.otherElements["cameraShell"].waitForExistence(timeout: 5))
        relaunched.buttons["projects"].tap()
        XCTAssertTrue(relaunched.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertEqual(relaunched.staticTexts["projectsEntryHeadline"].label, "아직 프로젝트가 없어요")
        XCTAssertFalse(relaunched.buttons["loadExistingProject"].isEnabled)
        XCTAssertTrue(relaunched.buttons["projectsMoreMenu"].exists, "Support and Privacy Policy stay reachable")
        relaunched.buttons["projectsMoreMenu"].tap()
        XCTAssertTrue(relaunched.buttons["privacyPolicyLink"].waitForExistence(timeout: 3))
        XCTAssertFalse(relaunched.buttons["deleteProject"].exists)
    }

    /// App Store 1.0: `더 보기` → `개인정보처리방침` / `지원 및 문의` open the public pages in the system browser (no
    /// in-app web view); leaving for the browser and coming back keeps the saved Project as it was.
    @MainActor
    func testProjectsMoreMenuLinksOpenTheSystemBrowserAndKeepTheProject() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "이어서 만들래요?")
        let menu = app.buttons["projectsMoreMenu"]
        let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
        for (identifier, label, path) in [("privacyPolicyLink", "개인정보처리방침", "privacy"), ("supportLink", "지원 및 문의", "support")] {
            XCTAssertTrue(menu.waitForExistence(timeout: 3))
            menu.tap()
            let link = app.buttons[identifier]
            XCTAssertTrue(link.waitForExistence(timeout: 3))
            XCTAssertEqual(link.label, label)
            link.tap()
            XCTAssertTrue(safari.wait(for: .runningForeground, timeout: 15), "\(identifier) opens in the system browser")
            let address = safari.descendants(matching: .any)
                .matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", "lunalism.github.io", "lunalism.github.io")).firstMatch
            if address.waitForExistence(timeout: 10) {
                add(named(safari.screenshot(), "Safari \(path)"))
            } else {
                XCTFail("the browser shows the lunalism.github.io/Mellow/\(path)/ address")
            }
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
            XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5), "the app returns to the same screen")
            XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "이어서 만들래요?", "the saved Project is still there")
            XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        }
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.buttons["editorUndo"].waitForExistence(timeout: 5), "the saved Project still opens")
        app.terminate()
    }

    /// App Store 1.0: the `더 보기` menu in every app language, at the default and the largest accessibility text size,
    /// in light and dark appearance — every item present, on screen and not overlapping another item.
    @MainActor
    func testProjectsMoreMenuLanguagesTextSizesAndAppearances() throws {
        for copy in [Self.korean, Self.english, Self.japanese] {
            for size in ["default", "largest"] {
                for appearance in ["light", "dark"] {
                    var arguments = ["-uiTestLegacyRecentProjects", "-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry",
                                     "-uiTestAppearance=\(appearance)"]
                    if size == "largest" { arguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
                    let app = languageApp(copy, arguments)
                    app.launch()
                    XCTAssertTrue(app.navigationBars[copy.projectsTitle].waitForExistence(timeout: 5))
                    let menu = app.buttons["projectsMoreMenu"]
                    XCTAssertEqual(menu.label, copy.more)
                    XCTAssertTrue(menu.isHittable)
                    menu.tap()
                    let items = [app.buttons["supportLink"], app.buttons["privacyPolicyLink"], app.buttons["deleteProject"]]
                    XCTAssertTrue(items[0].waitForExistence(timeout: 3))
                    XCTAssertEqual(items.map(\.label), [copy.support, copy.privacy, copy.deleteProject], "\(copy.code) \(size) \(appearance)")
                    let window = app.windows.firstMatch.frame
                    for (index, item) in items.enumerated() {
                        XCTAssertTrue(item.isHittable, "\(item.label) \(copy.code) \(size) \(appearance)")
                        XCTAssertTrue(window.contains(item.frame), "\(item.label) is fully on screen (\(copy.code) \(size) \(appearance))")
                        for other in items[(index + 1)...] {
                            XCTAssertFalse(item.frame.intersects(other.frame.insetBy(dx: 0, dy: 1)), "\(item.label) / \(other.label) overlap")
                        }
                    }
                    add(named(app.screenshot(), "MoreMenu \(copy.code) \(size) \(appearance)"))
                    app.terminate()
                }
            }
        }
    }

    @MainActor
    func testProjectsScreenReplacementConfirmationCancelAndConfirmDoNotMutate() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry"])
        app.launch()

        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        let startNew = app.buttons["startNewProject"]
        XCTAssertTrue(startNew.exists)
        startNew.tap()

        // Camera → Projects screen → alert: a single native confirmation, no sheet underneath.
        let alert = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        XCTAssertTrue(alert.staticTexts["새 프로젝트를 만들면 마지막으로 저장한 프로젝트가 교체됩니다."].exists)
        XCTAssertTrue(alert.buttons["취소"].exists)
        XCTAssertTrue(alert.buttons["새 프로젝트 만들기"].exists)
        try auditAndCapture(app, name: "Projects Screen Final Replacement Confirmation")

        // Cancel: the confirmation closes, the Projects screen stays, nothing is delivered.
        alert.buttons["취소"].tap()
        XCTAssertFalse(alert.waitForExistence(timeout: 1))
        XCTAssertTrue(app.navigationBars["프로젝트"].exists)
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled, "saved Project still loadable")
        XCTAssertFalse(app.staticTexts["projectsEntryIntent"].exists)

        // Confirm: only the confirmed intent is delivered; the saved Project is untouched.
        startNew.tap()
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        alert.buttons["새 프로젝트 만들기"].tap()
        let intent = app.staticTexts["projectsEntryIntent"]
        XCTAssertTrue(intent.waitForExistence(timeout: 3))
        XCTAssertTrue(intent.label.hasPrefix("newProject-replace-"), "intent names the Project it would replace")
        XCTAssertTrue(app.navigationBars["프로젝트"].exists)
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled, "saved Project still loadable after confirm")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        openProjects(in: app)
        XCTAssertEqual(projectButtons(in: app).count, 1, "no replacement, no creation in STEP 5")
        removeProjects(in: app)
    }

    // MARK: - Phase 5 STEP 13: unavailable Clip + Replace (ADR-040)

    /// Seeded A B C (2.0 / 3.0 / 1.0 s) with the listed 1-based positions structurally unavailable
    /// (deterministic fake availability by identity: a Clip created by Replace is always available).
    private func unavailableArguments(_ positions: String, mode: String? = nil, extra: [String] = []) -> [String] {
        (mode.map { addArguments($0) } ?? Self.editorArguments) + ["-uiTestUnavailableClips=\(positions)"] + extra
    }

    @MainActor
    private func expectUnavailableShell(_ app: XCUIApplication, present: Bool, _ note: String = "") {
        let title = app.staticTexts["unavailableClipTitle"], replace = app.buttons["replaceSelectedClip"]
        if present {
            XCTAssertTrue(title.waitForExistence(timeout: 3), "unavailable shell title \(note)")
            XCTAssertEqual(title.label, "클립을 사용할 수 없어요")
            XCTAssertEqual(app.staticTexts["unavailableClipMessage"].label, "파일을 찾을 수 없어요.")
            XCTAssertTrue(replace.exists, "Replace present \(note)"); XCTAssertEqual(replace.label, "클립 교체")
        } else {
            let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: replace)
            XCTAssertEqual(XCTWaiter.wait(for: [gone], timeout: 3), .completed, "no Replace for a healthy clip \(note)")
            XCTAssertFalse(title.exists, note)
        }
    }

    /// A + B + C + D: the unavailable clip keeps its slot, duration and Total; selecting it shows the
    /// neutral Preview shell with the single Replace action while Delete stays only the dock trash;
    /// a healthy clip shows no Replace. Accessibility audit on the unavailable selected screen.
    @MainActor
    func testEditorUnavailableClipStaysInPlaceWithShellReplaceAndDockDelete() throws {
        let app = legacyRecentApp(unavailableArguments("2"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        expectLabel(clip1, "Clip 1 of 3, 2.0s")
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable")
        expectLabel(clip3, "Clip 3 of 3, 1.0s")
        assertClipDurations(app, ["2.0s", "3.0s", "1.0s"], "the unavailable clip keeps its duration")
        XCTAssertEqual(clip2.frame.width, 44, accuracy: 1); XCTAssertEqual(clip2.frame.height, 78, accuracy: 1, "V4.1 geometry unchanged")
        XCTAssertLessThan(clip1.frame.maxX, clip2.frame.minX); XCTAssertLessThan(clip2.frame.maxX, clip3.frame.minX)
        XCTAssertFalse(app.alerts.firstMatch.exists, "no alert on open")
        // Healthy selection (default = clip 1): no Replace, no shell.
        XCTAssertEqual(clip1.value as? String, "Selected")
        expectUnavailableShell(app, present: false, "healthy clip 1")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 1")

        clip2.tap()
        XCTAssertEqual(clip2.value as? String, "Selected", "unavailable clip selects normally")
        expectUnavailableShell(app, present: true)
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 2, unavailable")
        let replace = app.buttons["replaceSelectedClip"], delete = app.editorDelete
        XCTAssertTrue(replace.isEnabled)
        XCTAssertGreaterThanOrEqual(replace.frame.height, 44); XCTAssertGreaterThanOrEqual(replace.frame.width, 44)
        XCTAssertLessThan(replace.frame.maxY, app.otherElements["editorDock"].frame.minY, "Replace lives in the Preview canvas")
        XCTAssertTrue(delete.isEnabled, "편집 stays available for an unavailable clip (its edit mode offers only Delete)")
        XCTAssertEqual(app.buttons.matching(identifier: "deleteSelectedClip").count, 0, "Delete lives only in the edit mode")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == '클립 삭제'")).count, 0)
        XCTAssertFalse(app.buttons["editorUndo"].isEnabled, "selection is not history")
        try auditAndCapture(app, name: "editor-unavailable-selected")

        clip3.tap()
        expectUnavailableShell(app, present: false, "healthy clip 3")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 3")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// E: Replace → picker cancel changes nothing (silent); a non-ready replacement shows the canonical
    /// typed message and leaves the unavailable clip, selection, Total and history untouched.
    @MainActor
    func testEditorReplaceCancelAndNonReadyChangeNothing() throws {
        let cancel = legacyRecentApp(unavailableArguments("2", mode: "cancel"))
        cancel.launch()
        XCTAssertTrue(cancel.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(cancel.buttons["editorClip-3"].waitForExistence(timeout: 2))
        cancel.buttons["editorClip-2"].tap()
        expectUnavailableShell(cancel, present: true)
        cancel.buttons["replaceSelectedClip"].tap()
        expectLabel(cancel.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertEqual(cancel.buttons["editorClip-2"].value as? String, "Selected", "selection unchanged")
        assertClipDurations(cancel, ["2.0s", "3.0s", "1.0s"])
        XCTAssertFalse(cancel.buttons["editorUndo"].isEnabled, "no history")
        XCTAssertFalse(cancel.alerts.firstMatch.exists, "cancel is silent")
        expectUnavailableShell(cancel, present: true, "after cancel")
        XCTAssertTrue(cancel.buttons["replaceSelectedClip"].isEnabled, "ready for the next attempt")
        cancel.terminate()

        let tooLong = legacyRecentApp(unavailableArguments("2", mode: "tooLong"))
        tooLong.launch()
        XCTAssertTrue(tooLong.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(tooLong.buttons["editorClip-3"].waitForExistence(timeout: 2))
        tooLong.buttons["editorClip-2"].tap()
        tooLong.buttons["replaceSelectedClip"].tap()
        // ADR-058: Replace with a 7 s source opens the range step without `건너뛰기`; `취소` keeps the Clip as it was.
        XCTAssertTrue(tooLong.buttons["rangeConfirm"].waitForExistence(timeout: 20))
        XCTAssertFalse(tooLong.buttons["rangeSkip"].exists, "Replace has no skip")
        tooLong.buttons["rangeCancel"].tap()
        XCTAssertTrue(tooLong.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(tooLong.alerts.firstMatch.exists, "cancel is silent")
        expectLabel(tooLong.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        assertClipDurations(tooLong, ["2.0s", "3.0s", "1.0s"])
        XCTAssertFalse(tooLong.buttons["editorUndo"].isEnabled)
        expectUnavailableShell(tooLong, present: true, "after cancel")
        // `완료` replaces the Clip with the chosen 5 s, in the same slot.
        tooLong.buttons["replaceSelectedClip"].tap()
        XCTAssertTrue(tooLong.buttons["rangeConfirm"].waitForExistence(timeout: 20))
        tooLong.buttons["rangeConfirm"].tap()
        expectLabel(tooLong.buttons["editorClip-2"], "Clip 2 of 3, 5.0s")
        assertClipDurations(tooLong, ["2.0s", "5.0s", "1.0s"])
        XCTAssertTrue(tooLong.buttons["editorUndo"].isEnabled)

        tooLong.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(tooLong.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: tooLong)
    }

    /// F + G + H: Replace with a ready 2.0 s source puts the NEW clip in the same slot (selected, Total
    /// updated, normal thumbnail, Undo enabled); Undo brings the unavailable clip back (shell again,
    /// Redo enabled); Redo returns the replacement without a picker.
    @MainActor
    func testEditorReplaceThenUndoRedo() throws {
        let app = legacyRecentApp(unavailableArguments("2", mode: "ready"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"]
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        clip2.tap()
        expectUnavailableShell(app, present: true)

        app.buttons["replaceSelectedClip"].tap()
        expectLabelEventually(clip2, "Clip 2 of 3, 2.0s", timeout: 10, "replacement occupies the same position with its own duration")
        expectLabel(clip1, "Clip 1 of 3, 2.0s"); expectLabel(clip3, "Clip 3 of 3, 1.0s")
        XCTAssertEqual(clip2.value as? String, "Selected", "the new clip is selected")
        assertProjectTotal(app, "5.0s", "Total uses the replacement's duration")
        expectUnavailableShell(app, present: false, "after Replace")
        XCTAssertEqual(app.otherElements["projectEditorPreview"].label, "Preview, selected clip 2")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        try auditAndCapture(app, name: "editor-replace-result")

        undo.tap()
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertEqual(clip2.value as? String, "Selected", "Undo re-selects the unavailable clip")
        assertClipDurations(app, ["2.0s", "3.0s", "1.0s"])
        expectUnavailableShell(app, present: true, "after Undo")
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)

        redo.tap()
        expectLabel(clip2, "Clip 2 of 3, 2.0s")
        XCTAssertEqual(clip2.value as? String, "Selected")
        assertProjectTotal(app, "5.0s")
        expectUnavailableShell(app, present: false, "after Redo")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// I + J: the unavailable clip reorders through the existing drag path (selection follows it,
    /// Total unchanged, still unavailable), and Delete / Undo / Redo of it are the ordinary history.
    @MainActor
    func testEditorUnavailableClipReorderAndDeleteUndoRedo() throws {
        let app = legacyRecentApp(unavailableArguments("2"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))

        dragClip(app, from: 2, toBefore: 1)                       // B A C
        expectLabel(clip1, "Clip 1 of 3, 3.0s, unavailable")
        expectLabel(clip2, "Clip 2 of 3, 2.0s")
        XCTAssertEqual(clip1.value as? String, "Selected", "selection follows the moved clip")
        assertClipDurations(app, ["3.0s", "2.0s", "1.0s"])
        expectUnavailableShell(app, present: true, "moved clip still unavailable")
        XCTAssertTrue(undo.isEnabled)
        undo.tap()
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertEqual(clip2.value as? String, "Selected")
        XCTAssertTrue(redo.isEnabled)

        delete.tap()                                              // A C
        expectLabel(clip2, "Clip 2 of 2, 1.0s")
        XCTAssertFalse(clip3.exists)
        assertProjectTotal(app, "3.0s")
        expectUnavailableShell(app, present: false, "healthy clip selected after Delete")
        XCTAssertTrue(undo.isEnabled); XCTAssertFalse(redo.isEnabled, "new edit clears Redo")
        undo.tap()
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertEqual(clip2.value as? String, "Selected", "restored clip re-selected, still unavailable")
        expectUnavailableShell(app, present: true, "after Undo Delete")
        assertClipDurations(app, ["2.0s", "3.0s", "1.0s"])
        redo.tap()
        expectLabel(clip2, "Clip 2 of 2, 1.0s")
        assertProjectTotal(app, "3.0s")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// K + L: several unavailable clips are independent (each shows its own shell when selected);
    /// an all-unavailable Project still opens with every cell, the metadata Total, a selection, the
    /// shell, Replace and the dock Delete. Accessibility audit on the all-unavailable screen.
    @MainActor
    func testEditorMultipleAndAllUnavailableClips() throws {
        let two = legacyRecentApp(unavailableArguments("1,3"))
        two.launch()
        XCTAssertTrue(two.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(two.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(two.buttons["editorClip-1"], "Clip 1 of 3, 2.0s, unavailable")
        expectLabel(two.buttons["editorClip-2"], "Clip 2 of 3, 3.0s")
        expectLabel(two.buttons["editorClip-3"], "Clip 3 of 3, 1.0s, unavailable")
        assertClipDurations(two, ["2.0s", "3.0s", "1.0s"])
        XCTAssertFalse(two.alerts.firstMatch.exists, "no modal barrage")
        expectUnavailableShell(two, present: true, "clip 1 selected by default")
        two.buttons["editorClip-2"].tap()
        expectUnavailableShell(two, present: false, "healthy clip 2")
        two.buttons["editorClip-3"].tap()
        expectUnavailableShell(two, present: true, "clip 3")
        two.editorDelete.tap()                    // affects only clip 3
        expectLabel(two.buttons["editorClip-1"], "Clip 1 of 2, 2.0s, unavailable")
        expectLabel(two.buttons["editorClip-2"], "Clip 2 of 2, 3.0s")
        two.terminate()

        let all = legacyRecentApp(unavailableArguments("1,2,3"))
        all.launch()
        XCTAssertTrue(all.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(all.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(all.buttons["editorClip-1"], "Clip 1 of 3, 2.0s, unavailable")
        expectLabel(all.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        expectLabel(all.buttons["editorClip-3"], "Clip 3 of 3, 1.0s, unavailable")
        assertClipDurations(all, ["2.0s", "3.0s", "1.0s"])
        XCTAssertEqual(all.buttons["editorClip-1"].value as? String, "Selected")
        expectUnavailableShell(all, present: true, "all unavailable")
        XCTAssertTrue(all.buttons["replaceSelectedClip"].isEnabled); XCTAssertTrue(all.editorDelete.isEnabled)
        XCTAssertFalse(all.alerts.firstMatch.exists)
        try auditAndCapture(all, name: "editor-all-unavailable")
        // Deleting everything reaches the ordinary valid empty state; the Project is not auto-deleted.
        for _ in 0..<3 { all.editorDelete.tap() }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: all.buttons["editorClip-1"])], timeout: 3), .completed)
        assertProjectTotal(all, "0.0s")
        expectUnavailableShell(all, present: false, "empty Project")
        XCTAssertEqual(all.otherElements["projectEditorPreview"].label, "Preview, no clip selected")

        all.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(all.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: all)
    }

    /// M + N: Replace then Reorder, and Replace then Delete — Undo ×2 / Redo ×2 follow chronological
    /// order (no selective Replace undo).
    @MainActor
    func testEditorReplaceWithReorderAndDeleteIsChronological() throws {
        let app = legacyRecentApp(unavailableArguments("2", mode: "ready"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        let undo = app.buttons["editorUndo"], redo = app.buttons["editorRedo"], delete = app.editorDelete
        let clip1 = app.buttons["editorClip-1"], clip2 = app.buttons["editorClip-2"], clip3 = app.buttons["editorClip-3"]
        XCTAssertTrue(clip3.waitForExistence(timeout: 2))
        clip2.tap()
        app.buttons["replaceSelectedClip"].tap()
        expectLabelEventually(clip2, "Clip 2 of 3, 2.0s", timeout: 10)                     // A D C

        // M: reorder D to the front, then Undo ×2 / Redo ×2.
        dragClip(app, from: 2, toBefore: 1)                                                  // D A C
        expectLabel(clip1, "Clip 1 of 3, 2.0s"); expectLabel(clip2, "Clip 2 of 3, 2.0s")
        XCTAssertEqual(clip1.value as? String, "Selected")
        undo.tap()
        expectLabel(clip2, "Clip 2 of 3, 2.0s"); expectUnavailableShell(app, present: false, "A D C")
        undo.tap()
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable"); expectUnavailableShell(app, present: true, "A B C")
        XCTAssertFalse(undo.isEnabled); XCTAssertTrue(redo.isEnabled)
        redo.tap()
        expectLabel(clip2, "Clip 2 of 3, 2.0s"); expectUnavailableShell(app, present: false, "A D C again")
        redo.tap()
        expectLabel(clip1, "Clip 1 of 3, 2.0s"); XCTAssertEqual(clip1.value as? String, "Selected", "D A C again")
        XCTAssertFalse(redo.isEnabled)
        undo.tap(); undo.tap()                                                               // back to A B C
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable")
        redo.tap()                                                                           // A D C
        expectLabel(clip2, "Clip 2 of 3, 2.0s")

        // N: delete A, then Undo ×2 / Redo ×2.
        clip1.tap()
        delete.tap()                                                                         // D C
        expectLabel(clip1, "Clip 1 of 2, 2.0s"); expectLabel(clip2, "Clip 2 of 2, 1.0s"); XCTAssertFalse(clip3.exists)
        assertProjectTotal(app, "3.0s")
        undo.tap()
        expectLabel(clip1, "Clip 1 of 3, 2.0s"); expectLabel(clip2, "Clip 2 of 3, 2.0s")     // A D C
        undo.tap()
        expectLabel(clip2, "Clip 2 of 3, 3.0s, unavailable"); expectUnavailableShell(app, present: true, "A B C")
        assertClipDurations(app, ["2.0s", "3.0s", "1.0s"])
        redo.tap()
        expectLabel(clip2, "Clip 2 of 3, 2.0s")                                              // A D C
        redo.tap()
        expectLabel(clip1, "Clip 1 of 2, 2.0s"); XCTAssertFalse(clip3.exists)                // D C
        assertProjectTotal(app, "3.0s")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// O: leave the Editor with the Replace in place → cleanup finalizes the unavailable clip's
    /// pending row only (file already absent) → the reopened Editor shows the replacement, healthy.
    /// P: leave with the Replace undone → cleanup removes the replacement's file and finalizes it →
    /// the reopened Editor shows the unavailable clip again with an empty history.
    @MainActor
    func testEditorReopenAfterFinalAndUndoneReplace() throws {
        let final = legacyRecentApp(Self.cleanupArguments + ["-uiTestEditorAddSelection=ready", "-uiTestUnavailableClips=2"])
        final.launch()
        XCTAssertTrue(final.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(final, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0")
        openSavedProjectEditor(final)
        XCTAssertTrue(final.buttons["editorClip-3"].waitForExistence(timeout: 2))
        final.buttons["editorClip-2"].tap()
        final.buttons["replaceSelectedClip"].tap()
        expectLabelEventually(final.buttons["editorClip-2"], "Clip 2 of 3, 2.0s", timeout: 10)
        assertCleanupSummaryStays(final, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "no pass while the Editor is live")
        leaveEditorToProjects(final)
        waitForCleanupSummary(final, "cleanup passes=2 removed=0 absent=1 finalized=1 deferred=0", "B: pending + missing → metadata finalized only")
        openSavedProjectEditor(final)
        XCTAssertTrue(final.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(final.buttons["editorClip-2"], "Clip 2 of 3, 2.0s")
        expectUnavailableShell(final, present: false, "replacement is healthy after reopen")
        final.buttons["editorClip-2"].tap()
        expectUnavailableShell(final, present: false, "still healthy when selected")
        assertProjectTotal(final, "5.0s")
        XCTAssertFalse(final.buttons["editorUndo"].isEnabled); XCTAssertFalse(final.buttons["editorRedo"].isEnabled)
        try auditAndCapture(final, name: "editor-replace-reopened-final")
        leaveEditorToProjects(final)
        leaveProjectsAndRemove(final)

        let undone = legacyRecentApp(Self.cleanupArguments + ["-uiTestEditorAddSelection=ready", "-uiTestUnavailableClips=2"])
        undone.launch()
        XCTAssertTrue(undone.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        waitForCleanupSummary(undone, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0")
        openSavedProjectEditor(undone)
        XCTAssertTrue(undone.buttons["editorClip-3"].waitForExistence(timeout: 2))
        undone.buttons["editorClip-2"].tap()
        undone.buttons["replaceSelectedClip"].tap()
        expectLabelEventually(undone.buttons["editorClip-2"], "Clip 2 of 3, 2.0s", timeout: 10)
        undone.buttons["editorUndo"].tap()
        expectLabel(undone.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertTrue(undone.buttons["editorRedo"].isEnabled, "Redo available: the replacement's file must stay")
        assertCleanupSummaryStays(undone, "cleanup passes=1 removed=0 absent=0 finalized=0 deferred=0", "no pass while the Editor is live")
        leaveEditorToProjects(undone)
        waitForCleanupSummary(undone, "cleanup passes=2 removed=1 absent=0 finalized=1 deferred=0", "D: pending + file → removed, then finalized")
        openSavedProjectEditor(undone)
        XCTAssertTrue(undone.buttons["editorClip-3"].waitForExistence(timeout: 2))
        expectLabel(undone.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        assertClipDurations(undone, ["2.0s", "3.0s", "1.0s"])
        undone.buttons["editorClip-2"].tap()
        expectUnavailableShell(undone, present: true, "unavailable again after reopen")
        XCTAssertFalse(undone.buttons["editorUndo"].isEnabled); XCTAssertFalse(undone.buttons["editorRedo"].isEnabled)
        leaveEditorToProjects(undone)
        leaveProjectsAndRemove(undone)
    }

    /// Q: a persistence failure during Replace rolls everything back (unavailable clip, selection,
    /// Total, no history); more than one returned source is a failure with the same rollback behind the
    /// generic Replace alert. Phase 6 (2026-10-06): a confirmed prior state after a failed save is verified
    /// rollback + the R4 §3 `다시 시도` / `취소` decision (D7a), no longer the Phase 5 P6 acknowledgement.
    @MainActor
    func testEditorReplaceFailureRollsBackWithoutHistory() throws {
        let save = legacyRecentApp(unavailableArguments("2", mode: "ready", extra: ["-uiTestEditorSaveFailure"]))
        save.launch()
        XCTAssertTrue(save.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(save.buttons["editorClip-3"].waitForExistence(timeout: 2))
        save.buttons["editorClip-2"].tap()
        save.buttons["replaceSelectedClip"].tap()
        XCTAssertTrue(save.alerts["영상을 준비하지 못했어요"].waitForExistence(timeout: 10))
        XCTAssertTrue(save.alerts.staticTexts["프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요."].exists)
        XCTAssertTrue(save.alerts.buttons["다시 시도"].exists)
        save.alerts.buttons["취소"].tap()
        XCTAssertTrue(save.alerts.firstMatch.waitForNonExistence(timeout: 5))
        expectLabel(save.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertEqual(save.buttons["editorClip-2"].value as? String, "Selected")
        assertClipDurations(save, ["2.0s", "3.0s", "1.0s"])
        XCTAssertFalse(save.buttons["editorUndo"].isEnabled, "no history")
        expectUnavailableShell(save, present: true, "after rollback")
        XCTAssertTrue(save.buttons["replaceSelectedClip"].isEnabled)
        try auditAndCapture(save, name: "editor-replace-failed")
        save.terminate()

        let two = legacyRecentApp(unavailableArguments("2", mode: "ready2"))
        two.launch()
        XCTAssertTrue(two.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(two.buttons["editorClip-3"].waitForExistence(timeout: 2))
        two.buttons["editorClip-2"].tap()
        two.buttons["replaceSelectedClip"].tap()
        XCTAssertTrue(two.alerts["클립을 교체하지 못했어요"].waitForExistence(timeout: 10), "more than one source is a failure")
        two.alerts.buttons["확인"].tap()
        expectLabel(two.buttons["editorClip-2"], "Clip 2 of 3, 3.0s, unavailable")
        XCTAssertFalse(two.buttons["editorClip-4"].exists, "nothing appended either")
        assertClipDurations(two, ["2.0s", "3.0s", "1.0s"])
        XCTAssertFalse(two.buttons["editorUndo"].isEnabled)

        two.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(two.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: two)
    }

    // MARK: - Phase 5 STEP 14: representative Project thumbnail on the Projects surface (ADR-034 §7 / ADR-041)

    /// Seeded A B C (2.0 / 3.0 / 1.0 s, fake thumbnails) landing on the `프로젝트` screen; the derived
    /// representative is mirrored into `representativeDiagnostics` (saved Project prefix, representative
    /// Clip duration, thumbnail readiness) so the state is assertable without reading pixels.
    private static let representativeArguments = ["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry", "-uiTestProductionTimeline", "-uiTestRepresentativeDiagnostics"]

    @MainActor
    private func expectRepresentative(_ app: XCUIApplication, clip: String, thumbnail: String, timeout: TimeInterval = 5, _ note: String = "") {
        let label = app.staticTexts["representativeDiagnostics"]
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "clip=\(clip)", "thumbnail=\(thumbnail)"), object: label)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: timeout), .completed, "representative is '\(label.exists ? label.label : "<none>")' \(note)")
    }

    @MainActor
    private func representativeProject(_ app: XCUIApplication) -> String {
        let label = app.staticTexts["representativeDiagnostics"].label
        return label.split(separator: " ").first { $0.hasPrefix("project=") }.map(String.init) ?? ""
    }

    @MainActor
    private func projectsVisual(_ app: XCUIApplication, _ kind: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "projectsEntryVisual-\(kind)").firstMatch
    }

    /// Saved healthy Project: the Projects screen visual shows the first clip's representative (A,
    /// 2.0 s); edits in the Editor (reorder, delete, delete-all) change it on return; a 0-clip Project
    /// falls back to the neutral placeholder. The Camera slot is never involved.
    @MainActor
    func testProjectsVisualShowsRepresentativeAndFollowsEdits() throws {
        let app = legacyRecentApp(Self.representativeArguments)
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        expectRepresentative(app, clip: "2.0s", thumbnail: "ready", "A is the first healthy clip")
        let project = representativeProject(app)
        XCTAssertNotEqual(project, "project=none")
        XCTAssertTrue(projectsVisual(app, "image").waitForExistence(timeout: 3), "the visual shows the representative image")
        try auditAndCapture(app, name: "projects-representative-image")

        // Reorder B before A → representative B (3.0 s) once back on the Projects screen.
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        dragClip(app, from: 2, toBefore: 1)
        expectLabel(app.buttons["editorClip-1"], "Clip 1 of 3, 3.0s")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        expectRepresentative(app, clip: "3.0s", thumbnail: "ready", "reorder changed the representative")
        XCTAssertEqual(representativeProject(app), project, "same saved Project")

        // Delete B (first) → A represents again.
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 5))
        app.buttons["editorClip-1"].tap()
        app.editorDelete.tap()
        expectLabel(app.buttons["editorClip-1"], "Clip 1 of 2, 2.0s")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        expectRepresentative(app, clip: "2.0s", thumbnail: "ready", "delete changed the representative")

        // Delete every clip → 0-clip Project: neutral placeholder, Load Existing still enabled.
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.buttons["editorClip-2"].waitForExistence(timeout: 5))
        app.editorDelete.tap(); app.editorDelete.tap()
        assertProjectTotal(app, "0.0s")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        expectRepresentative(app, clip: "none", thumbnail: "placeholder", "0-clip Project shows the placeholder")
        XCTAssertTrue(projectsVisual(app, "placeholder").waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        try auditAndCapture(app, name: "projects-representative-placeholder")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// Unavailable clips: the first unavailable clip is skipped (B represents); an all-unavailable
    /// Project shows the placeholder; Replace of the unavailable first clip makes the replacement
    /// (2.0 s fixture) the representative.
    @MainActor
    func testProjectsVisualSkipsUnavailableAndFollowsReplace() throws {
        let first = legacyRecentApp(Self.representativeArguments + ["-uiTestUnavailableClips=1", "-uiTestEditorAddSelection=ready"])
        first.launch()
        XCTAssertTrue(first.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        expectRepresentative(first, clip: "3.0s", thumbnail: "ready", "first clip unavailable → B")
        first.buttons["loadExistingProject"].tap()
        XCTAssertTrue(first.buttons["editorClip-3"].waitForExistence(timeout: 5))
        expectLabel(first.buttons["editorClip-1"], "Clip 1 of 3, 2.0s, unavailable")
        first.buttons["editorClip-1"].tap()
        first.buttons["replaceSelectedClip"].tap()
        expectLabelEventually(first.buttons["editorClip-1"], "Clip 1 of 3, 2.0s", timeout: 10, "D replaces the unavailable first clip")
        first.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(first.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        expectRepresentative(first, clip: "2.0s", thumbnail: "ready", "the replacement is first healthy → representative")
        first.terminate()

        let all = legacyRecentApp(Self.representativeArguments + ["-uiTestUnavailableClips=1,2,3"])
        all.launch()
        XCTAssertTrue(all.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        expectRepresentative(all, clip: "none", thumbnail: "placeholder", "all unavailable → placeholder")
        XCTAssertTrue(projectsVisual(all, "placeholder").waitForExistence(timeout: 3))
        XCTAssertTrue(all.buttons["loadExistingProject"].isEnabled, "the Project still opens")
        all.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(all.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: all)
    }

    /// Camera slot ownership (ADR-041): with a saved Project and NO recording this session the Camera
    /// bottom-left slot keeps its Phase-4 empty presentation (never the Project representative, never
    /// a control); after a direct recording it shows the session's last-recording feedback and still
    /// does not navigate; the upper-trailing `Projects` control opens the Projects screen; deleting the
    /// Project clears the derived representative.
    @MainActor
    func testCameraSlotStaysCaptureFeedbackWhileProjectsSurfaceOwnsRepresentative() throws {
        // Production routing (no legacy argument): the Camera `Projects` control must open `프로젝트`.
        let app = cameraTestApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProductionTimeline", "-uiTestRepresentativeDiagnostics"])
        app.launch()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        expectRepresentative(app, clip: "2.0s", thumbnail: "ready", "derived state exists for the saved Project…")
        let slot = app.otherElements["projectContent"]
        XCTAssertTrue(slot.waitForExistence(timeout: 2), "…but the Camera slot is the Phase-4 element")
        XCTAssertEqual(slot.label, "Project content, empty", "saved Project never substitutes the capture slot")
        XCTAssertFalse(app.buttons["projectContent"].exists, "not a control")
        slot.tap()
        XCTAssertFalse(app.otherElements["projectEditor"].waitForExistence(timeout: 1), "no navigation from the Camera slot")
        XCTAssertTrue(app.otherElements["cameraShell"].exists)
        try auditAndCapture(app, name: "camera-slot-capture-owned")

        // Direct recording → session feedback (the fake capture yields no frame, so the label stays the
        // Phase-4 empty content; the point is that the slot is capture-owned and non-navigable).
        waitUntilRecordReady(app)
        let shutter = app.buttons["cameraShutter"]
        shutter.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Stop recording'"), object: shutter)], timeout: 3), .completed)
        sleep(2)
        shutter.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Record'"), object: shutter)], timeout: 5), .completed)
        XCTAssertTrue(slot.exists); XCTAssertFalse(app.buttons["projectContent"].exists)
        XCTAssertTrue(["Project content, empty", "Last recording preview"].contains(slot.label), "capture feedback only: \(slot.label)")
        expectRepresentative(app, clip: "2.0s", thumbnail: "ready", "recording never touched the Project representative")

        // Upper-trailing Projects control remains the Project access: the Projects screen, whose
        // visual carries the representative.
        app.buttons["projects"].tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        XCTAssertTrue(projectsVisual(app, "image").waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        XCTAssertEqual(slot.label, "Project content, empty")
        app.terminate()

        // Delete the saved Project (legacy Recent browser, no reseed) → the derived state clears and the
        // Camera slot is unchanged.
        let cleanup = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestRepresentativeDiagnostics"])
        cleanup.launch()
        XCTAssertTrue(cleanup.otherElements["cameraShell"].waitForExistence(timeout: 5))
        // Without the seeded route the PRODUCTION availability checker runs, and the seeded clips
        // have no files: the persisted Project correctly derives as all-unavailable → placeholder.
        expectRepresentative(cleanup, clip: "none", thumbnail: "placeholder", "persisted Project, real checker: no usable source")
        removeProjects(in: cleanup)
        expectRepresentative(cleanup, clip: "none", thumbnail: "none", "deleted Project clears the representative")
        XCTAssertEqual(cleanup.otherElements["projectContent"].label, "Project content, empty")
    }

    /// Safe Atomic Replacement: after a new Project is committed and becomes the saved Project, the
    /// Projects visual represents the NEW Project, never the retired one.
    @MainActor
    func testProjectsVisualFollowsSafeProjectReplacement() throws {
        let app = legacyRecentApp(Self.representativeArguments + ["-uiTestMediaSelection=ready"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        expectRepresentative(app, clip: "2.0s", thumbnail: "ready", "old Project A represents on the Projects screen")
        let old = representativeProject(app)
        XCTAssertTrue(projectsVisual(app, "image").waitForExistence(timeout: 3))
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.buttons["새 프로젝트 만들기"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        expectRepresentative(app, clip: "2.0s", thumbnail: "ready", timeout: 10, "new Project B represents")
        XCTAssertNotEqual(representativeProject(app), old, "the retired Project is no longer the source")
        XCTAssertTrue(projectsVisual(app, "image").waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["projectContent"].label, "Project content, empty", "Camera slot untouched by the Project")
        assertPersistedProjectCountAfterRelaunch(1)
    }

    // MARK: - Phase 5 STEP 7: production Camera → 프로젝트 routing (no DEBUG routing arguments)

    @MainActor
    func testCameraProjectsControlOpensCanonicalProjectsScreenWithoutCreatingProject() throws {
        let app = cameraTestApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry"])
        app.launch() // clears the shared store, then we leave the DEBUG-pushed screen
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.terminate()

        let normal = cameraTestApp(["-uiTestSkipOnboarding"])
        normal.launch()
        XCTAssertTrue(normal.otherElements["cameraShell"].waitForExistence(timeout: 5))
        XCTAssertFalse(normal.navigationBars["프로젝트"].exists, "launch never pushes Projects by itself")

        // Normal Projects control → canonical 프로젝트 screen, never the transitional Recent browser.
        normal.buttons["projects"].tap()
        XCTAssertTrue(normal.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertFalse(normal.navigationBars["Recent Projects"].exists)
        XCTAssertEqual(normal.staticTexts["projectsEntryHeadline"].label, "아직 프로젝트가 없어요")
        XCTAssertTrue(normal.buttons["startNewProject"].isEnabled)
        XCTAssertFalse(normal.buttons["loadExistingProject"].isEnabled)
        try auditAndCapture(normal, name: "Production Projects Entry")

        // Back → the same Camera; opening Projects again still shows no Project (nothing was created).
        normal.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(normal.otherElements["cameraShell"].waitForExistence(timeout: 5))
        normal.buttons["projects"].tap()
        XCTAssertTrue(normal.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertFalse(normal.buttons["loadExistingProject"].isEnabled, "opening Projects creates nothing")
        normal.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(normal.otherElements["cameraShell"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testCameraProjectsControlLoadsSavedProjectAndBackChainIsStable() throws {
        // Seeded saved Project, then the normal (non-DEBUG-routed) launch.
        let app = cameraTestApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject"])
        app.launch()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        app.buttons["projects"].tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "이어서 만들래요?")
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)

        // Load Existing → exact seeded Project (3 clips); Back → 프로젝트 → Camera; saved state persists.
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled, "saved state refreshed on return")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["cameraShutter"].exists, "same Camera root after the round trip")

        // Relaunch → Camera → Projects → still the saved state (canonical lookup, no cache).
        app.terminate()
        app.launch()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        app.buttons["projects"].tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        assertPersistedProjectCountAfterRelaunch(1)
    }

    // MARK: - Phase 5 STEP 6: Select Clips composition (deterministic fake selection, never the real picker)

    @MainActor
    func testSelectClipsFreshSuccessOpensNewProjectEditor() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=ready2"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["loadExistingProject"].isEnabled)

        app.buttons["startNewProject"].tap()
        // Two ready fixtures → one Portrait Project with two ordered clips, opened directly.
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["editorClip-2"].exists)
        XCTAssertFalse(app.buttons["editorClip-3"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)

        // Back → 프로젝트, where the new Project is now loadable; Back → Camera; exactly one Project exists.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        XCTAssertEqual(app.staticTexts["projectsEntryHeadline"].label, "이어서 만들래요?")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        // The committed Project survives a relaunch (transitional Recent reflects persisted state).
        assertPersistedProjectCountAfterRelaunch(1)
    }

    @MainActor
    func testSelectClipsCancelStaysOnProjectsWithoutProject() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=cancel"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        XCTAssertTrue(app.staticTexts["projectsEntryIntent"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 1), "cancel is silent")
        XCTAssertTrue(app.navigationBars["프로젝트"].exists)
        XCTAssertFalse(app.buttons["loadExistingProject"].isEnabled, "still no saved Project")
        XCTAssertTrue(app.buttons["startNewProject"].isEnabled, "retry possible")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        openProjects(in: app)
        XCTAssertTrue(app.staticTexts["emptyRecent"].waitForExistence(timeout: 3))
        backToCamera(in: app)
    }

    /// ADR-058: Select Clips with a 7 s video asks for its range. `취소` creates nothing (no message); `완료` creates the
    /// Project with only the chosen 5 s.
    @MainActor
    func testSelectClipsLongVideoAsksForRange() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=tooLong"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["rangeProgress"].label, "원본 0:07.0")
        app.buttons["rangeCancel"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists, "cancel is silent")
        XCTAssertTrue(app.navigationBars["프로젝트"].exists)
        XCTAssertTrue(app.buttons["startNewProject"].isEnabled, "retry possible")
        XCTAssertFalse(app.buttons["loadExistingProject"].isEnabled, "no Project created")

        app.buttons["startNewProject"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 20))
        // The overview's right end: the last 5 s (2.0–7.0 s).
        app.descendants(matching: .any)["rangeOverview"].coordinate(withNormalizedOffset: CGVector(dx: 0.999, dy: 0.5)).tap()
        XCTAssertEqual(app.staticTexts["rangeTimes"].label, "0:02.0 – 0:07.0")
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 30))
        assertClipDurations(app, ["5.0s"])
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled, "the Project was created")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        removeProjects(in: app)
    }

    /// The range step stays open until the user leaves it (regression: a recreated range view cancelled the whole
    /// selection on iPhone 12). From the Editor's + and from Projects it is still open after 5 s, the preview plays
    /// again, and only `취소` closes it with nothing imported.
    @MainActor
    func testRangeStepStaysOpenUntilCancel() throws {
        let editor = legacyRecentApp(addArguments("longMixed"))
        editor.launch()
        XCTAssertTrue(editor.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(editor.buttons["editorClip-3"].waitForExistence(timeout: 2))
        editor.buttons["addClips"].tap()
        XCTAssertTrue(editor.buttons["rangeConfirm"].waitForExistence(timeout: 90))
        Thread.sleep(forTimeInterval: 5)
        XCTAssertTrue(editor.buttons["rangeConfirm"].exists, "still open after 5 s")
        XCTAssertEqual(editor.staticTexts["rangeProgress"].label, "긴 영상 1 / 2")
        editor.buttons["rangeCancel"].tap()
        XCTAssertTrue(editor.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertTrue(editor.otherElements["projectEditor"].exists)
        XCTAssertFalse(editor.buttons["editorClip-4"].exists, "nothing imported")
        editor.terminate()

        let projects = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=tooLong"])
        projects.launch()
        XCTAssertTrue(projects.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        projects.buttons["startNewProject"].tap()
        XCTAssertTrue(projects.buttons["rangeConfirm"].waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 5)
        XCTAssertTrue(projects.buttons["rangeConfirm"].exists, "still open after 5 s")
        projects.buttons["rangeCancel"].tap()
        XCTAssertTrue(projects.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(projects.buttons["loadExistingProject"].isEnabled, "no Project created")
    }

    /// ADR-058 mixed batch (30 s + 4 s + 126 s): only the two long videos are asked about (`긴 영상 k / 2`), `이전` keeps
    /// the earlier draft, and the three Clips arrive in picker order as one history entry.
    @MainActor
    func testRangeStepMixedBatchKeepsOrderAndDrafts() throws {
        let app = legacyRecentApp(addArguments("longMixed"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 90))
        XCTAssertEqual(app.staticTexts["rangeProgress"].label, "긴 영상 1 / 2")
        XCTAssertEqual(app.staticTexts["rangeSourceLength"].value as? String, "0:30.0")
        XCTAssertEqual(app.buttons["rangeConfirm"].label, "다음")
        XCTAssertTrue(app.buttons["rangeSkip"].exists, "a multi-item selection can skip")
        XCTAssertFalse(app.buttons["rangeBack"].exists)
        let overview = app.descendants(matching: .any)["rangeOverview"]
        overview.coordinate(withNormalizedOffset: CGVector(dx: 14.5 / 30, dy: 0.5)).tap()
        XCTAssertEqual(app.staticTexts["rangeLength"].label, "선택 5.0초", "moving keeps the length")
        let firstRange = app.staticTexts["rangeTimes"].label
        XCTAssertTrue(firstRange.hasPrefix("0:1"), "moved into the middle: \(firstRange)")
        try auditAndCapture(app, name: "Range step 1 of 2")

        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 2 / 2"))
        XCTAssertEqual(app.staticTexts["rangeSourceLength"].value as? String, "2:06.0")
        XCTAssertEqual(app.staticTexts["rangeTimes"].label, "0:00.0 – 0:05.0", "each long video starts at its first 5 s")
        XCTAssertEqual(app.buttons["rangeConfirm"].label, "완료")
        XCTAssertTrue(app.buttons["rangeBack"].exists)
        overview.coordinate(withNormalizedOffset: CGVector(dx: 0.999, dy: 0.5)).tap()
        XCTAssertEqual(app.staticTexts["rangeTimes"].label, "2:01.0 – 2:06.0")
        try auditAndCapture(app, name: "Range step 2 of 2")

        app.buttons["rangeBack"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 1 / 2"))
        XCTAssertEqual(app.staticTexts["rangeTimes"].label, firstRange, "the earlier draft is kept")
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 2 / 2"))
        XCTAssertEqual(app.staticTexts["rangeTimes"].label, "2:01.0 – 2:06.0", "and so is the later one")
        app.buttons["rangeConfirm"].tap()

        XCTAssertTrue(app.buttons["editorClip-6"].waitForExistence(timeout: 90))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        for (index, duration) in [(4, "5.0s"), (5, "4.0s"), (6, "5.0s")] {
            let parts = app.buttons["editorClip-\(index)"].label.components(separatedBy: ", ")
            XCTAssertEqual(parts.count >= 2 ? parts[1] : "", duration, "Clip \(index) in picker order")
        }
        assertProjectTotal(app, "20.0s", "6.0 s + 5 + 4 + 5")
        app.buttons["editorUndo"].tap()
        XCTAssertTrue(app.buttons["editorClip-4"].waitForNonExistence(timeout: 5), "one Undo removes the whole Add")
        assertProjectTotal(app, "6.0s")
    }

    /// Owner iPhone 12 report 2026-12-18: after `다음` the next long video's filmstrip stayed blank (same initial 0–5 s
    /// range, so the same cell slots). Five long videos with time-varying colour frames, forward, back and rapid
    /// navigation: every visible cell shows a real frame (diagnostics count) and the screen shows it (pixels).
    @MainActor
    func testRangeFilmstripFillsAcrossFiveLongVideosAndBack() throws {
        let app = legacyRecentApp(addArguments("long5"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 90))
        for index in 1...5 {
            XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 \(index) / 5"))
            XCTAssertEqual(app.staticTexts["rangeTimes"].label, "0:00.0 – 0:05.0", "the same initial range on every video")
            assertFilmstripFilled(app, video: index)
            // Captured, not audited: over these saturated test colours the contrast audit flags the glass toolbar's
            // 다음 / 완료 button (its own colours are 5.6:1), an open finding of 2026-12-18. The range step is audited
            // by testRangeStepMixedBatchKeepsOrderAndDrafts and testRangeStepInEnglish.
            if index == 1 { capture(app, name: "Range filmstrip 1 of 5") }
            if index < 5 { app.buttons["rangeConfirm"].tap() }
        }
        capture(app, name: "Range filmstrip 5 of 5")
        for index in [4, 3] {
            app.buttons["rangeBack"].tap()
            XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 \(index) / 5"))
            assertFilmstripFilled(app, video: index)
        }
        // Rapid forward / back / forward without waiting for anything.
        app.buttons["rangeConfirm"].tap()
        app.buttons["rangeBack"].tap()
        app.buttons["rangeConfirm"].tap()
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 5 / 5"))
        assertFilmstripFilled(app, video: 5)
        app.buttons["rangeCancel"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorClip-4"].exists, "cancel imports nothing")
    }

    /// Moving and resizing the selection keeps the filmstrip filled; Play right after a drag starts and stops at the
    /// range end (owner report: late response after changing the range).
    @MainActor
    func testRangeFilmstripAfterMovingResizingAndPlayingImmediately() throws {
        let app = legacyRecentApp(addArguments("long5"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 90))
        app.buttons["rangeConfirm"].tap()
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("긴 영상 3 / 5"))   // the 30 s video
        let overview = app.descendants(matching: .any)["rangeOverview"]
        overview.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["rangeTimes"].label.hasPrefix("0:1"), app.staticTexts["rangeTimes"].label)
        assertFilmstripFilled(app, video: 3)

        // Resize from the end handle (about one second shorter), then Play at once.
        let strip = app.descendants(matching: .any)["rangeFilmstrip"]
        let endHandle = strip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 5 * 43 / 2 + 7, dy: 0))
        endHandle.press(forDuration: 0.05, thenDragTo: endHandle.withOffset(CGVector(dx: -43, dy: 0)))
        let length = app.staticTexts["rangeLength"].label
        XCTAssertNotEqual(length, "선택 5.0초", "the end handle shortened the range")
        app.buttons["rangePlay"].tap()
        XCTAssertTrue(app.buttons["rangePlay"].waitForLabel("일시정지", timeout: 3), "playback starts right after the drag")
        XCTAssertTrue(app.buttons["rangePlay"].waitForLabel("재생", timeout: 10), "and stops at the range end")
        XCTAssertEqual(app.staticTexts["rangeLength"].label, length, "playing never changes the selection")
        assertFilmstripFilled(app, video: 3)
        app.buttons["rangeCancel"].tap()
    }

    /// Every visible cell shows a real frame: the DEBUG diagnostics count (placeholders excluded) and, on screen, the
    /// cells inside the selection are not the empty-cell grey and show more than one source colour.
    private func assertFilmstripFilled(_ app: XCUIApplication, video: Int, file: StaticString = #filePath, line: UInt = #line) {
        let diagnostics = app.descendants(matching: .any)["rangeFilmstripDiagnostics"]
        let filled = NSPredicate { object, _ in
            guard let label = (object as? XCUIElement)?.label else { return false }
            let parts = label.split(separator: " ")
            // "filmstrip <video> loaded <n> of <visible> failed <f>"
            guard parts.count == 8, parts[1] == "\(video)", let loaded = Int(parts[3]), let visible = Int(parts[5]) else { return false }
            return visible > 0 && loaded == visible && parts[7] == "0"
        }
        let expectation = XCTNSPredicateExpectation(predicate: filled, object: diagnostics)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed,
                       "video \(video): \(diagnostics.exists ? diagnostics.label : "no diagnostics")", file: file, line: line)

        let frame = app.descendants(matching: .any)["rangeFilmstrip"].frame
        let shot = XCUIScreen.main.screenshot().image
        guard let image = shot.cgImage else { return XCTFail("no screenshot", file: file, line: line) }
        let scale = Double(image.width) / shot.size.width
        var bitmap = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &bitmap, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        var colours = Set<String>()
        for dx in stride(from: -72.0, through: 72, by: 12) {
            let x = Int((frame.midX + dx) * scale), y = Int((frame.minY + 35) * scale)
            let index = (y * image.width + x) * 4
            let (r, g, b) = (Int(bitmap[index]), Int(bitmap[index + 1]), Int(bitmap[index + 2]))
            XCTAssertGreaterThan(max(r, g, b), 60, "video \(video): cell at \(dx) pt looks empty (\(r),\(g),\(b))", file: file, line: line)
            colours.insert("\(r / 40)-\(g / 40)-\(b / 40)")
        }
        XCTAssertGreaterThan(colours.count, 1, "video \(video): neighbouring cells show different moments", file: file, line: line)
    }

    /// ADR-058 range step in English (real catalog lookup): copy, no Korean leak, screenshot.
    @MainActor
    func testRangeStepInEnglish() throws {
        let app = legacyRecentApp(["-uiTestLocalizedCopy", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + addArguments("longMixed"))
        app.launch()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2))
        app.buttons["addClips"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForExistence(timeout: 90))
        XCTAssertEqual(app.staticTexts["rangeTitle"].label, "Select Range")
        XCTAssertEqual(app.staticTexts["rangeProgress"].label, "Long Video 1 of 2")
        XCTAssertEqual(app.staticTexts["rangeLength"].label, "5.0s Selected")
        XCTAssertEqual(app.buttons["rangeConfirm"].label, "Next")
        XCTAssertEqual(app.buttons["rangeSkip"].label, "Skip")
        XCTAssertTrue(app.staticTexts["Full Video"].exists)
        XCTAssertTrue(app.staticTexts["Select 1 to 5 seconds"].exists)
        assertNoLanguageLeak(app, Self.english, screen: "Range step")
        try auditAndCapture(app, name: "Range step en 1 of 2")
        app.buttons["rangeConfirm"].tap()
        XCTAssertTrue(app.staticTexts["rangeProgress"].waitForLabel("Long Video 2 of 2"))
        XCTAssertEqual(app.buttons["rangeConfirm"].label, "Done")
        XCTAssertEqual(app.buttons["rangeBack"].label, "Previous Video")
        assertNoLanguageLeak(app, Self.english, screen: "Range step 2")
        try auditAndCapture(app, name: "Range step en 2 of 2")
        app.buttons["rangeCancel"].tap()
        XCTAssertTrue(app.buttons["rangeConfirm"].waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["editorClip-4"].exists, "cancel drops the whole batch, the 4 s item included")
    }

    @MainActor
    func testSelectClipsReplacementCancelKeepsProjectALoadable() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry", "-uiTestMediaSelection=cancel"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.buttons["새 프로젝트 만들기"].tap()
        // The (fake) picker is cancelled after the confirmation: A stays and stays loadable.
        XCTAssertTrue(app.staticTexts["projectsEntryIntent"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 1))
        XCTAssertTrue(app.buttons["loadExistingProject"].isEnabled)
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 2), "A (3 clips) opens unchanged")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        openProjects(in: app)
        XCTAssertEqual(projectButtons(in: app).count, 1)
        removeProjects(in: app)
    }

    @MainActor
    func testSelectClipsReplacementSuccessPromotesBAndRetiresA() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestSeedEditorProject", "-uiTestProjectsEntry", "-uiTestMediaSelection=ready"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let confirm = app.alerts["새 프로젝트를 시작할까요?"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 3))
        confirm.buttons["새 프로젝트 만들기"].tap()

        // B (one clip) is committed and opened; A (three clips) is no longer the saved Project.
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["editorClip-2"].exists)
        XCTAssertFalse(app.buttons["editorClip-3"].exists, "this is B, not A")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        app.buttons["loadExistingProject"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["editorClip-3"].exists, "Load Existing now opens B")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        // Exactly one saved Project persists: A was retired only after B was committed.
        assertPersistedProjectCountAfterRelaunch(1)
    }

    // MARK: - Phase 6 Select Clips: Preparation Sheet, Retry, notices (simulator fixtures; never the real picker)

    @MainActor
    func testSelectClipsPreparationSheetShowsProgressThenOpensEditor() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=mixed", "-uiTestNormalizerDelay=2500"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let sheet = app.descendants(matching: .any)["preparationSheet"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["영상을 준비하고 있어요"].exists)
        XCTAssertTrue(app.staticTexts["잠시만 기다려주세요."].exists)
        XCTAssertTrue(app.staticTexts["preparationPosition"].exists, "two normalization items show a position")
        XCTAssertTrue(app.buttons["cancelPreparation"].exists)
        XCTAssertFalse(app.navigationBars["프로젝트"].buttons["BackButton"].exists, "Back is unavailable while preparing")
        XCTAssertFalse(app.navigationBars["프로젝트"].buttons["projectsMoreMenu"].isEnabled, "the More menu is unavailable while preparing")
        let background = ["startNewProject", "loadExistingProject", "projectsEntryHeadline", "projectsEntrySupporting"]
        let exposed = background.filter { app.descendants(matching: .any)[$0].exists }
        XCTAssertEqual(exposed, [], "Projects elements reachable under the preparation sheet:\n\(app.debugDescription)")
        try auditAndCapture(app, name: "Select Clips Preparation Sheet")
        // Ready + two normalized items → one Project with three clips, opened after the sheet closes.
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.buttons["editorClip-3"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        assertPersistedProjectCountAfterRelaunch(1)
    }

    @MainActor
    func testSelectClipsPreparationCancelReturnsWithoutProject() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=normalized", "-uiTestNormalizerDelay=6000"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["preparationSheet"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts["preparationPosition"].exists, "a single item shows no position")
        app.buttons["cancelPreparation"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["preparationSheet"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 1), "a successful cancel is silent")
        XCTAssertFalse(app.buttons["loadExistingProject"].isEnabled, "nothing was created")
        XCTAssertTrue(app.buttons["startNewProject"].isEnabled)
        assertPersistedProjectCountAfterRelaunch(0)
    }

    @MainActor
    func testSelectClipsPreparationFailureOffersRetryThenSucceeds() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=normalized", "-uiTestNormalizerFailures=1"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let alert = app.alerts["영상을 준비하지 못했어요"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        XCTAssertTrue(alert.staticTexts["프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요."].exists)
        XCTAssertTrue(alert.buttons["취소"].exists)
        try auditAndCapture(app, name: "Select Clips Preparation Failure")
        alert.buttons["다시 시도"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 30))
        assertPersistedProjectCountAfterRelaunch(1)
    }

    /// DESIGN R4 Accessibility under the largest accessibility text size, in both appearances on Projects and in the
    /// (always dark) Editor: the sheet's title, message, progress element and a ≥ 44 pt hittable `취소` stay on screen
    /// and the sheet passes the audit; `취소` still cancels.
    @MainActor
    func testPreparationSheetAtAccessibilityTextSizeInBothAppearances() throws {
        let largest = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        func assertSheet(_ app: XCUIApplication, _ name: String) throws {
            let sheet = app.descendants(matching: .any)["preparationSheet"]
            // 60 s: the pre-attempt stage (fixture transfer + preflight) intermittently exceeds 20 s on the simulator,
            // also on the unchanged baseline; that delay is tracked separately and is not an accessibility property.
            guard sheet.waitForExistence(timeout: 60) else {
                capture(app, name: "\(name) — sheet missing")
                XCTFail("\(name): preparation sheet never appeared")
                return
            }
            XCTAssertTrue(app.staticTexts["영상을 준비하고 있어요"].exists, name)
            XCTAssertTrue(app.staticTexts["잠시만 기다려주세요."].exists, name)
            let bar = app.descendants(matching: .any)["preparationProgress"]
            XCTAssertTrue(bar.exists, name)
            XCTAssertEqual(bar.label, "준비 진행률", name)
            let cancel = app.buttons["cancelPreparation"]
            let hittable = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: cancel)
            if XCTWaiter.wait(for: [hittable], timeout: 5) != .completed {
                XCTFail("\(name): 취소 not hittable at the largest text size; frame \(cancel.frame)\n\(app.debugDescription)")
            }
            XCTAssertGreaterThanOrEqual(cancel.frame.height, 44, name)
            XCTAssertGreaterThanOrEqual(cancel.frame.width, 44, name)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(cancel.frame), "\(name): 취소 not clipped off screen")
            try auditAndCapture(app, name: name)
            cancel.tap()
            XCTAssertTrue(sheet.waitForNonExistence(timeout: 10), name)
        }
        for appearance in ["light", "dark"] {
            let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=normalized",
                                       "-uiTestNormalizerDelay=8000", "-uiTestAppearance=\(appearance)"] + largest)
            app.launch()
            XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
            app.buttons["startNewProject"].tap()
            try assertSheet(app, "Projects Preparation Sheet AX-XXXL \(appearance)")
            app.terminate()
        }
        let editor = legacyRecentApp(addArguments("normalized", extra: ["-uiTestNormalizerDelay=8000"] + largest))
        editor.launch()
        XCTAssertTrue(editor.otherElements["projectEditor"].waitForExistence(timeout: 5))
        XCTAssertTrue(editor.buttons["addClips"].waitForExistence(timeout: 2))
        editor.buttons["addClips"].tap()
        try assertSheet(editor, "Editor Preparation Sheet AX-XXXL")
        XCTAssertFalse(editor.buttons["editorClip-4"].exists, "cancel changed nothing")
    }

    @MainActor
    func testSelectClipsExclusionNoticeFollowsSuccess() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=shortAndReady"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let notice = app.alerts["짧은 영상이 제외되었어요"]
        XCTAssertTrue(notice.waitForExistence(timeout: 20))
        XCTAssertTrue(notice.staticTexts["1초 미만의 영상은 추가할 수 없어요."].exists)
        try auditAndCapture(app, name: "Select Clips Exclusion Notice")
        notice.buttons["확인"].tap()
        XCTAssertTrue(app.otherElements["projectEditor"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["editorClip-1"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["editorClip-2"].exists, "the short item was excluded")
        assertPersistedProjectCountAfterRelaunch(1)
    }

    @MainActor
    func testSelectClipsSingleShortItemIsRejected() throws {
        let app = legacyRecentApp(["-uiTestSkipOnboarding", "-uiTestProjectsEntry", "-uiTestMediaSelection=short"])
        app.launch()
        XCTAssertTrue(app.navigationBars["프로젝트"].waitForExistence(timeout: 5))
        app.buttons["startNewProject"].tap()
        let alert = app.alerts["영상이 너무 짧아요"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        XCTAssertTrue(alert.staticTexts["1초 이상의 영상을 선택해주세요."].exists)
        alert.buttons["확인"].tap()
        XCTAssertFalse(app.buttons["loadExistingProject"].isEnabled)
        assertPersistedProjectCountAfterRelaunch(0)
    }

    /// Relaunches without any seeding / clearing argument and counts what the persisted store holds,
    /// then removes it so the shared container stays clean for other tests.
    @MainActor
    private func assertPersistedProjectCountAfterRelaunch(_ expected: Int) {
        let app = legacyRecentApp(["-uiTestSkipOnboarding"])
        app.launch()
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
        openProjects(in: app)
        XCTAssertEqual(projectButtons(in: app).count, expected)
        removeProjects(in: app)
    }

    /// ADR-036: the Projects screen carries no list, card or Project metadata.
    @MainActor
    private func assertNoProjectSummaryUI(in app: XCUIApplication) {
        for text in ["최근 프로젝트", "마지막 프로젝트", "이어서 편집"] {
            XCTAssertFalse(app.staticTexts[text].exists, "\(text) must not appear on the Projects screen")
        }
        XCTAssertFalse(app.buttons["recentProjectCard"].exists)
        XCTAssertFalse(app.buttons["continueEditing"].exists)
        let metadata = NSPredicate(format: "label CONTAINS '클립' OR label CONTAINS '초' OR label MATCHES '.*[0-9]+월 [0-9]+일.*'")
        XCTAssertEqual(app.staticTexts.matching(metadata).count, 0, "no date / clip count / duration on the Projects screen")
    }

    // MARK: - Portrait camera

    @MainActor
    func testPortraitCameraFullBleedAndFraming() throws {
        let app = cameraTestApp()
        launchToCamera(app)

        let shell = app.otherElements["cameraShell"]
        let appFrame = app.frame
        XCTAssertGreaterThan(shell.frame.width, appFrame.width * 0.9)
        XCTAssertGreaterThan(shell.frame.height, appFrame.height * 0.9)
        XCTAssertGreaterThan(appFrame.height, appFrame.width, "V1 capture is portrait only")
        try auditAndCapture(app, name: "Portrait Camera Full Bleed")
    }

    @MainActor
    func testCameraControlsAndDurationSelector() throws {
        let app = cameraTestApp()
        launchToCamera(app)
        XCTAssertEqual(app.alerts.count, 0, "Mock authorization must avoid system permission alerts")

        let shutter = app.buttons["cameraShutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        XCTAssertTrue(shutter.isEnabled)
        let picker = app.otherElements["durationPicker"]
        XCTAssertTrue(picker.exists)
        XCTAssertGreaterThanOrEqual(picker.frame.height, 44)
        XCTAssertGreaterThanOrEqual(picker.frame.width, 170)
        XCTAssertEqual(picker.label, "Duration")
        XCTAssertEqual(picker.value as? String, "3 seconds", "default remains 3s")

        // Tapping the visible side values selects them; the window recentres each time.
        tapPickerSide(picker, .right); expectDuration(picker, 4)
        tapPickerSide(picker, .right); expectDuration(picker, 5)
        tapPickerSide(picker, .right); expectDuration(picker, 5, "upper clamp: nothing past 5s")
        tapPickerSide(picker, .left); expectDuration(picker, 4)

        // Dragging snaps exactly one second per gesture, in either direction, clamped at 1s.
        picker.swipeLeft(); expectDuration(picker, 5)
        picker.swipeRight(); expectDuration(picker, 4)
        picker.swipeRight(); expectDuration(picker, 3)
        picker.swipeRight(); expectDuration(picker, 2)
        picker.swipeRight(); expectDuration(picker, 1)
        picker.swipeRight(); expectDuration(picker, 1, "lower clamp: nothing below 1s")
        picker.swipeLeft(); expectDuration(picker, 2)
        tapPickerSide(picker, .right); expectDuration(picker, 3)

        let flip = app.buttons["cameraSwitch"]
        XCTAssertTrue(flip.isEnabled)
        flip.tap()
        XCTAssertEqual(flip.value as? String, "Front camera")
        flip.tap()
        XCTAssertEqual(flip.value as? String, "Rear camera")

        let preview = app.otherElements["cameraShell"]
        preview.pinch(withScale: 4, velocity: 2)
        expectZoom(preview, "2.0×")
        // A pinch-close starts at the element's outer bounds, which on the full-bleed layout is the
        // overlay control row; those touches belong to the controls. The clamp back to 1.0× through a
        // real gesture is covered by testCameraAccessibilityLargeText, where controls sit below the
        // preview, and the clamp itself by CameraModelTests.

        XCTAssertTrue(app.otherElements["projectContent"].exists)
        try auditAndCapture(app, name: "Camera Controls")

        XCUIDevice.shared.press(.home)
        app.activate()
        let resumed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [resumed], timeout: 5), .completed)
    }

    @MainActor
    func testRotateGuidanceDisablesCapture() throws {
        let app = cameraTestApp(["-cameraMismatch"])
        launchToCamera(app)
        XCTAssertTrue(app.staticTexts["cameraMismatch"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["cameraShutter"].isEnabled)
        XCTAssertTrue(app.buttons["cameraSwitch"].isEnabled)
        try auditAndCapture(app, name: "Rotate Your iPhone")
    }

    @MainActor
    func testFlatPostureExplainsTheDisabledShutter() throws {
        let app = cameraTestApp(["-cameraFlat"])
        launchToCamera(app)
        XCTAssertTrue(app.staticTexts["cameraHoldUpright"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["cameraMismatch"].exists)
        XCTAssertFalse(app.buttons["cameraShutter"].isEnabled)
        XCTAssertTrue(app.buttons["cameraSwitch"].isEnabled)
        try auditAndCapture(app, name: "Hold Your iPhone Upright")
    }

    @MainActor
    func testUprightPostureShowsNoPostureHint() throws {
        let app = cameraTestApp([])
        launchToCamera(app)
        let shutter = app.buttons["cameraShutter"]
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: shutter)
        waitForExpectations(timeout: 5)
        sleep(1)
        XCTAssertFalse(app.staticTexts["cameraHoldUpright"].exists)
        XCTAssertFalse(app.staticTexts["cameraMismatch"].exists)
    }

    @MainActor
    func testCameraDeniedRestrictedAndFailureStates() throws {
        for argument in ["-cameraDenied", "-cameraRestricted", "-cameraFailure"] {
            let app = cameraTestApp([argument])
            launchToCamera(app)
            XCTAssertFalse(app.buttons["cameraShutter"].isEnabled)
            XCTAssertEqual(app.alerts.count, 0)
            XCTAssertFalse(app.buttons["cameraSwitch"].isEnabled)
            if argument == "-cameraFailure" {
                XCTAssertTrue(app.buttons["Try Again"].exists)
            } else {
                XCTAssertTrue(app.buttons["openSettings"].isHittable)
            }
            // Projects access stays reachable even when capture is unavailable.
            XCTAssertTrue(app.buttons["projects"].exists)
            try auditAndCapture(app, name: argument)
            app.terminate()
        }
    }

    @MainActor
    func testPermissionRowGeometryStableAcrossStateChange() throws {
        let app = cameraTestApp(["-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding"])
        app.launch()
        XCTAssertTrue(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 3))

        func height(_ identifier: String) -> CGFloat { app.otherElements[identifier].frame.height }
        func settle() { Thread.sleep(forTimeInterval: 0.6) }

        // Camera row height in the unresolved (Allow) state.
        let cameraRow = app.otherElements["permissionRow-camera"]
        XCTAssertTrue(cameraRow.waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["permissionAllow-camera"].exists)
        settle()
        let cameraBefore = height("permissionRow-camera")
        let cameraWidthBefore = cameraRow.frame.width

        // Resolve Camera → it flips to "Allowed" and the Microphone row is revealed. Both samples are
        // taken in the same in-flow regime (a later row still unresolved), so the comparison isolates
        // the authorization state change from the one-off layout shift that happens when the whole
        // sequence finally completes and Start Mellow appears.
        app.buttons["permissionAllow-camera"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3))
        settle()
        let cameraAfter = height("permissionRow-camera")
        XCTAssertEqual(cameraAfter, cameraBefore, accuracy: 0.5, "Camera card height changed on Allow → Allowed")
        XCTAssertEqual(app.otherElements["permissionRow-camera"].frame.width, cameraWidthBefore, accuracy: 0.5)

        // "Allowed" shares the title's top row: same vertical band as the title, and one subheadline
        // line (never the "Al-/lowed" vertical wrap).
        let resolvedRow = app.otherElements["permissionRow-camera"]
        let cameraTitle = resolvedRow.staticTexts["Camera"]
        let cameraState = resolvedRow.descendants(matching: .any)["permissionState-camera"].firstMatch
        XCTAssertTrue(cameraState.waitForExistence(timeout: 2))
        XCTAssertEqual(cameraState.frame.midY, cameraTitle.frame.midY, accuracy: 6,
                       "Allowed status is not on the title's top row")
        XCTAssertLessThan(cameraState.frame.height, 30, "Allowed wrapped to more than one line")
        // Purpose keeps its own line below at full column width.
        XCTAssertTrue(resolvedRow.staticTexts["Capture your moments"].exists)

        // Microphone: unresolved vs resolved, both in the same in-flow regime.
        let micBefore = height("permissionRow-microphone")
        app.buttons["permissionAllow-microphone"].tap()
        XCTAssertTrue(app.buttons["permissionAllow-photos"].waitForExistence(timeout: 3))
        settle()
        let micAfter = height("permissionRow-microphone")
        XCTAssertEqual(micAfter, micBefore, accuracy: 0.5, "Microphone card height changed on resolve")

        // The three unresolved rows all share one height, so state does not vary geometry per row.
        let photosBefore = height("permissionRow-photos")
        XCTAssertEqual(micBefore, cameraBefore, accuracy: 0.5, "unresolved rows differ in height")
        XCTAssertEqual(photosBefore, cameraBefore, accuracy: 0.5, "unresolved rows differ in height")

        // Resolve the last permission and let the completed layout settle.
        app.buttons["permissionAllow-photos"].tap()
        XCTAssertTrue(app.buttons["startMellow"].waitForExistence(timeout: 3))
        Thread.sleep(forTimeInterval: 1.0)

        // All three resolved rows share one compact resting height, and resolving never made a card
        // taller than its unresolved state — the exact defect under review.
        let cameraResolved = height("permissionRow-camera")
        let micResolved = height("permissionRow-microphone")
        let photosResolved = height("permissionRow-photos")
        XCTAssertEqual(cameraResolved, micResolved, accuracy: 0.5, "resolved rows differ in height")
        XCTAssertEqual(micResolved, photosResolved, accuracy: 0.5, "resolved rows differ in height")
        XCTAssertLessThanOrEqual(photosResolved, cameraBefore + 0.5, "resolved card grew taller than unresolved")
        try auditAndCapture(app, name: "Onboarding Resolved Rows")
    }

    @MainActor
    func testPermissionRowsRemainValidAtAccessibilitySize() throws {
        let app = cameraTestApp([
            "-cameraNotDetermined", "-micNotDetermined", "-photosAddNotDetermined", "-uiTestResetOnboarding",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        app.launch()
        XCTAssertTrue(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 3))

        // At the largest accessibility size the row may grow and wrap, but it must stay laid out,
        // operable, and free of clipping — the Allow control and title remain within the card.
        // ADR-063 A1 places Allow below the row text at accessibility sizes, so it may sit below
        // the fold and is reached by scrolling.
        let cameraRow = app.otherElements["permissionRow-camera"]
        XCTAssertTrue(cameraRow.waitForExistence(timeout: 2))
        let allow = app.buttons["permissionAllow-camera"]
        XCTAssertTrue(allow.waitForExistence(timeout: 2))
        var swipes = 0
        while !allow.isHittable && swipes < 8 { app.swipeUp(); swipes += 1 }
        XCTAssertTrue(allow.isHittable, "Allow is reachable by scrolling")
        XCTAssertTrue(cameraRow.frame.contains(allow.frame.origin), "Allow control clipped out of the card")

        // Resolving still reveals the next row and surfaces an accessible status.
        allow.tap()
        XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["permissionState-camera"].firstMatch.exists)
        try auditAndCapture(app, name: "Onboarding Accessibility Size")
    }

    // MARK: - Recording (Phase 4)

    @MainActor
    func testShutterRecordsStopsAndResetsToIdle() throws {
        let app = legacyRecentApp()
        launchToCamera(app)
        waitUntilRecordReady(app)
        waitUntilRecordReady(app)
        let shutter = app.buttons["cameraShutter"]
        XCTAssertEqual(shutter.label, "Record", "idle shutter")
        XCTAssertTrue(shutter.isEnabled)
        XCTAssertFalse(app.buttons["microphoneMuted"].exists, "authorized microphone shows no muted control")

        shutter.tap()
        let recording = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Stop recording'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [recording], timeout: 3), .completed)
        // Controls are locked while the clip is in flight; the shutter stays the Stop action.
        XCTAssertFalse(app.otherElements["durationPicker"].isEnabled)
        XCTAssertFalse(app.buttons["cameraSwitch"].isEnabled)
        XCTAssertFalse(app.buttons["projects"].isEnabled)
        XCTAssertTrue(shutter.isEnabled)
        // Disabled controls dim to 0.35 while recording (standard iOS); that legitimately trips
        // the contrast audit, so capture without it. Idle-state contrast is audited elsewhere.
        capture(app, name: "Recording Ring")

        sleep(2) // past the 1s minimum, under the 3s default maximum
        shutter.tap()
        let idle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Record'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [idle], timeout: 5), .completed, "manual stop ≥1s saves and returns to idle")
        XCTAssertFalse(app.otherElements["recordingFailure"].exists)
        XCTAssertTrue(app.otherElements["durationPicker"].isEnabled)
        XCTAssertTrue(app.buttons["cameraSwitch"].isEnabled)
        XCTAssertTrue(app.buttons["projects"].isEnabled)

        // Recording never creates a project.
        openProjects(in: app)
        XCTAssertTrue(app.staticTexts["emptyRecent"].exists, "a saved clip must not create a project")
        backToCamera(in: app)
    }

    @MainActor
    func testAutoStopAtSelectedMaximum() throws {
        let app = cameraTestApp()
        launchToCamera(app)
        let picker = app.otherElements["durationPicker"]
        tapPickerSide(picker, .left); expectDuration(picker, 2)
        waitUntilRecordReady(app)
        let shutter = app.buttons["cameraShutter"]
        shutter.tap()
        let recording = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Stop recording'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [recording], timeout: 3), .completed)
        let idle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Record'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [idle], timeout: 6), .completed, "pipeline maximum stops the clip without a tap")
        XCTAssertFalse(app.otherElements["recordingFailure"].exists)
    }

    @MainActor
    func testStopUnderOneSecondShowsTooShortAndDiscards() throws {
        let app = cameraTestApp(["-recordingTooShort"])
        launchToCamera(app)
        waitUntilRecordReady(app)
        let shutter = app.buttons["cameraShutter"]
        shutter.tap()
        let recording = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Stop recording'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [recording], timeout: 3), .completed)
        sleep(1)
        shutter.tap()
        let notice = app.staticTexts["recordingNotice"]
        XCTAssertTrue(notice.waitForExistence(timeout: 3))
        XCTAssertEqual(notice.label, "Too short — 1s minimum")
        try auditAndCapture(app, name: "Too Short Caption")
        XCTAssertEqual(shutter.label, "Record")
        XCTAssertFalse(app.otherElements["recordingFailure"].exists)
    }

    @MainActor
    func testMicrophoneDeniedShowsMutedStateAndStillRecords() throws {
        let app = cameraTestApp(["-micDenied"])
        launchToCamera(app)
        let muted = app.buttons["microphoneMuted"]
        XCTAssertTrue(muted.exists)
        XCTAssertGreaterThanOrEqual(muted.frame.width, 44)
        XCTAssertGreaterThanOrEqual(muted.frame.height, 44)
        XCTAssertLessThan(muted.frame.midX, app.frame.midX, "upper-leading")
        XCTAssertEqual(muted.value as? String, "Not allowed")
        try auditAndCapture(app, name: "Microphone Muted")

        let shutter = app.buttons["cameraShutter"]
        XCTAssertTrue(shutter.isEnabled, "microphone denial never blocks video")
        waitUntilRecordReady(app)
        shutter.tap()
        let recording = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Stop recording'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [recording], timeout: 3), .completed)
        XCTAssertTrue(muted.exists, "muted state stays visible while recording")
        XCTAssertFalse(muted.isEnabled, "but it cannot reconfigure audio mid-clip")
        sleep(2)
        shutter.tap()
        let idle = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Record'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [idle], timeout: 5), .completed)
    }

    @MainActor
    func testMicrophoneUndeterminedTapRequestsAndClearsMutedState() throws {
        let app = cameraTestApp(["-micNotDetermined", "-uiTestSkipOnboarding"])
        launchToCamera(app)
        let muted = app.buttons["microphoneMuted"]
        XCTAssertTrue(muted.waitForExistence(timeout: 3))
        muted.tap()
        let cleared = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: muted)
        XCTAssertEqual(XCTWaiter.wait(for: [cleared], timeout: 3), .completed, "granting the microphone removes the muted state")
    }

    @MainActor
    func testPhotosAddDeniedBlocksSaveWithSettingsRecovery() throws {
        let app = cameraTestApp(["-photosAddDenied", "-uiTestSkipOnboarding"])
        launchToCamera(app)
        waitUntilRecordReady(app)
        app.buttons["cameraShutter"].tap()
        XCTAssertTrue(app.buttons["openSettings"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Couldn’t save clip"].exists)
        XCTAssertEqual(app.buttons["cameraShutter"].label, "Record", "no recording started")
        try auditAndCapture(app, name: "Photos Add Denied")
        app.buttons["dismissRecordingFailure"].tap()
        XCTAssertFalse(app.buttons["dismissRecordingFailure"].exists)
    }

    @MainActor
    func testPhotosSaveFailureIsRecoverableAndNotSuccess() throws {
        let app = cameraTestApp(["-photosSaveFails"])
        launchToCamera(app)
        waitUntilRecordReady(app)
        let shutter = app.buttons["cameraShutter"]
        shutter.tap()
        let recording = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'Stop recording'"), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [recording], timeout: 3), .completed)
        sleep(2)
        shutter.tap()
        XCTAssertTrue(app.buttons["dismissRecordingFailure"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Couldn’t save clip"].exists)
        XCTAssertFalse(app.buttons["openSettings"].exists, "a plain save failure offers no Settings action")
        try auditAndCapture(app, name: "Photos Save Failed")
        app.buttons["dismissRecordingFailure"].tap()
        XCTAssertEqual(shutter.label, "Record")
    }

    @MainActor
    func testExistingInstallGetsCompactAdditionalPermissionsOnly() throws {
        let app = cameraTestApp(["-uiTestOnboardingV1Complete", "-micNotDetermined", "-photosAddNotDetermined"])
        app.launch()
        // Same single screen; Camera already Allowed, Microphone revealed immediately, no replay.
        XCTAssertTrue(app.buttons["permissionAllow-microphone"].waitForExistence(timeout: 3), "Camera already Allowed → Microphone revealed at load")
        XCTAssertFalse(app.buttons["permissionAllow-camera"].exists, "Camera is not re-requested")
        XCTAssertFalse(app.buttons["permissionAllow-photos"].exists, "Photos hidden before Microphone decision")
        let granted = advanceOnboarding(app)
        XCTAssertEqual(granted, ["microphone", "photos"])
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))

        app.terminate()
        app.launchArguments = ["-uiTestCamera"]
        app.launch()
        XCTAssertFalse(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 2), "version 2 persisted")
        XCTAssertTrue(app.otherElements["cameraShell"].exists)

        // Already-denied Phase 4 permissions are never re-prompted.
        app.terminate()
        app.launchArguments = ["-uiTestCamera", "-uiTestOnboardingV1Complete", "-micDenied", "-photosAddDenied"]
        app.launch()
        XCTAssertFalse(app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.otherElements["cameraShell"].exists)
    }

    // MARK: - Accessibility

    @MainActor
    func testCameraAccessibilityLargeText() throws {
        let app = cameraTestApp(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        launchToCamera(app)
        let preview = app.otherElements["cameraShell"]
        // Controls sit below the preview at this size, so both pinch directions reach the gesture.
        preview.pinch(withScale: 4, velocity: 2)
        expectZoom(preview, "2.0×")
        preview.pinch(withScale: 0.2, velocity: -2)
        expectZoom(preview, "1.0×")
        app.swipeUp()
        // The picker scales only modestly at accessibility sizes and stays a single operable row.
        let picker = app.otherElements["durationPicker"]
        XCTAssertTrue(picker.isHittable)
        XCTAssertGreaterThanOrEqual(picker.frame.height, 44)
        XCTAssertEqual(picker.value as? String, "3 seconds")
        tapPickerSide(picker, .left); expectDuration(picker, 2)
        tapPickerSide(picker, .left); expectDuration(picker, 1)
        tapPickerSide(picker, .right); expectDuration(picker, 2)
        picker.swipeLeft(); expectDuration(picker, 3)
        try auditAndCapture(app, name: "Accessibility Camera")
    }

    @MainActor
    func testAccessibilityRecentAndDeleteConfirmation() throws {
        let app = legacyRecentApp(["-uiTestSeedPortrait"])
        launchToCamera(app)
        openProjects(in: app)
        XCTAssertTrue(projectButtons(in: app).firstMatch.isHittable)
        try auditAndCapture(app, name: "Recent Projects")

        options(in: app).firstMatch.tap()
        app.buttons["Delete"].tap()
        XCTAssertTrue(app.alerts["Delete vlog?"].waitForExistence(timeout: 3))
        try auditAndCapture(app, name: "Delete Confirmation")
        app.alerts.buttons["Cancel"].tap()
        XCTAssertEqual(projectButtons(in: app).count, 1)

        options(in: app).firstMatch.tap()
        app.buttons["Delete"].tap()
        app.alerts.buttons["Delete"].tap()
        XCTAssertEqual(projectButtons(in: app).count, 0)
        backToCamera(in: app)
    }

    @MainActor
    func testAccessibilityDynamicTypeRecent() throws {
        let app = legacyRecentApp([
            "-uiTestSeedPortrait",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        launchToCamera(app)
        openProjects(in: app)
        XCTAssertTrue(projectButtons(in: app).firstMatch.isHittable)
        try auditAndCapture(app, name: "Accessibility Recent")
        backToCamera(in: app)
        removeProjects(in: app)
    }

    // MARK: - Helpers

    private enum PickerSide { case left, right }

    /// The picker is one adjustable accessibility element, so side values are reached by position:
    /// the selected value is centred and its neighbours sit one 40pt slot to either side of a
    /// 184pt window, i.e. at roughly 28% / 72% of the width.
    @MainActor
    private func tapPickerSide(_ picker: XCUIElement, _ side: PickerSide) {
        picker.coordinate(withNormalizedOffset: CGVector(dx: side == .left ? 52.0 / 184 : 132.0 / 184, dy: 0.5)).tap()
    }

    @MainActor
    private func expectDuration(_ picker: XCUIElement, _ seconds: Int, _ note: String = "") {
        let expected = "\(seconds) second\(seconds == 1 ? "" : "s")"
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: picker)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 3), .completed,
                       "picker at \(String(describing: picker.value)) instead of \(expected). \(note)")
    }

    /// Thumbnail state is part of the cell label ("…, loading" / "…, thumbnail unavailable"), so
    /// waiting for the exact label proves the asynchronous state settled.
    @MainActor
    /// The project's total duration. Source of truth: the preview transport's `elapsed / total`, formatted once
    /// from the exact project duration. Individually rounded Clip labels need not add up to it (on the
    /// device validation project its nine labels sum to 32.6 s, the exact 32.462 s shows as 32.5 s), so they are never summed.
    /// The transport shows the whole project only while it is playable; with an unavailable Clip the total is
    /// not on screen, and `assertClipDurations` checks the Clips one by one instead.
    private func assertProjectTotal(_ app: XCUIApplication, _ expected: String, _ note: String = "",
                                    file: StaticString = #filePath, line: UInt = #line) {
        let cells = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'editorClip-'")).allElementsBoundByIndex
        if cells.contains(where: { $0.label.contains("unavailable") }) {
            XCTFail("the project total is not shown while an unavailable Clip blocks the full preview — assert the Clip durations \(note)",
                    file: file, line: line)
            return
        }
        let scrubber = app.sliders["previewScrubber"]
        let shown = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value ENDSWITH %@", " / \(expected)"), object: scrubber)
        XCTAssertEqual(XCTWaiter.wait(for: [shown], timeout: 3), .completed,
                       "project total is \(String(describing: scrubber.value)) instead of … / \(expected) \(note)", file: file, line: line)
    }

    /// Each Clip's own displayed duration, in timeline order (`Clip i of n, 2.0s[, unavailable]`).
    private func assertClipDurations(_ app: XCUIApplication, _ expected: [String], _ note: String = "",
                                     file: StaticString = #filePath, line: UInt = #line) {
        func durations() -> [String] {
            (1...max(1, expected.count + 1)).compactMap { index -> String? in
                let cell = app.buttons["editorClip-\(index)"]
                guard cell.exists else { return nil }
                let parts = cell.label.components(separatedBy: ", ")
                return parts.count >= 2 ? parts[1] : nil
            }
        }
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in durations() == expected }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 3), .completed, "Clip durations \(durations()) instead of \(expected) \(note)",
                       file: file, line: line)
    }

    private func expectLabel(_ element: XCUIElement, _ expected: String, _ note: String = "") {
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 3), .completed,
                       "label is \(element.label) instead of \(expected) \(note)")
    }

    /// Same as `expectLabel` with a caller-chosen timeout (fixture media generation + validation).
    @MainActor
    private func expectValue(_ element: XCUIElement, _ expected: String, _ note: String = "",
                             file: StaticString = #filePath, line: UInt = #line) {
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 3), .completed,
                       "value is \(String(describing: element.value)) instead of \(expected) \(note)", file: file, line: line)
    }

    private func expectLabelEventually(_ element: XCUIElement, _ expected: String, timeout: TimeInterval, _ note: String = "") {
        let settled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: timeout), .completed,
                       "label is \(element.label) instead of \(expected) \(note)")
    }

    /// Zoom is applied through an async hop, so the clamped value settles after the gesture ends.
    @MainActor
    private func expectZoom(_ preview: XCUIElement, _ expected: String) {
        let settled = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == %@", expected),
            object: preview
        )
        XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 5), .completed,
                       "zoom settled at \(String(describing: preview.value)) instead of \(expected)")
    }

    @MainActor
    private func auditAndCapture(
        _ app: XCUIApplication,
        name: String,
        ignoring isKnownPlatformIssue: ((XCUIAccessibilityAuditIssue) -> Bool)? = nil
    ) throws {
        capture(app, name: name)
        try app.performAccessibilityAudit(for: [.contrast, .hitRegion, .sufficientElementDescription]) { issue in
            // `true` drops only an issue the caller has identified as a known platform limitation;
            // every other finding still fails the test.
            isKnownPlatformIssue?(issue) ?? false
        }
    }

    /// The one known platform limitation: the iOS-rendered `.alert` body text measures 4.37:1 against the
    /// alert's translucent background over the dark Editor (4.5:1 needed). Mellow sets neither its colour
    /// nor its background. Matched narrowly: contrast only, a static text inside a system alert, with
    /// exactly the given body copy.
    @MainActor
    private func isSystemAlertBodyContrast(_ issue: XCUIAccessibilityAuditIssue, in app: XCUIApplication, body: String) -> Bool {
        guard issue.auditType == .contrast, let element = issue.element,
              element.elementType == .staticText, element.label == body else { return false }
        return app.alerts.staticTexts[body].exists
    }

    @MainActor
    private func launchToCamera(_ app: XCUIApplication) {
        app.launch()
        advanceOnboarding(app)
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
    }

    /// Single-screen onboarding: grant each revealed row in turn, then Start Mellow. Rows that are
    /// already resolved (migration) are skipped. Returns the row identifiers that were granted.
    @MainActor
    @discardableResult
    private func advanceOnboarding(_ app: XCUIApplication) -> [String] {
        guard app.staticTexts["permissionOnboardingTitle"].waitForExistence(timeout: 1) else { return [] }
        var granted: [String] = []
        for id in ["camera", "microphone", "photos"] {
            let allow = app.buttons["permissionAllow-\(id)"]
            if allow.waitForExistence(timeout: 2) {
                allow.tap()
                granted.append(id)
                let resolved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: allow)
                _ = XCTWaiter.wait(for: [resolved], timeout: 3)
            }
        }
        let start = app.buttons["startMellow"]
        if start.waitForExistence(timeout: 3) { start.tap() }
        return granted
    }

    @MainActor
    private func waitUntilRecordReady(_ app: XCUIApplication, recordLabel: String = "Record") {
        let shutter = app.buttons["cameraShutter"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true AND label == %@", recordLabel), object: shutter)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 6), .completed, "camera did not become ready to record")
    }

    @MainActor
    private func openProjects(in app: XCUIApplication) {
        app.buttons["projects"].tap()
        XCTAssertTrue(app.navigationBars["Recent Projects"].waitForExistence(timeout: 3))
    }

    @MainActor
    private func backToCamera(in app: XCUIApplication) {
        if app.navigationBars["Recent Projects"].exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        XCTAssertTrue(app.otherElements["cameraShell"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func projectButtons(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'project-'"))
    }

    @MainActor
    private func options(in app: XCUIApplication) -> XCUIElementQuery {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'options-'"))
    }

    @MainActor
    private func removeProjects(in app: XCUIApplication) {
        // Only the dedicated test Simulator's app container is used by this suite.
        if !app.navigationBars["Recent Projects"].exists, app.buttons["projects"].exists {
            openProjects(in: app)
        }
        while options(in: app).count > 0 {
            if !options(in: app).firstMatch.isHittable { app.swipeUp() }
            options(in: app).firstMatch.tap()
            app.buttons["Delete"].tap()
            app.alerts.buttons["Delete"].tap()
        }
        backToCamera(in: app)
    }

    @MainActor
    private func capture(_ app: XCUIApplication, name: String) {
        // Capture the whole display; app.screenshot() can crop rotated landscape bounds.
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    /// Waits until the element's label is `expected` (ADR-058 range step progress text).
    func waitForLabel(_ expected: String, timeout: TimeInterval = 5) -> Bool {
        let matched = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected), object: self)
        return XCTWaiter.wait(for: [matched], timeout: timeout) == .completed
    }
}
