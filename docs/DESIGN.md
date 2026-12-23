# Mellow — Design Definition

## 1. Document Purpose

이 문서는 Mellow의 사용자 경험, 화면 구조, 인터랙션 원칙, 시각적 방향을 정의한다.

`PRODUCT.md`가 제품의 목적을 정의하고 `FEATURES.md`가 기능 범위를 정의한다면, 이 문서는 사용자가 그 기능을 실제로 어떻게 경험하는지를 정의한다.

이 문서는 실제 SwiftUI 화면 구현의 디자인 기준으로 사용한다.

기술 구현 방식은 `ARCHITECTURE.md`에서 별도로 정의한다.

확정되지 않은 디자인 세부사항은 임의로 구현하지 않는다.

---

## 2. Design Philosophy

Mellow의 디자인은 영상 자체가 중심이 되어야 한다.

사용자는 앱의 UI를 보기 위해 Mellow를 사용하는 것이 아니라 자신의 순간을 기록하기 위해 Mellow를 사용한다.

모든 화면과 인터랙션은 다음 원칙을 따른다.

### 2.1 Content First

영상이 항상 화면에서 가장 중요한 시각적 요소가 되어야 한다.

UI가 영상보다 강하게 보이지 않아야 한다.

촬영 화면에서는 특히 장식적인 요소를 최소화한다.

### 2.2 Calm

Mellow는 빠르게 반응하지만 시각적으로 조급하게 느껴지지 않아야 한다.

과도한 Animation, Flash, Pop-up, 강한 경고 표현을 피한다.

### 2.3 Simple

한 화면에서 사용자가 내려야 하는 결정의 수를 최소화한다.

한 번에 많은 기능을 보여주지 않는다.

필요한 기능만 현재 Context에 맞게 표시한다.

### 2.4 Natural

버튼을 누른 뒤의 반응과 화면 전환은 사용자가 예상할 수 있어야 한다.

앱의 동작이 놀랍거나 복잡하기보다 자연스럽고 익숙하게 느껴져야 한다.

### 2.5 Fast to Capture

Mellow에서 가장 중요한 행동은 촬영이다.

사용자가 새로운 Vlog를 시작한 뒤 가능한 짧은 단계 안에 촬영 화면으로 진입할 수 있어야 한다.

### 2.6 Minimal Editing

편집 화면은 전문 Video Editor처럼 보여서는 안 된다.

Timeline, Layers, Track과 같은 전문 편집 개념을 가능한 한 사용자에게 노출하지 않는다.

---

## 3. Brand Direction

Mellow의 브랜드는 따뜻하고 차분한 필름 감성을 기반으로 한다.

전체적인 시각 키워드는 다음과 같다.

- Warm
- Calm
- Soft
- Minimal
- Cozy
- Film-inspired
- Gentle
- Personal

Mellow의 브랜드 화면은 ADR-028의 Native Adaptive System Appearance를 따른다.

Camera와 Video Preview 화면에서는 브랜드 컬러보다 영상 콘텐츠의 가독성을 우선한다.

촬영 UI에 브랜드 컬러를 과도하게 적용하지 않는다.

---

## 4. Visual Separation Principle

Mellow의 일반 App UI와 Camera UI는 같은 브랜드에 속하지만 시각적으로 동일하게 만들 필요는 없다.

### Brand-oriented Screens

다음 화면에서는 Mellow의 따뜻한 브랜드 스타일을 적극적으로 사용할 수 있다.

- Home
- Recent
- New Vlog
- Orientation Selection
- Empty State
- Settings
- Export Completion

### Content-oriented Screens

다음 화면에서는 영상 콘텐츠가 UI보다 우선한다.

- Camera
- Clip Preview
- Trim
- Crop
- Full Vlog Preview

Content-oriented Screen에서는 Black, Dark Neutral, White Overlay 등 영상 위에서 높은 가독성을 제공하는 색상을 우선한다.

---

## 5. Information Architecture

Mellow MVP의 기본 화면 구조는 다음과 같다.

- Launch / Splash
  - 첫 실행: Permission Onboarding → Portrait Camera
  - 이후 실행: Portrait Camera
- Portrait Camera (V1의 기본 Application Surface)
  - Quiet Projects Access → 전용 Pushed Projects 화면 `프로젝트`(ADR-035 Destination, ADR-036 Content): 항상 두 개의 중앙 Action `새 프로젝트 시작`(Primary) / `기존 프로젝트 불러오기`(저장 Project 있을 때만 Enabled, ProjectEditor 직접 열기); 표준 Back으로 Camera 복귀. Recent Grid / Card / Metadata 없음; Multi-project Recent Grid는 V1 Primary Flow가 아니며 구조만 보존한다.

Project 내부의 주요 흐름은 다음과 같다.

- Camera
- Import Video
- Clip Organizer
- Trim / Crop
- Preview
- Export

사용자가 기능 구조를 이해하기 위해 복잡한 Navigation Hierarchy를 학습할 필요가 없어야 한다.

---

## 6. Launch

ADR-032에 따라 V1의 시작 경험은 Splash이며 Format Chooser, Home Dashboard와 중간 New Vlog Button을 두지 않는다.

첫 실행은 `Splash → Permission Onboarding → Portrait Camera`, 이후 실행은 `Splash → Portrait Camera`다.

제품 원칙은 `Mellow를 열면 바로 촬영을 시작한다`이며 Camera가 기본 Application Surface가 된다.

ADR-028의 `Choose your vlog format` Orientation Chooser와 Format-first Creation은 V1 Target UX에서 제거되며 Phase 2 Visual Baseline은 `DECISIONS.md`의 승인 기록으로 보존한다.

### Splash

승인된 Splash Asset은 `MellowSplashLogo`이며 Catalog 위치는 `MellowApp/Resources/Assets.xcassets/MellowSplashLogo.imageset`이다.

Launch 표현은 승인된 Camera-symbol Logo Artwork만 사용한다.

Marketing Copy, Tagline, Loading 비율 표시, Onboarding 문구와 장식 Illustration은 두지 않는다.

Native iOS Launch Screen / Launch Presentation에 Logo를 중앙 배치하고 인위적인 Timer, 강제 지연과 긴 Animation 없이 Application 상태가 준비되는 즉시 전환한다.

Splash는 Brand Identity, Launch Continuity와 Onboarding / Camera로의 매끄러운 전환을 위한 것이며 시작을 의도적으로 지연시키기 위한 화면이 아니다.

정확한 Logo 표시 크기와 Light / Dark Background 표현은 구현 Visual Review 세부로 남긴다.

시작 경험에는 Recent Item을 직접 표시하지 않으며 사용자에게 Draft 용어를 노출하지 않는다.

## 6.1 Permission Onboarding

Camera 진입 전 Onboarding은 기능 동작을 설명하고 필수 권한을 준비하는 목적의 간단한 단계다.

이 단계의 목적은 `Splash → Portrait Camera` 전환의 갑작스러운 권한 실패를 줄이고, 사용자 기대를 맞추는 것이다.

Camera 권한은 설명 상태에서 요청되며, 안내 자체와 시스템 권한 요청은 분리한다.

ADR-033에 따라 첫 실행 Onboarding은 `Camera → Microphone → Photos Add`를 각각 설명한 뒤 한 번에 하나씩 시스템 요청하며 iOS 권한 Sheet를 동시에 띄우지 않는다. Microphone은 선택(거부 시 무음 Recording), Photos는 가장 좁은 Add-to-library 권한이며 Location은 요청하지 않는다. Phase 3 구현의 Camera-only 요청은 Phase 4에서 이 순서로 확장한다.

Onboarding은 완료 기록이 없고 Camera, Microphone, Photos Add 가운데 하나라도 아직 결정되지 않은 경우에 표시하고 세 권한이 모두 결정되어 있으면 건너뛰며(ADR-033), 완료 상태는 앱 재실행 간에 유지되는 app-level flag로 추적한다.

Onboarding은 첫 실행에서만 강하게 제시되며, 앱 전체에서 반복되지 않는다.

---

## 7. Recent

> **현재 상태(2026-09-15, Phase 5 STEP 7):** 이 화면은 Canonical Camera 경로에서 더 이상 진입하지 않는다(Camera `Projects` → `프로젝트`, §11 Projects Access 참조). 아래 내용은 Phase 2 당시 승인 기록이며 Multi-project Recent Browser 구조는 Post-V1 복원 결정 전까지 DEBUG 회귀 경로로만 보존한다.

ADR-033에 따라 V1은 편집 가능한 저장 Project를 하나만 유지하며 Camera `Projects` Entry가 저장 Project가 없으면 `Select Clips`, 있으면 `Load Last Saved` / `Select Clips`를 제공한다. 아래 Multi-project Recent Grid는 ADR-028 당시의 승인 기록이며 V1 Primary Projects Flow가 아니고 Post-V1 복원 결정 전까지 구조만 보존한다.

Recent Projects는 ADR-028에 따라 전용 화면의 두 열 Adaptive Thumbnail Grid로 표시하고 Accessibility Size에서는 한 열로 전환한다.

Phase 2는 실제 Thumbnail을 생성하지 않으며 Orientation과 무관하게 동일한 외부 Placeholder Geometry를 유지한다.

프로젝트는 마지막 수정 시각을 기준으로 최근 항목부터 표시하는 방향을 우선한다.

### Phase 2 Project Information

ADR-028에 따라 Neutral Placeholder, 기존 Domain의 자동 Project Name, Project Orientation / Aspect Ratio와 Clip Count만 표시한다.

Recent의 날짜 기반 표시 이름만 `Sep 13 · 9:10 AM`과 같은 Locale-aware Compact Month / Day 및 Short Time으로 표현하며 Canonical Domain displayName은 변경하지 않고 일반 Text Size에서 한 줄, Accessibility Size에서 필요한 줄바꿈을 허용한다.

추가 Creation / Modified Timestamp와 Duration은 표시하지 않는다.

0 Clip Project도 동일한 Item에 `0 clips`로 표시하며 별도 Card나 Draft Category를 만들지 않는다.

Thumbnail은 현재 Project의 logical Clip Order에서 첫 번째 Healthy / Usable Clip을 기본 대표 이미지로 사용한다.

Unavailable Clip은 Recent의 Representative Thumbnail Source가 될 수 없으며 Representative Source의 `첫 번째`는 Clip 생성 시각이나 Filename이 아니라 current logical Clip Order를 기준으로 판단한다.

Clip이 없거나 모든 Clip이 Unavailable인 Project는 unrelated Media를 재사용하지 않는 neutral Placeholder를 표시할 수 있다.

Representative Thumbnail은 현재 Project를 대표하는 Derived Representation이므로 Thumbnail Failure를 destructive Project Error처럼 표현하지 않으며 Project / Clip Media, Recent 진입과 다른 Project를 유지한다.

Representative Source는 Reorder, Delete, Undo Restore, Replace 성공, Availability Change와 Project Reload 또는 Reconciliation 뒤에 다시 평가하며 Replace Failure는 기존 Unavailable Placeholder와 current Representative 상태를 유지한다.

Representative Thumbnail은 가능한 범위에서 Project Orientation, Framing, Transform, Direct-recorded Front Mirror Semantics와 SDR Interpretation을 반영한 current effective edited appearance와 일치해야 한다.

정확한 Placeholder Illustration, Thumbnail Crop, Corner Radius, Overlay, Badge, Unavailable Visual과 Thumbnail Frame Selection은 Phase 2 또는 해당 Owning UX Gate에서 결정하되 0 Clip 또는 All-unavailable 상태를 Corruption처럼 표현하지 않는다.

---

## 8. New Vlog

ADR-032에 따라 V1에는 별도의 New Vlog Action과 형식 선택 단계가 없다.

사용자는 Splash 이후 Portrait Camera에 도달하며 프로젝트 이름을 입력하도록 요구하지 않는다.

기본 흐름은 다음과 같다.

1. Splash
2. 첫 실행에서는 Permission Onboarding
3. Portrait Camera 진입

App Launch만으로 비어 있는 Project를 저장하지 않으며 Camera 표시와 Recording 성공도 Project를 만들지 않고 Project는 Projects 화면의 영상 선택이 Commit될 때만 만들어진다(ADR-033).

사용자가 촬영 전에 입력해야 하는 필수 Text Field는 두지 않는다.

---

## 9. Orientation Selection

ADR-032에 따라 V1은 Orientation Selection 화면을 제공하지 않으며 새 프로젝트는 항상 `9:16 Portrait`이다.

아래 두 형식은 Domain / Schema가 계속 표현하는 값이며 Landscape 선택 UI의 복원은 Post-V1 Product Decision이다.

### Portrait

**9:16**

세로 기반의 Mini Vlog를 위한 모드다.

### Landscape

**16:9**

가로 기반의 Mini Vlog를 위한 모드다.

두 옵션은 기술적인 설정 항목처럼 보이지 않고 시각적으로 이해하기 쉬운 선택지로 표현한다.

화면 비율 Preview 또는 간단한 Visual Representation을 사용할 수 있다.

Phase 2의 `선택 즉시 저장 후 Camera 진입` 흐름은 ADR-032의 Format Chooser 제거와 함께 V1에서 사용하지 않으며 Launch 시점 생성으로 대체하지 않는다.

Project 삭제는 Item Menu의 Delete에서 System Confirmation Alert를 거치며 Phase 2에서 Swipe-to-delete는 사용하지 않는다.

---

## 10. Orientation Behavior

프로젝트 Orientation은 프로젝트 생성 시 결정되고 프로젝트가 유지되는 동안 변경하지 않는다.

기기의 물리적 회전으로 프로젝트 비율을 자동 변경하지 않는다.

ADR-032에 따라 V1이 지원하는 Capture 자세는 upright Portrait이며 아래 16:9 Project 동작은 Landscape 복원 Phase가 소유한다.

### 9:16 Project

사용자가 iPhone을 Portrait 방향으로 들고 촬영하도록 유도한다.

기기가 Landscape 방향으로 회전된 경우 촬영 화면 위에 조용한 Orientation 안내를 표시한다.

### 16:9 Project

사용자가 iPhone을 Landscape 방향으로 들고 촬영하도록 유도한다.

기기가 Portrait 방향인 경우 가로 방향으로 돌리라는 안내를 표시한다.

Orientation mismatch 상태를 오류처럼 강하게 표현하지 않는다.

안내는 영상 Preview를 크게 가리지 않아야 한다.

새 Recording은 Device Orientation이 Project Orientation과 일치할 때만 시작한다.

9:16 Project는 Portrait Posture, 16:9 Project는 Landscape Left 또는 Landscape Right에서 Recording을 시작할 수 있다.

Face Up, Face Down, Unknown 또는 아직 안정적으로 판단할 수 없는 Orientation에서는 새 Recording을 시작하지 않는다. (ADR-033 Amendment 2026-11-24: 새 Recording은 확인된 물리적 upright Portrait에서만 시작하며 Portrait Interface만으로는 시작하지 않는다; 유일한 예외는 Camera 화면의 Orientation 보고가 다시 시작되는 전환 동안 — 직전 확인 자세가 upright Portrait였을 때, 첫 명시적 측정이 오거나 1초가 지날 때까지 — 이다.) (ADR-033 Amendment 3, 2026-12-21: Face Up / Face Down은 이번 Camera 방문에서 확정된 방향이 없는 거의 수평 자세(θ > 80°에서 진입, 75° 이하에서 해제)만 뜻한다. 앞뒤 기울기 자체는 새 Recording 시작을 막지 않으며, 확정된 Portrait는 거의 수평까지 숙이거나 올려도 유지된다.)

Shutter는 이 판정에 따라 활성 / 비활성으로 표시되고 Tap도 같은 판정을 쓴다: 새로 실행한 직후에는 기기를 세워 물리적 Portrait가 확인될 때 활성화되며, Face Up / Face Down이나 전환 밖의 Unknown 상태에서는 `Rotate your iPhone` 안내 없이 비활성으로 남는다. (ADR-033 Amendment 3, 2026-12-21: Face Up / Face Down은 이번 Camera 방문에서 확정된 방향이 없는 거의 수평 자세(θ > 80°에서 진입, 75° 이하에서 해제)만 뜻한다. 앞뒤 기울기 자체는 새 Recording 시작을 막지 않으며, 확정된 Portrait는 거의 수평까지 숙이거나 올려도 유지된다.)

ADR-033 Shutter Orientation Amendment 2(2026-12-20)에 따라 자세는 Core Motion 중력 방향으로 판정하므로 거치대에 고정해 움직이지 않은 기기도 바로 Shutter가 활성화되며(Amendment 2의 "수직 기준 60°까지 허용, 65°를 넘으면 누운 상태"는 Amendment 3(2026-12-21)이 대체했다: 75° / 80°는 기울기 한계가 아니라 방향 신뢰도 경계이고, 확정된 방향은 거의 수평에서도 유지되며, 확정된 방향 없이 θ > 80°일 때만 누운 상태다), upright Portrait가 확인되지 않아 Shutter가 비활성인 상태가 0.6초 이어지면 같은 형태의 작은 Capsule로 `Hold your iPhone upright`(ko: `iPhone을 세워 주세요`)를 표시한다.

Recording을 시작할 수 없는 상태임은 이해 가능해야 하지만 Project Aspect Ratio를 바꾸거나 Camera를 자동 회전시키지 않고 quiet / subtle / content-first Rotate Device Guidance를 제공한다.

정확한 Icon, Wording, Banner / Toast / Overlay 형태, Animation과 위치는 Phase 3 Structural UX Gate에서 결정한다.

Recording이 시작된 뒤 Device를 회전해도 현재 Recording을 자동 Stop / Restart하지 않고 Project Orientation과 Clip Aspect Ratio를 변경하지 않으며 다음 Record 요청 전에 Orientation을 다시 확인한다.

ADR-033에 따라 Active Recording 중에는 `Rotate your iPhone`을 차단 상태로 표시하지 않으며 Progress와 Shutter Stop이 Primary로 유지된다. Recording이 끝나면 즉시 자세를 재평가하여 upright Portrait이 아니면 `Rotate your iPhone` 안내를 복원하고 다음 Recording을 막는다.

---

## 11. Camera Screen

Camera는 Mellow에서 가장 중요한 화면이다.

사용자는 Camera를 열었을 때 별도의 설명 없이 바로 촬영 방법을 이해할 수 있어야 한다.

Camera Preview는 화면을 거의 전부 차지하는 Full-bleed 구조로 유지한다.

ADR-032에 따라 V1 Camera는 Portrait 9:16 전용이며 Camera가 기본 Application Surface다.

Splash / Onboarding 단계에서 Camera Foundation 준비가 완료되어도 Camera Preview는 실제 Camera 진입 전에 시작하지 않는다.

Camera Surface는 9:16 Framing Guide나 외곽 Dim 없이 Edge-to-edge Live Preview를 사용하며 Portrait 9:16은 내부 Output Policy로만 유지한다(ADR-032 Phase 3 Physical Gate Resolution).

### Projects Access

Format Selection 화면이 사라지므로 Projects 진입은 Camera Chrome으로 이동한다. ADR-033에 따라 구조는 `Portrait Camera → Projects → Select Clips`(저장 Project 없음) 또는 `Portrait Camera → Projects → Load Last Saved / Select Clips`(저장 Project 있음)이며 `Select Clips`로 대체할 때는 `Creating a new project will replace your last saved project.`에 해당하는 확인을 거친다.

Projects는 조용한 Secondary Action으로 유지하고 Camera가 시각적으로 우선한다.

Camera에 Recent Grid를 직접 표시하지 않고 `Continue an existing project?` CTA도 사용하지 않으며 Multi-project Recent Browser는 V1 Primary Flow가 아니다.

선호 배치는 Camera Chrome의 Upper Trailing이고 Accessibility Label은 `Projects`이며 정확한 SF Symbol, 크기, 간격과 Press 표현은 구현 Polish로 남긴다.

#### Projects 화면 — Final Visual Baseline (ADR-036 Interaction, 승인 Mockup)

Projects는 Native NavigationBar(중앙 Inline Title `프로젝트`, 시스템 Back)를 가진 전용 Pushed 화면이며 Project 관리 화면이 아니라 **단순한 결정 화면**이다. Navigation Bar 아래 남은 영역을 Content Canvas로 보고 하나의 Content Group을 **수평 + 수직 중앙**에 놓는다(Geometry-aware Layout, 고정 Top Offset / 절대 좌표 없음; Dynamic Type 초과 시 Clipping / Font 축소 대신 Scroll).

**공통 구조(순서 고정):** ① 작은 상단 Visual(~80pt Rounded Square, Radius 20, 장식용 / Tap 불가 / VoiceOver 제외) ② 상태별 Headline(title2 Semibold) ③ 상태별 Supporting Copy(subheadline, `.label`) ④ Compact Primary `+ 새 프로젝트 시작` ⑤ Quiet Secondary `기존 프로젝트 불러오기`. Supporting Copy → Primary 간격이 Primary → Secondary 간격보다 크며 두 Action은 하나의 선택 단위로 읽힌다.

- **저장 Project 없음:** Visual = 중립 Placeholder(`tertiarySystemFill` + `film` Symbol). Headline `아직 프로젝트가 없어요`. Supporting `촬영한 순간들을 골라 / 첫 번째 Vlog를 만들어보세요.`. Primary Enabled, Secondary **Disabled**(같은 위치, 감소된 강조, 사용할 수 없음 Accessibility State).
- **저장 Project 있음:** Visual = Project Representative Visual Contract — 이후 Thumbnail Slice가 ① Canonical Representative Project Thumbnail ② 첫 Usable Clip Thumbnail ③ Placeholder 우선순위로 공급하며(Aspect Fill, Rounded Square Clip), 공급되기 전에는 결정적으로 Placeholder를 사용하고 Thumbnail이 존재한다고 주장하지 않는다. Headline `이어서 만들래요?`. Supporting `마지막으로 저장한 프로젝트가 있어요.`. Primary / Secondary 모두 Enabled; Secondary는 List / Card / 추가 확인 없이 ProjectEditor를 직접 연다. (2026-11-23 문서 대조: Representative Thumbnail은 Phase 5에서 구현되어 이 Visual에 공급된다 — `ff42ad2`.)
- **Primary Style:** Compact Rounded Rectangle(Radius 16, ~260pt 폭, ≥52pt, Capsule / Edge-to-edge 아님), Decorative `plus` Symbol + Label(Accessibility Label은 `새 프로젝트 시작`). Background는 Light / Dark 동일한 Mellow Signature Gradient(§30 Mellow Signature Colors, `#FF8A65 → #FF7A45 → #FF5E3A` Horizontal), Foreground는 `plus`와 Label 모두 Near-black Signature Foreground. Glow / Shadow / Border / Gradient Animation 없음 — 이 CTA가 Appearance를 가로지르는 Brand Anchor다.
- **Secondary Style:** Border / Background 없는 중앙 Text Button(subheadline Semibold, `.primary`, ≥44pt Target). Disabled는 같은 자리에서 감소된 강조(Contrast Audit 통과 수준)로 남고 VoiceOver가 사용할 수 없음을 알린다. Destructive Styling은 대체 확인 Alert에만 있다.
- **표시하지 않음:** `최근 프로젝트` / `마지막 프로젝트` Section, Project Card, Project 날짜 / 이름, Clip 수, 길이, `이어서 편집`, Recent List / Grid, Caption / Badge / Overlay, Illustration, Dashboard.
- **Project 삭제(ADR-036 Revision 1, 2026-11-23):** 저장 Project가 있을 때만 Navigation Bar Trailing에 `더 보기` Menu가 나타나고 그 안에 `프로젝트 삭제`가 있다(22절). 두 Primary 선택의 위치와 Style은 그대로다.
- VoiceOver 순서: Navigation → Headline → Supporting → `새 프로젝트 시작` → `기존 프로젝트 불러오기`. 화면 Copy는 임시 Korean V1 Copy이며 Localization은 이후 Polish다. (2026-11-24 갱신, ADR-051: V1은 English와 Korean을 지원하며 이 Korean Copy는 Korean App 언어의 문구로 유지되고 English에서는 `Start New Project` / `Load Existing Project`로 표시된다.)

### Primary Controls

Control은 미리보기 위에 오버레이로 배치한다.

- Record(Shutter)
- 최대 Duration Picker(1s–5s, 기본 3s)
- Front / Rear Camera Switch
- Projects(Upper Trailing)
- `mic.slash` 상태 Control(Microphone을 사용할 수 없을 때만, Upper Leading)
- Latest-capture Slot(좌하단, Tap 동작 없음 — ADR-041)

Root Camera에는 Back, Import Video와 Recorded Clips 진입을 두지 않는다(ADR-033 / ADR-041).

Primary Record Button은 촬영 화면에서 가장 명확한 Action이어야 한다.

기타 Control은 Record Button보다 시각적 우선순위가 낮아야 한다.

Rear Camera는 기본 1× Wide Capture와 1× 이상 Continuous Zoom을 Preview 및 Recording 중 지원한다.

Rear Zoom은 Content-first Interaction을 유지하며 0.5× / 1× / Telephoto Lens Selector 또는 물리 Lens 선택 UI를 제공하지 않는다.

Phase 3 승인 구조는 동일한 Rear 1× Wide Camera에서 1.0×–2.0× Pinch-to-zoom이며 양 끝에서 Clamp한다.

Persistent Zoom Button / Slider는 없으며 Gesture 중 작은 Numeric Indicator만 허용하고 Gesture Feel은 iPhone 12에서 조정할 수 있다.

Front Camera에는 Zoom UI / Gesture를 제공하지 않는다.

Front Preview는 Mirrored Appearance를 사용하고 Mellow에서 직접 촬영한 Front Clip의 Preview / Editing / Export도 사용자가 촬영 중 본 Mirrored Framing과 일치해야 한다.

Mirror Toggle은 MVP에서 제공하지 않는다.

---

## 12. Recording Interaction

사용자가 Record Button을 누르면 즉시 녹화를 시작한다.

사용자는 선택한 최대 Duration 이전 언제든 Record Button을 다시 눌러 녹화를 종료할 수 있다.

선택한 최대 Duration에 도달하면 Mellow가 자동으로 Recording을 종료한다.

Camera는 `1s / 2s / 3s / 4s / 5s` 최대 Recording Duration을 제공하고 기본 선택은 `3s`다.

선택은 Camera / Capture-level 설정으로 Clip 사이에 변경할 수 있으며 Project-level 불변 속성이 아니다. 마지막으로 선택한 값은 App-level Camera Preference로 기억되어 다음 실행에서도 유지되며, 저장된 유효한 선택이 없으면 3초다(ADR-029 Clarification 2026-11-24).

Preset은 정확한 Output 길이를 강제하지 않으며 3s 선택 후 1.4초에 수동 종료할 수 있다.

ADR-033에 따라 Shutter는 Idle에서 Tap → 시작, Recording 중 Tap → Manual Early Stop이며 Hold-to-record는 없다. 실제 길이가 1.0초 이상이면 Finalize / Photos 저장, 1.0초 미만이면 폐기한다. Recording 중에는 Duration Picker, Flip, Projects와 Navigation을 잠그고 Shutter만 Stop Control로 유지하며 저장 성공 / 폐기 / 실패 후 복원한다.

Recording은 Project를 만들지 않는다. 성공한 Clip은 Photos에 저장되며 Project는 `Projects → Select Clips`에서만 만들어진다.

Microphone이 Denied / Restricted이면 `mic.slash` 형태의 조용한 Muted 상태를 표시하고 무음으로 계속 촬영할 수 있으며 이 Control은 Camera를 시각적으로 지배하지 않는다.

녹화 중 Pause / Resume 기능은 제공하지 않는다.

---

## 13. Recording Feedback

Record Button 주변에 선택한 최대 Duration Recording Progress를 표현하는 Circular Progress 형태를 우선 검토한다. (구현됨: Shutter 주변 Progress Ring이며 숫자 Timer는 표시하지 않는다 — ADR-033.)

Progress 표현은 Timer를 읽지 않아도 촬영 종료가 가까워지고 있음을 직관적으로 알 수 있게 해야 한다.

화면 중앙에 큰 Countdown 숫자를 표시하지 않는다. ADR-033에 따라 Shutter 주변 Circular Progress Ring이 `elapsed / selected maximum`을 표현하는 Primary Progress Surface이며 `00:02 / 00:03` Text, 큰 Duration Text나 별도 Timeline / Progress Bar를 두지 않는다. Ring 색상은 Visual 구현 결정이다.

마지막 구간에서는 기존 Visual Progress 변화로 자동 종료가 가까워졌음을 자연스럽게 알릴 수 있다.

Recording Start에는 Haptic을 사용하지 않고 Successful Manual Stop과 Successful selected-maximum Auto-stop 완료 시에만 동일한 종료 의미의 subtle completion haptic을 제공하며 종료 직전 예고 Haptic으로 사용하지 않는다.

Haptic은 기존 Visual Recording State / Circular Progress / Completion State를 보조하며 Haptic을 사용할 수 없거나 사용자가 인지하지 못해도 Recording 상태를 이해할 수 있어야 한다.

Error / Interruption Haptic은 Pending이며 정확한 구현과 Tuning의 범위는 29절을 따른다.

---

## 14. Camera Switching

Front Camera와 Rear Camera 전환은 녹화하지 않는 상태에서만 가능하다.

Recording 중에는 Camera Switch 기능을 비활성화한다.

사용자가 촬영 중 Camera Switch Control을 실수로 누르더라도 현재 Recording이 손상되지 않아야 한다.

Front와 Rear Camera 동시 촬영은 MVP에 포함하지 않는다.

Rear Zoom은 Front / Rear Camera Switching과 다른 Interaction이며 Recording 중에도 같은 Rear Camera와 Clip을 유지한 채 사용할 수 있다.

---

## 15. Import Video

사용자는 Projects 화면(`새 프로젝트 시작`, ADR-035 / ADR-036)과 Project Editor(`+` Add / `클립 교체` Replace, ADR-037 / ADR-040)에서 System PhotosPicker로 기존 Photos Library 영상을 추가한다. Camera Chrome에는 별도 Import Control이 없다(ADR-041).

Import 기능은 Camera 촬영보다 숨겨져서는 안 되지만 Record Button보다 높은 시각적 우선순위를 갖지 않는다.

다중 선택 PhotosPicker(Select Clips, Editor Add)는 선택한 영상마다 선택 순서 번호 배지를 표시하는 Ordered Selection(`selectionBehavior: .ordered`)을 사용하며, 선택을 해제했다가 다시 선택한 영상은 마지막 번호를 받고 그 최종 번호 순서가 Clip 순서가 된다(ADR-037 Picker 선택 순서).

Replace(`클립 교체`)는 영상 하나만 고르므로 기존 단일 선택 동작을 유지하고 번호 배지를 쓰지 않는다.

번호 배지와 순서 표시는 System PhotosPicker가 그리며 Mellow는 별도 선택 UI, 선택 수 제한, 확인 단계를 추가하지 않는다.

ADR-042에 따라 Photos에서 선택한 영상은 1.0초 미만이면 받아들이지 않고 `1.0s <= duration <= 5.0s`(양 끝 포함)이면 전체를 가져온다. ADR-058(2026-12-18)에 따라 5.0초를 초과하는 영상은 거부하지 않고 아래 `구간 선택` 화면을 거친다.

1.0초보다 짧은 영상은 가져오지 않는다. (ADR-058 이전 기록: 5.0초보다 긴 영상도 가져오지 않았고 Segment Selection 화면이 없었다. 아래 5.0초 초과 거부 안내 Copy는 그 기록이며 Phase 6 경로에서는 더 이상 표시되지 않는다.) System PhotosPicker는 길이로 항목을 미리 숨기지 못하므로 사용자가 범위 밖 영상을 탭할 수 있고, Mellow는 Metadata 검사 후 거부하며 프로젝트와 Photos 원본을 변경하지 않는다. 단일 항목 / Replace 후보의 5.0초 초과 안내는 기존 `영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`이고 1.0초 미만 안내는 `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`다(ADR-042 Revision 2, 의미상 별개). 다중 선택(Select Clips / Add)에서는 ADR-042 Revision 3에 따라 길이 조건에 맞지 않는 영상만 제외하고 나머지로 계속 진행하며 항목별 반복 Alert 대신 통합 안내를 한 번 표시한다: `짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.` / `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.` / `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.`(항목 개수 표현 없음). 모두 제외되면 프로젝트를 만들거나 바꾸지 않는다. 읽을 수 없거나 지원하지 않는 영상이 섞인 경우의 안내는 아래 Normalization-required Import Presentation(ADR-042 Revision 4)을 따른다. 안내는 Select Clips / Add / Replace 세 경로에서 동일하다.

1.0–5.0초 영상은 전체 영상이 그대로 Clip이 된다.

### Long Video Range Selection — ADR-058 (2026-12-18 승인, Prototype `Mellow-Range`; 구현됨, Needs Device Test)

5.0초를 넘는 영상이 선택에 있으면 가져오기 준비 전에 전체 화면 `구간 선택`을 띄운다. 5초 이하 영상은 이 화면에 나오지 않고 그대로 가져온다.

- **위쪽 Navigation:** 왼쪽 `취소`, 가운데 `구간 선택`과 그 아래 작은 글자(긴 영상이 둘 이상이면 `긴 영상 k / n`, 하나면 `원본 m:ss.s`), 오른쪽 주황 Capsule `다음`(마지막 영상은 `완료`). 기존 Editor처럼 iOS 기본 Navigation Bar를 사용한다.
- **미리보기:** 원본 전체를 자르지 않고 9:16 안에 맞춰 보여준다(Framing 미적용). 탭하면 재생 / 일시정지.
- **아래 Panel:** 재생 Button · `0:12.0 – 0:17.0` · `선택 5.0초`; 구간 가운데를 중심으로 한 Filmstrip(초당 43 pt, 구간 밖은 어둡게, 주황 테두리와 바깥쪽 Handle, 흰 Playhead); 원본 전체 Overview(Track, 주황 구간, 흰 Knob, 아래 `0:00` · `원본 전체` · 전체 길이); 맨 아래 `‹ 이전` · `1초에서 5초까지 선택` · `건너뛰기`.
- **조작:** Filmstrip을 밀면 같은 길이로 구간이 이동하고 Handle을 끌면 길이가 1–5초 안에서 바뀐다; Overview를 누르거나 끌면 그 위치를 중심으로 구간이 옮겨진다; 끄는 동안 재생이 멈추고 움직인 경계의 Frame이 보인다; Filmstrip은 구간 가운데를 따라 움직인다(Reduce Motion에서는 즉시).
- **재생:** 구간만 원본 소리와 함께 재생하고(음악 없음) 끝에서 멈추며 다음 재생은 구간 처음부터 시작한다.
- **Filmstrip 채우기(2026-12-18):** 영상을 넘기거나 돌아와도 보이는 칸은 모두 그 영상의 Frame으로 채워진다; 선택 구간 안 칸이 먼저 나타나고, 아직 없는 칸과 실패한 칸은 어두운 빈 칸으로 보이며 다시 시도된다(빈 칸은 끝난 상태가 아니다).
- **끄는 동안의 미리보기(2026-12-18):** 끄는 동안에는 가까운 Frame을 빠르게 보이고(움직인 경계보다 구간 밖 Frame은 보이지 않음) 손을 떼면 정확한 경계 Frame으로 맞춘다; 바로 `재생`을 눌러도 정확한 구간 처음부터 재생한다.
- **여러 영상:** `다음` / `‹ 이전`은 각 영상의 초안을 유지한다. `건너뛰기`는 여러 영상을 고른 경우에만 보이며 그 영상을 가져오지 않는다(하나만 고른 경우와 `클립 교체`에는 없음). `‹ 이전`은 두 번째 긴 영상부터 보인다.
- **취소:** 선택 전체를 버리고 이전 화면으로 돌아간다(부분 추가 없음, 안내 없음). `클립 교체` 취소는 기존 Clip을 그대로 둔다.
- 확인하면 기존 Preparation Sheet(`영상을 준비하고 있어요`)로 이어진다; 긴 영상의 구간은 항상 준비(Re-encode)가 필요하다.
- **접근성:** 시작 / 끝 Handle은 각각 조절 가능한 요소(0.1초 단위), Filmstrip은 구간 이동(0.5초 단위), Overview는 구간 이동(원본 길이의 1/20, 최소 1초); 모든 Button과 Overview는 44 pt 이상의 터치 영역. 수동 VoiceOver 확인은 ADR-054에 따라 제외한다.
- **Prototype과 다른 점:** Prototype은 긴 영상이 둘 이상일 때만 `건너뛰기`를 보이지만 구현은 여러 영상을 고른 경우(5초 이하 영상이 섞인 경우 포함)에 보인다 — 긴 영상 하나와 짧은 영상을 함께 고른 사용자도 긴 영상만 빼고 계속할 수 있게 하려는 것이며 Brief의 "multi-selection" 규칙을 따른다. 위쪽 Button은 기존 Editor와 같은 iOS 기본 Navigation Bar로 그린다.

### Normalization-required Import Presentation — ADR-042 Revision 4 (2026-09-17 승인; 2026-10-06 Production 연결, iPhone 12 확인 대기)

ADR-043 Revision 1에 따라 세로 형식이 아닌 영상(preferredTransform 적용 후 `presentationHeight > presentationWidth`가 아닌 가로 / 정사각형 영상)은 V1 미지원이며 Preflight에서 제외된다. 가로와 정사각형을 구분한 안내는 없고 하나의 Non-portrait Copy만 사용한다: 다중 선택에서 세로 형식이 아닌 영상만 제외되었으면 `일부 영상이 제외되었어요` / `세로 형식이 아닌 영상은 추가할 수 없어요.`를 한 번(개수 표시 없음), 단일 후보 선택 / Replace 후보가 세로 형식이 아니면 `지원하지 않는 영상이에요` / `세로 영상을 선택해주세요.`를 표시하고 기존 Clip을 보존하며, 길이 / Invalid 복합 사유는 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`를 사용한다. 취소 / 실패는 여전히 제외 안내보다 우선한다. 일반 iPhone 세로 촬영본은 자연 크기가 가로여도 세로 영상이다. 이 안내는 2026-10-06부터 Production에서 동작한다(`f61e66b` · `a38817d`).

Phase-5-ready가 아닌 1.0–5.0초 세로 영상(4K / HDR / Dolby Vision / 30 fps 초과 / AAC가 아닌 Audio)이 Accepted Set에 하나라도 있으면 선택 / 제외 직후 확인 화면 없이 Preparation을 자동으로 시작하고 **Blocking Preparation Sheet**를 표시한다.

- Sheet Title `영상을 준비하고 있어요`, Message `잠시만 기다려주세요.`, 가시적 Progress, 다중 항목이면 현재 위치를 `2/5` 형태로 표시, Button `취소` 하나.
- Accepted Set 전체가 Phase-5-ready이면 Sheet를 표시하지 않는다.
- 완전 성공 시 Sheet를 자동으로 닫고 Project 생성 / Add / Replace를 완료하며, 사전에 제외된 항목이 있었다면 통합 제외 안내를 한 번 표시한다. 별도 성공 Alert는 없다.
- `취소`: Operation을 취소하고 임시 / 부분 생성 파일을 모두 제거하며 Project를 만들거나 바꾸지 않고(Replace의 기존 Clip 보존) 제외 성공 안내를 보이지 않은 채 사전 Operation UI로 복귀한다.
- Runtime Preparation 실패(Preflight를 통과한 뒤 실패): Alert Title `영상을 준비하지 못했어요`, Message `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.`, Primary `다시 시도`, Secondary `취소`. 부분 집합을 Commit하지 않고 파일을 정리하며 Project는 무변경이다. `다시 시도`는 같은 Accepted Set을 다시 시도하고 `취소`는 정리 후 종료한다.
- Storage 부족 Preflight(Media 생성 전): Alert Title `저장 공간이 부족해요`, Message `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.`, Action `확인`. Settings Deep Link 없음. Project / Media 무변경. — **명확화(2026-11-23, 소유자 승인 — ADR-050 OC-6 Option 2):** C0 통과 뒤 Accepted Set이 생기기 전에 Mellow의 Transfer 복사본 쓰기가 확인된 공간 부족 오류로 실패한 경우에도 같은 Title · Message · `확인`을 그대로 쓰고 Operation을 끝낸다(부분 복사본과 Workspace 정리, Project 무변경, Photos에서 다시 선택).
- 단일 항목 / Replace 후보가 Preflight에서 판별된 Unreadable / Unsupported(실제 Container가 QuickTime이 아닌 MP4 등 포함)일 때: `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.`(ADR-044 Revision 1; Replace는 기존 Clip 보존, MP4 전용 Alert 없음).
- 다중 선택에서 Preflight에서 판별된 Unreadable / Unsupported 항목(ADR-044: 실제 Container가 QuickTime이 아닌 MP4 등 포함 — MP4 전용 Alert 없음)만 제외되었을 때: `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`. Duration 사유와 복합이면 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`(Revision 3의 Duration 복합 안내와 Title이 같고 Message가 다르다). ADR-048(2026-09-30): 짝수 정렬 후 세로가 아니게 되는 거의 정사각형 세로 영상(예: 1080×1081)과 Audio 정보를 신뢰성 있게 읽을 수 없거나 모순된 영상도 이 Unreadable / Unsupported 범주의 기존 Copy를 그대로 사용하며(단일 / Replace 후보는 `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.`) 새 문구 · Audio 전용 Alert · Non-portrait Copy를 쓰지 않는다. AAC가 아닌 Audio 변환은 사용자에게 별도로 안내하지 않는다.
- 우선순위: 완료된 선택 Operation당 통합 제외 안내는 최대 1회이며 항목 개수 표현이 없다. 취소 / 실패가 발생하면 제외 성공 안내를 표시하지 않는다.
- Accessibility: Sheet / Alert / 통합 안내는 33절 기준을 따른다 — Title / Message / Button의 VoiceOver Label, Sheet 표시 · Progress 갱신 · 완료 / 실패의 Announcement, `2/5`의 읽기 가능한 Label, 44pt Touch Target, Dynamic Type, Color-only가 아닌 상태 표현, Reduce Motion 시 Progress Animation 축소.

Preparation Sheet, 취소, Retry, Storage 부족 안내, Invalid Filtering, 통합 안내는 2026-10-06부터 Production의 Select Clips · Editor Add · Editor Replace에서 동작한다(`f61e66b` · `a38817d`; iPhone 12 확인은 Phase 6 Gate에 남아 있다).

**구현된 추가 Presentation(2026-11-23 문서 대조; 근거는 ADR-050 050-C / 050-D의 승인 항목과 Production 코드):**

- Navigation: 영상 선택부터 작업 종결까지(`다시 시도` 대기 포함) Back과 다른 변경 Action을 막으며 준비 중에는 `취소`가 유일한 나가기다. `취소`를 누른 뒤 정리가 끝날 때까지 `취소`는 비활성화된다(D7b 4항).
- Retry 전 Storage 부족(CR): Title `저장 공간이 부족해요`, Message `기기의 저장 공간을 확보한 후 다시 시도해주세요.`, `다시 시도` / `취소`.
- Target 확인 불가: Title `프로젝트를 확인하지 못했어요`, Message `잠시 후 다시 시도해주세요.`, `다시 시도` / `취소`(D7b 1항).
- 보존한 영상을 더 쓸 수 없음: Title `영상을 다시 선택해주세요`, Message `선택한 영상을 더 이상 사용할 수 없어요.`, `확인`(D7b 1항).
- 정리 미확인: Title `영상을 준비하지 못했어요`, Message `프로젝트에 변경사항이 저장되지 않았어요. 영상을 다시 선택해주세요.`, `확인`, `다시 시도` 없음(D7a 5항).
- Select Clips의 그 밖의 Save 전 준비 실패: `영상을 준비하지 못했어요` / `영상을 다시 선택해주세요.` / `확인`(D8.5b).
- Select Clips 대체 대상 무효: `프로젝트를 교체하지 못했어요` / `교체하려던 프로젝트를 찾을 수 없어요.` / `확인`(D8.5b).
- 저장 결과를 확인할 수 없음: `저장 확인이 필요해요` 또는 `저장 결과를 확인하지 못했어요`를 표시한다; Editor는 모든 변경을 막고 `프로젝트 화면으로` Action만 제공한다(D8.5a / D8.5c).
- Projects 화면이 저장 Project를 읽지 못함: Headline `프로젝트를 불러오지 못했어요`, `저장된 프로젝트를 확인할 수 없어요. 다시 불러와주세요.`, Action `다시 불러오기`; `새 프로젝트 시작`은 비활성화된다(D8.5a P5 / D8.5b).
- Transfer 복사 중 확인된 공간 부족: 위 Storage 부족 Preflight와 같은 문구와 `확인`(OC-6 Option 2).

---

## 16. Imported Video Trim

5.0초를 넘는 영상의 구간은 가져올 때 15절의 `구간 선택`에서 고른다(ADR-058; ADR-042 시기에는 이 화면이 없었다). Imported Clip의 Trim은 Recorded Clip과 같은 Phase 7 Trim 화면에서 Project-owned Clip Media(5초 이하 전체 Source 또는 가져온 구간) 범위 안의 시작점과 종료점을 비파괴적으로 조절하는 역할을 한다.

Trim 결과는 `0 < trimDuration <= 5 seconds`를 만족하며 1.3초, 2.7초, 4.5초, 5.0초처럼 정수가 아니어도 되고 Camera Preset에 맞출 필요가 없다. 원본 Source 전체 범위로 확장하는 Re-trim은 존재하지 않는다.

Trim UI는 전문 Timeline Editor처럼 복잡하게 보이지 않아야 한다.

현재 선택된 구간 길이를 사용자가 쉽게 확인할 수 있어야 한다.

**2026-12-15 Phase 7 Trim B안(ADR-053, 소유자 승인 Mockup `클립 길이 조절`):** Recorded Clip과 Imported Clip은 같은 Edit Mode에서 Trim한다.

- **진입:** Timeline Dock 뒤쪽 열의 `n / N` 아래, 기존 휴지통 자리에 주황 `편집`(`square.and.pencil` + Caption, 44pt Target, Hint `선택한 클립의 길이를 조절하거나 삭제해요.`)을 둔다.
- `편집`을 누르면 재생을 멈추고 선택을 화면에 보이는 Clip으로 맞춘 뒤 그 Clip의 Edit Mode를 연다.
- **Navigation Bar:** 앞쪽 `취소`, 가운데 `클립 n / N`(VoiceOver `N개 중 n번째 클립 편집`), 뒤쪽 주황 Capsule `완료`(Near-black 글자); 뒤로 가기와 Undo / Redo는 Edit Mode 동안 없다.
- **Canvas:** 그대로 9:16 Aspect-fit이며 그 Clip 하나를 받아들여진 편집 범위로 재생한다.
- **Trim 줄:** 재생 / 일시정지(44pt, `선택 구간 재생`), `0.5초 → 3.2초`(VoiceOver `시작 0.5초, 끝 3.2초`), 뒤쪽 주황 Semibold `선택 2.7초`.
- **Filmstrip(높이 64pt):** 받아들여진 편집 범위 전체의 Frame을 왼쪽에서 오른쪽으로 보인다.
- 선택 구간은 3pt 주황 테두리와 양쪽 16pt 주황 Handle(Near-black `chevron.compact` Glyph, 44pt Touch Target)로 감싸고 바깥은 검게 60% 덮으며 흰 2pt Playhead가 재생 위치를 보인다.
- Handle은 잡은 지점에서 손가락의 이동량만큼 움직이고 그 Clip의 Frame 경계(30fps 1/30초, 24fps 1/24초)에 맞춰지며 선택 구간 안을 끌면 Scrub한다.
- Handle을 끌면 재생을 멈추고 시작 Handle은 시작 Frame, 끝 Handle은 끝 직전 Frame을 Canvas에 보인다.
- 재생은 선택 시작에서 시작해 선택 끝에서 스스로 멈추며 소리도 같은 범위만 나온다.
- VoiceOver에서 Handle은 `시작 지점` / `끝 지점` 조정 가능 요소(값 `0.5초`, Hint `위나 아래로 쓸어서 조절해요.`)이며 한 단계는 0.1초에 처음 도달하는 Frame 수다.
- **도구 줄:** `✂ 길이 조절`(주황, 선택된 도구 표시) | Hairline 구분선 | `🗑 삭제`.
- **정밀도:** 표시는 소수 첫째 자리이고 선택은 0.1초 이상(그 Clip의 Frame으로 0.1초에 처음 도달하는 길이) 5초 이하다.
- **완료:** 바뀐 것이 있으면 한 번 저장하고 Undo / Redo 한 단계(`클립 길이 조절`)가 되며 VoiceOver는 `클립 길이를 조절했어요. 실행 취소할 수 있어요.`를 말한다; 바뀐 것이 없으면 저장 없이 닫는다.
- 저장 실패(확인된 이전 상태)는 기존 `변경사항을 저장하지 못했어요` Alert를 보이고 초안을 유지하며, 저장 확인 불가는 기존 잠금 Alert로 닫힌다.
- **취소:** 초안 전체를 버린다.
- **삭제:** 초안에 변경이 없을 때만 쓸 수 있고(변경이 있으면 비활성, Hint `길이 조절을 완료하거나 취소한 뒤 삭제할 수 있어요.`) 기존 Delete와 같이 확인 없이 지우고 Undo로 되돌린다.
- **Unavailable Clip:** Edit Mode의 Canvas는 `클립을 사용할 수 없어요` / `파일을 찾을 수 없어요.`만 보이고(`클립 교체` 없음) Filmstrip · Handle · 재생 · `길이 조절` · `완료`는 비활성이며 `취소`와 `삭제`만 쓸 수 있다.
- 비활성 글자는 `EditorWorkspace.disabledText`(White 0.55)로 Dock 위에서 4.5:1 이상을 유지한다.
- Re-trim은 첫 Trim이 기록한 원래 편집 끝(Normalization Padding 제외)까지만 늘릴 수 있다.
- 2026-12-16 ADR-055: 도구 줄은 `길이 조절 | 구도 조절 | 삭제`이며 선택된 도구는 주황이다; 도구를 바꿔도 두 초안이 유지되고, `완료`는 둘을 한 번에 저장해 Undo 한 단계가 되며, 어느 초안이든 변경이 있으면 `삭제`는 비활성이다.
- `구도 조절`에서는 Filmstrip 자리에 `초기화` 줄이 오고, Canvas는 원본 전체와 Crop 사각형을 보인다(17절).
- 2026-12-16 ADR-056(B-1): 도구 줄은 `길이 조절 | 구도 조절 | 자막 | 클립 삭제`이며 각 도구는 아이콘 아래 이름을 두고 선택된 도구는 주황이다; 자막은 16a절을 따른다.

### 16a. Simple Clip Text (B-1, ADR-056)

- `자막` 도구는 Clip 하나의 자막 목록을 보인다: 재생 줄(선택 구간 재생 · Scrubber · 길이), `자막 n개`와 `+ 자막 추가`, 행마다 `Aa` 견본 · 글자 · `›` · 휴지통.
- 목록은 두 행이 보이는 높이이고 개수 제한은 없으며(스크롤), 행 삭제는 `이 클립에서 “…” 자막을 삭제할까요?` 확인 후 초안에서만 지운다.
- 자막이 없으면 `+ 자막 추가`와, 바로 앞 Clip에 자막이 있을 때만 `이전 클립 자막 복사`(스타일과 위치까지 새 자막으로 복사)를 보인다.
- 행이나 Preview의 자막을 누르면 같은 화면 안의 자막 편집으로 들어간다: 위 줄은 `취소` / `자막 추가` 또는 `자막 편집`(아래 `클립 n / N`) / `적용`이다.
- 편집 아래에는 글자 입력칸과 `글꼴 | 글자색 | 윤곽선 | 크기 | 위치` 다섯 분류가 있고, 키보드가 열리면 선택지 칸은 접힌다.
- 빈 글자로 `적용`하면 `자막을 입력해 주세요.`를 보이고 적용하지 않는다; 자막 편집의 `취소`는 그 자막만 되돌린다.
- 편집 중인 자막은 Preview에서 흰 상자와 모서리 표시로 보이며 끌어 옮길 수 있다; 끄는 동안 다른 자막의 상자와 민트 가운데 · 가장자리 Guide가 보이고 가까우면 부드럽게 붙는다.
- `위치`의 위 · 가운데 · 아래는 빠른 위치이며, 자막은 화면 밖으로 나가지 않는다.
- 자막은 Trim된 Clip 전체 동안 보이고, Crop된 9:16 결과 화면 위의 상대 위치로 저장된다.
- 바깥 `완료`는 길이 · 구도 · 자막 변경을 한 번에 저장해 Undo 한 단계가 되며(자막만이면 `클립 자막`), 자막 편집이 열려 있으면 `완료`는 비활성이다.
- 어느 초안이든 변경이 있으면 `클립 삭제`는 비활성이다; Unavailable Clip은 `자막` 도구를 쓸 수 없다.
- 전체 재생에서는 화면에 보이는 Clip의 자막이 그 Frame과 함께 바뀌며, Timeline Thumbnail과 Filmstrip에는 자막을 그리지 않는다.
- 글꼴(ADR-056 Revision 1): 기본 고딕 · 둥근 고딕 · 명조 · 손글씨 · 굵은 고딕은 각각 한글 · 라틴 · 숫자용과 일본어용 번들 글꼴 한 쌍으로 그리며, 한 자막 안에서도 글자마다 알맞은 쪽을 고른다.
- 글꼴 선택지의 견본도 같은 글꼴 규칙으로 그린다.
- 목록 행의 견본은 자막의 첫 지원 문자에 따라 `가`, `Aa`, `あ`, `12` 중 하나를 그 자막의 글꼴과 글자색으로 보이며, 행의 VoiceOver 이름은 바뀌지 않는다.
- 글꼴 선택지(ADR-056 Revision 2): 다섯 칸 모두 견본은 고정 높이 영역의 잉크 가운데에, 이름표는 그 아래 고정 높이 줄에 두어 글꼴마다 줄 높이가 달라도(Dongle 포함) 이름표가 한 줄로 맞는다.
- 불투명도(ADR-056 Revision 2): `글자색` 탭의 색 여덟 개 아래 얇은 구분선, 그 아래 한 줄에 `불투명도` · 연속 Slider(주황 활성 Track, 어두운 회색 비활성 Track, 흰 Thumb) · 주황 고정 폭 `n%`를 둔다; 새 분류 탭 · 초기화 · Preset 버튼은 없다.
- 불투명도는 자막마다 10–100 %(1 % 단위, 기본 100 %)이고 끄는 동안 Preview가 바로 바뀌며, 끄는 동안에는 자막 선택 상자와 모서리 표시를 숨겼다가 놓으면 다시 보인다.
- 옅은 자막은 윤곽선 · 채움 · 그림자 · 이모지를 하나로 합쳐 함께 옅어지며 크기 · 줄바꿈 · 위치 · Guide 맞춤 · 누를 수 있는 영역은 바뀌지 않는다; 모든 Preview와 재생에 같게 보이고 Thumbnail · Filmstrip에는 자막을 그리지 않는다.
- 빈 글자 안내가 보이는 동안에는 `글자색` 제목 줄만 숨겨 선택지 칸 높이를 지킨다.
- 글자 크기(ADR-056 Revision 4): `크기` 탭은 위 줄 `글자 크기` · 회색 축 이름 · 주황 `n%`, 그 아래 연속 Slider(주황 활성 Track, 흰 Thumb), 그 아래 누를 수 있는 기준 눈금 `작게 / 보통 / 크게 / 최대`(Slider 위치 0 / 28 / 58 / 100 %)로 이루어진다; 새 자막은 `보통`이다.
- `n%`는 Slider 위치가 아니라 결과 화면에서 자막(잉크 + 윤곽선)이 `화면 너비` 또는 `화면 높이`(그 자막이 `최대`에서 먼저 닿는 쪽)를 차지하는 비율이며, 100 %는 `최대`에서만 보인다.
- `작게` · `보통` · `크게`는 이전 세 칸과 같은 모양이고, 그 사이는 부드럽게 이어지며, `최대`는 글자 비율과 줄 구성을 유지한 채 잉크와 윤곽선 전체가 화면 너비 또는 높이에 먼저 닿을 때까지 키운다(선택 상자 · 여백 제외, 잘림 없음).
- 끄는 동안 Preview가 바로 바뀌고 선택 상자를 숨겼다가 놓으면 다시 보인다; 너비를 채운 자막은 가로 가운데에 놓이고 세로 위치는 유지되며(높이를 채우면 반대), 다시 작게 하면 원래 위치로 돌아온다.
- Landscape 자막 크기(ADR-056 Revision 3, 향후 구현용 · 현재 미구현): Landscape Project는 1920 × 1080 Canvas를 쓰고, 자막 크기는 Canvas의 짧은 변을 기준으로 하며, 최대 크기는 글자 비율을 유지한 채 윤곽선을 포함한 자막이 가로 또는 세로 경계 중 먼저 닿는 쪽에서 멈춘다; V1은 ADR-032에 따라 9:16 Portrait만 지원하므로 지금 화면과 동작은 바뀌지 않는다.

---

## 17. Imported Video Aspect Ratio

Imported Video의 원본 화면 비율과 현재 Project Orientation이 다를 수 있다.

MVP의 기본 동작은 **Fill + Crop**을 사용한다.

예를 들어 4:3 세로 영상을 9:16 프로젝트에 가져오면 9:16 Canvas를 채우도록 확대하고 필요한 영역을 Crop한다. (ADR-043 Revision 1: 16:9 가로 영상과 1:1 정사각형 영상은 V1 Photos Import에서 Preflight 제외되므로 이전의 가로 영상 예시는 적용되지 않는다.)

사용자는 영상의 위치를 Drag하여 Framing을 조정할 수 있어야 한다.

2026-12-16 ADR-055(Option C-1): Clip Edit Mode의 `구도 조절` 도구에서 원본 전체 위의 9:16 Crop 사각형을 끌어 옮기고, 네 모서리로 크기를 바꾸고, 두 손가락 Pinch로 확대 · 축소한다.

- 사각형 밖은 어둡게, 안은 밝게, 흰 테두리와 흰 L자 모서리 Handle이며 Preset · Slider · 숫자 · 비율 선택 · 회전은 없다.
- 조작 중에만 은은한 3분할 Grid와 민트 가운데 Guide(가로 · 세로 각각)가 보이며 이동에는 4pt 이내의 약한 가운데 맞춤만 있다.
- `초기화`는 가운데 Fill + Crop으로 되돌리며(Trim 초안 유지, `완료` 전까지 초안) 기본값이면 비활성이다.
- 재생하면 실제 9:16 Crop 결과만 보이고, 멈추거나 끝나면 Framing 표시로 돌아온다.
- 최소 Crop 폭은 Source Pixel 180(1080 폭 원본에서 6배)이며 Preset 기반 확대 상한은 없다.
- Pinch는 결과 영상 기준이다: 벌리면 결과가 확대되어 흰 사각형이 작아지고, 오므리면 사각형이 커진다(소유자 기기 승인, 2026-12-16).

`Fit` 또는 Background Blur와 같은 추가 Layout 방식은 MVP 필수 기능으로 두지 않는다.

---

## 18. Project Screen

Project Screen / Lightweight Editor는 현재 Vlog를 구성하는 Clip을 관리하는 공간이다.

ADR-033 이후 V1 구조는 Portrait Camera → Clip 촬영과 Photos 저장 → Projects → 영상 선택으로 Project 구성 → Editor → Export이며 Camera Recording은 Project에 속하지 않고 Projects → Editor → Export만 같은 Persisted Vlog Project 안에서 연결된다.

Camera Chrome은 두 Affordance를 분리한다(ADR-041): Upper-trailing `Projects`(§11 Projects Access)가 저장 Project 접근이고, 좌하단 Compact Content Slot(38 × 64pt)은 Direct-capture 피드백 — 현재 Session의 마지막 성공 Recording Thumbnail(`Last recording preview`) 또는 빈 Content(`Project content, empty`) — 이며 Non-navigable이다. 좌하단 Slot은 저장 Project Representative나 Editor 바로가기가 아니다. Latest Capture Review는 별도 Gate(ADR-041 §6) 전까지 구현하지 않는다.

Phase 5 STEP 14(2026-09-17, Physical Review Pending): Project Representative Thumbnail은 §11 "저장 Project 있음" Visual Contract대로 Projects 화면의 80pt Rounded-square Visual에 공급된다 — 현재 논리 순서의 첫 Healthy Clip Frame(Aspect Fill) 또는 Usable Source가 없을 때(0 Clip / All-unavailable / 생성 전 / 생성 실패) 기존 중립 `film` Placeholder. Visual은 Display-only이며 Headline / Supporting / 두 Action은 변하지 않는다. Camera Slot은 Phase 4 표현 그대로다.

Editor는 큰 Preview를 Primary Visual Focus로 두고 단순한 Ordered Clip Thumbnail Strip, 명시적인 Clip Selection, 가벼운 Clip Tools와 Add Clip / Final Output Action으로 구성한다.

Clip Thumbnail의 Single Tap은 선택이며 Text Entry를 바로 열지 않는다.

Long Press + Drag로 순서를 바꾸고 Move Earlier / Move Later와 같은 Non-drag Accessibility 대안을 제공한다.

Trim / Text / Delete는 명시적인 Clip Action이다. Add Clip은 ADR-037에 따라 System PhotosPicker를 열어 가져올 수 있는 영상을(필요하면 준비를 거쳐) 현재 Project 끝에 추가하며 Camera를 열지 않는다(Camera로 촬영한 Clip은 Photos 저장 후 같은 경로로 추가한다). 각 기능은 기존 Owning Phase에서 구현한다.

Final Output의 정확한 Label과 동작은 Export Phase에서 결정하며 Toolbar Geometry를 이 결정에서 고정하지 않는다.

사용자는 이 화면에서 현재 Vlog의 전체 구조를 빠르게 이해할 수 있어야 한다.

주요 기능은 다음과 같다.

- Clip 확인
- Clip 순서 변경
- Clip 삭제
- Clip Trim
- Clip 추가(PhotosPicker, ADR-037)
- Video Import
- 전체 Preview
- Export

전문적인 Video Timeline Interface를 그대로 복제하지 않는다.

0 Clip Project는 Editor의 클립 추가(Photos Video Import)를 시작할 수 있지만 Full Preview와 Export는 사용할 수 없음을 Error Screen이 아닌 정상적인 Project 상태로 전달한다.

0 Clip Project에는 Individual Clip Preview 대상도 없음을 정상적인 Project 상태로 전달한다.

일부 또는 모든 Clip이 Unavailable이어도 Project를 열고 Healthy Clip을 계속 관리할 수 있어야 하며 Project 전체를 자동으로 제거하지 않는다.

---

### Explicit Text Tool

선택한 Clip → 명시적인 `T` Tool → 해당 Clip의 Text 추가 / 수정 흐름을 제공하며 `T`는 Editor Tool Layout에서 발견하기 쉬워야 한다.

일반 Clip Tap은 선택만 하고 Text Entry를 열지 않는다.

Font 선택, Position, Size, Text Duration과 Animation 세부 정책은 Phase 7 구현 전 Gate에서 결정하며 복잡한 Typography / Effect Editor, Text Animation System, Keyframe, Multi-track Text Timeline과 Sticker는 추가하지 않는다.

---

## 19. Clip Representation

각 Clip은 Thumbnail을 중심으로 표현한다.

필요한 경우 Clip Duration을 함께 표시한다.

직접 촬영한 Clip과 Imported Clip을 시각적으로 지나치게 다르게 표현할 필요는 없다.

사용자에게 중요한 것은 Clip의 출처보다 Vlog에서 어떻게 사용되는지다.

Unavailable Clip은 숨기지 않고 기존 Timeline Position을 차지하며 Healthy Clip과 구분할 수 있고 Replace와 Delete Action에 접근할 수 있어야 한다.

Unavailable 상태의 정확한 Icon, Thumbnail Placeholder, Label, Color, Button Layout, Modal 또는 Sheet와 Copy는 Phase 5 Structural UX Gate에서 결정한다. — Resolved by ADR-040 (아래 STEP 13 항목).

아래 Phase 5 STEP 항목의 "Physical Review Pending" 표기는 각 STEP 구현 시점의 역사 기록이다. Phase 5는 2026-09-17 `main`(`ff42ad2`)에 병합되어 완료되었으며 이 표기는 Active Blocker가 아니다.

Phase 5 STEP 8 Editor Baseline(V4.1 Full-canvas Timeline, 승인 2026-09-15 — Simulator Visual Review + iPhone 12 테스트 기기 Physical Review): ProjectEditor는 앱의 Light / Dark Appearance와 무관하게 Editor 전용 Dark Media Workspace(Black Canvas, Dark Elevated Dock, Light Foreground)를 사용한다 — Projects는 일반 App Surface, Editor는 집중형 작업 공간이며 Global Appearance는 바꾸지 않는다. 구성은 Native Navigation(`Back` / `Project`) → Navigation과 Dock 사이의 모든 Flexible 공간을 차지하는 Full Preview Canvas(Workspace와 같은 Black, Card / 가시 경계 없음, 좌우 Inset ≈ 4pt, 상하 Gap 8pt) → Compact Bottom Timeline Dock(≈100pt, 좌우 여백 10pt, Radius 20, Bottom Safe-area 위 6pt)이다. Canvas는 Overlay 가능한 ZStack이며 이후 Project Media는 Canvas 안에 9:16 `aspectRatio(.fit)`으로 놓이고, 이후 Text / Sticker 등 Editor Control은 Canvas 위에 Overlay로 얹혀 Preview 크기를 줄이지 않는다(이번 STEP에서는 어떤 Control도 렌더링하지 않으며 Text / Sticker 기능은 존재하지 않는다). STEP 8의 Canvas는 Placeholder Shell로 희미한 `film` Glyph만 보이고 Engineering Copy가 없으며 Accessibility는 `Preview, selected clip N`이다. Dock 안의 Clip Navigation은 Leading 정렬 Ordered Timeline / Filmstrip으로 좌 → 우 논리 순서를 유지하고 짧은 Project를 중앙 정렬하지 않으며 넘치면 Horizontal Scroll한다. Dock에는 Heading이 없고 `Total 7.0s`는 Dock 우상단의 Caption2 Secondary Metadata다. Cell은 44 × 78pt 9:16(Radius 7, 간격 4pt) Aspect Fill Thumbnail이고 Duration은 Cell 우하단의 작은 불투명 Near-black Tag(`3.0s`, Caption2 Monospaced, Decorative — Accessibility Label이 Duration을 말함)로 표시한다. 선택 Clip은 Mellow Signature Orange 500 Outline 2pt + Accessibility Selected State(Checkmark / Scale / Lift / Glow 없음, Geometry 고정), 비선택은 Quiet Hairline이다. Production Timeline은 Dock의 Leading Inset(10pt)에서 바로 시작하며 Dead Add Control이나 빈 Slot을 두지 않는다. 이후 Leading `+`(Add Clip, 40pt Circle)은 ADR-037에 따라 System PhotosPicker로 Media 선택을 열어 Phase-5-ready Clip을 현재 Project 끝에 추가하며, 기능이 구현된 뒤에만 Production에 나타나고 같은 Timeline HStack 앞에 Prepend된다(DEBUG Build만 `+` Reference Visual을 Staging하며 `-uiTestProductionTimeline`이 Release 표현을 재현한다). Reorder는 같은 Timeline에서 Long Press + Horizontal Drag로 구현하며(아래 STEP 9 Reorder Interaction) Clip Identity는 Stable Clip ID, Cell Geometry는 고정이다. Thumbnail 생성 실패 Cell은 같은 크기 / Radius / 위치에 Neutral Dark Surface + `film` Symbol + Duration Tag를 유지한다(ADR-026 Unavailable Replace / Delete UX는 별도 Slice).

Phase 5 STEP 9 Reorder Interaction(V4.1 Timeline, 2026-09-16 구현 — Physical Review Pending): Short Tap은 선택만 한다(절대 Drag를 시작하지 않는다). Long Press **0.4초**(가만히 누름, 이동 허용 10pt)가 Reorder Mode를 활성화하며 이때 **가벼운 Impact Haptic 한 번**(`sensoryFeedback(.impact(weight: .light))`)이 울리고 해당 Clip이 선택되며 살짝 들린다(Scale 1.05 + 부드러운 그림자, Opacity 유지, 이웃 위에 표시; 이 Lift는 Drag 중에만 존재하고 Drop 시 정확한 44 × 78 Cell Geometry로 돌아온다 — Glow / Pulse 없음). 이어지는 Horizontal Drag에서 Clip은 손가락을 따라가고(Timeline 양 끝 밖으로는 나가지 않음) 들린 Clip의 중심이 다른 Slot의 중점을 지날 때 이웃 Clip이 부드럽게 자리를 내준다(STEP 9.1 Motion: Reflow `.spring(response: 0.28, dampingFraction: 0.86)`, Drop / Cancel Settle `.spring(response: 0.24, dampingFraction: 0.9)`, Lift Scale / Shadow만 `.spring(response: 0.2, dampingFraction: 0.9)`; Drag 위치 자체는 절대 Animate하지 않아 손가락과 1:1이며 Reduce Motion 시 Animation 없음). 별도의 삽입 Bar / Badge / 번호는 없으며 Live Preview Order 자체가 Insertion Feedback이다. Drop은 최종 순서를 한 번 Commit하고 Autosave한다(Save Button 없음, 완료 Haptic 없음); 같은 자리에 놓으면 아무것도 쓰지 않는다. (2026-10-07 개정, D8.5c: Drop한 Clip은 저장이 확인되는 동안 놓은 자리에 Settle하고 그대로 표시되며 확인된 순서로 되돌아갔다가 다시 옮겨지는 Snap-back은 없다; 이 표시는 저장 대기 동안의 표시 전용 순서이고 확인된 Project State는 `completed`에서만 바뀐다 — 20절.) Drag 중 Timeline Viewport 좌우 **32pt** Edge Band에 손가락이 머물면 Timeline이 ≈180pt/s로 점진적으로 Auto-scroll하며 Band를 벗어나거나 끝에 닿으면 멈춘다(Drag 중 수동 Scroll은 비활성). 선택은 Clip Identity를 따른다 — Drop 후에도 옮긴 Clip이 선택 상태이며 Thumbnail은 Clip과 함께 이동한다(Regeneration 없음). Cancel / Interruption / 화면 이탈 시 Committed Order로 복귀하고 저장하지 않는다. 저장 실패 시 순서를 되돌린 뒤 Native Alert `순서를 저장하지 못했어요.` / `다시 시도해주세요.` / `확인`을 보여준다(Undo 없음, 다시 Reorder). Accessibility(VoiceOver / Switch Control)는 각 Cell의 Custom Action `앞으로 이동`(N → N-1, 첫 Clip에는 없음) / `뒤로 이동`(N → N+1, 마지막 Clip에는 없음)으로 같은 Reorder / Autosave 경로를 사용하며 성공 시 `N번째 위치로 이동`을 짧게 Announce한다. (2026-11-23 문서 대조: 저장 실패 문구는 ADR-050 D8.5c로 바뀌었다 — Reorder / Delete / Undo / Redo의 저장 실패(확인된 이전 상태)는 `변경사항을 저장하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요.` / `확인`을 보여주며 `순서를 저장하지 못했어요.`는 더 이상 표시되지 않는다(`8e06ece`).)

Phase 5 STEP 11 Add Clips(V4.1 Timeline, ADR-037, 2026-09-16 구현 — Physical Review Pending): Dock Leading의 `+`(승인된 40pt Circle, 44pt Target, Accessibility Label `클립 추가`, Hint `사진 보관함에서 프로젝트에 클립을 추가합니다.`)는 이제 Production Action이며 Timeline은 그 바로 뒤(Leading Inset 10 + 40 + 8)에서 시작한다. 탭 → System PhotosPicker(Video, 다중 선택) → 전부 Phase-5-ready일 때만 현재 Project 끝에 Picker 순서로 Append, 첫 번째 새 Clip 선택, Total 증가, Undo Enabled. Batch가 진행되는 동안 `+`는 Disabled + Progress 표시이고 Reorder / Delete / Undo / Redo도 Disabled다. Cancel은 조용히 아무것도 바꾸지 않으며 Non-ready / Invalid / Storage / 실패는 Select Clips와 같은 Typed Alert 한 번(공통 `ProjectMediaValidationCopy`: 5초 초과는 `영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.` — 5초 상한은 Mellow 제품 규칙이므로 "현재는" 같은 일시적 표현을 쓰지 않는다; HDR / 해상도 / Frame-rate / Orientation은 이후 Import 준비 대상이므로 "바로 사용할 수 없어요" 표현 유지 —, `클립을 추가하지 못했어요.`)으로 끝나고 Project는 그대로다. 한 Picker Session = 한 History Entry: Undo는 새 Clip 전부를 제거하고 Add 이전 Selection을 복원하며(Media는 보존), Redo는 같은 Clip을 같은 순서로 되살리고 첫 새 Clip을 다시 선택한다(Picker 재표시 없음). VoiceOver: 성공 시 `클립 N개를 추가했어요.`, Undo / Redo Hint `클립 추가 실행 취소` / `클립 추가 다시 실행`. (2026-11-23 문서 대조: Production `+`는 2026-10-06부터 Phase 6 경로를 쓴다(`a38817d`) — 조건에 맞지 않는 영상만 제외하고 나머지를 추가하며 준비가 필요한 영상은 15절의 Preparation Sheet로 준비한 뒤 함께 추가하고 통합 제외 안내를 한 번 보여준다. "전부 Phase-5-ready일 때만" 규칙과 `이 영상은 바로 사용할 수 없어요` / `다른 영상을 선택해주세요.` 안내는 Phase 6 서비스가 없는 Test 전용 구성에만 남아 있고 Production에서는 표시되지 않는다.)

Phase 5 STEP 10 Delete + Session Undo / Redo(V4.1 Timeline, ADR-038, 2026-09-16 구현 — Physical Review Pending; 2026-12-15 Phase 7 ADR-053: Dock의 휴지통 자리는 `편집`이 되었고 Delete는 Edit Mode의 도구 줄 `삭제`로 옮겨졌다 — 동작과 Undo 의미는 같다, 16절): Delete는 ADR-034 §3의 "선택 Clip의 명시적 Action"으로, Dock 우측 열에서 `Total` 아래 Bottom-trailing에 놓인 Compact `trash` Control(44 × 44pt, Accessibility Label `클립 삭제`)이다 — Thumbnail 위에 Trash를 두지 않고 Long Press Reorder와 섞지 않으며 Drag 중 / 저장 중 / 선택 없음이면 Disabled(흐림 + `사용할 수 없음`). 확인 Dialog는 없고(DESIGN §21) Undo가 안전 장치다. 탭 즉시 해당 Clip이 Timeline에서 사라지고 이웃이 자리를 채우며 Total이 줄고 Selection은 결정적으로 이동한다 — 삭제 Clip이 선택 상태였다면 같은 위치로 들어온 다음 Clip, 없으면 이전 Clip, 없으면 선택 없음; 선택 상태가 아니었다면 Selection 유지. **Undo / Redo는 Navigation Bar 우상단의 상시 Control**(`Back  Project  Undo Redo`; `arrow.uturn.backward` / `arrow.uturn.forward`, Symbol만, Native iOS 26 Glass Group, Accessibility Label `실행 취소` / `다시 실행`, Hint는 대상 편집을 말함 — `클립 삭제 실행 취소`, `클립 순서 변경 다시 실행`)로, History가 없거나 Commit / Drag 중이면 Disabled(System Disabled Tint, 어두운 Bar 위에서도 식별 가능)이며 중앙 `Project` Title, Preview Canvas, Dock Geometry를 건드리지 않는다. Delete Snackbar / Toast는 없다. History는 시간순 LIFO(Reorder + Delete, 이후 모든 편집)이고 Editor Session-local이다 — Editor를 떠나거나 재실행하면 Project는 마지막 Autosave 상태 그대로, Undo / Redo는 Disabled. Undo는 편집 전 State(Clip 집합 + Selection)를, Redo는 편집 후 State를 되돌려 각각 한 번 Autosave한다; Undo 뒤 새 편집은 Redo를 버린다. Selection: Reorder Undo는 옮긴 Clip을 유지, Delete Undo는 삭제했던 Clip을 다시 선택, Delete Redo는 삭제 직후 Selection을 복원, 유효하지 않으면 첫 Clip. 마지막 Clip을 삭제하면 Editor는 정상 빈 상태(ADR-026 Valid Draft)로 남는다 — Dock 유지, `Total 0.0s`, Preview `no clip selected`, Trash Disabled, Undo Enabled; Project를 자동 삭제하지 않는다. 저장 실패 Alert: Delete `클립을 삭제하지 못했어요.`, Undo `실행 취소하지 못했어요.`, Redo `다시 실행하지 못했어요.`(`다시 시도해주세요.` / `확인`) — 실패한 편집은 History에 들어가지 않고 실패한 Undo / Redo는 State와 Stack을 바꾸지 않는다. VoiceOver Announce: 삭제 후 `클립을 삭제했어요. 실행 취소할 수 있어요.`, Undo / Redo 후 `클립 삭제 실행 취소했어요.` / `클립 순서 변경 다시 실행했어요.`. Timer / Undo Window / Expiry Cleanup은 없다(ADR-038로 폐기). Phase 5 STEP 12A(ADR-039): Editor를 떠나는 Back은 항상 즉시 완료되고 Pending Clip의 물리 정리는 그 뒤 비동기로 진행되며, 정리 진행 / 실패를 보여주는 UI·Alert·Snackbar는 없다. 정리가 아직 진행 중일 때 같은 Project를 다시 열면 기존 Loading 상태(`Loading project`)가 잠깐 더 유지될 뿐 새 표현은 없다. (2026-11-23 문서 대조: ADR-050 D8.5c 이후 Delete / Undo / Redo의 저장 실패는 `변경사항을 저장하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요.` / `확인`이며 `클립을 삭제하지 못했어요.`는 더 이상 표시되지 않는다; `실행 취소하지 못했어요.` / `다시 실행하지 못했어요.`는 상태 복원 자체가 실패한 경우에만 남는다. 저장 결과를 확인할 수 없거나 저장된 상태가 Editor와 다르면 Editor는 잠기고 `프로젝트 화면으로` Action 하나만 있는 Alert(`저장 확인이 필요해요` / `저장 결과를 확인하지 못했어요` / `프로젝트를 다시 확인해주세요` / `프로젝트를 찾을 수 없어요`)를 보인다. "Back은 항상 즉시 완료"는 Pending Clip 정리를 기다리지 않는다는 뜻이며, 편집 Commit이나 Import가 진행되는 동안에는 Back이 숨겨진다(`8e06ece`, D7b 4항).)

Phase 5 STEP 13 Unavailable Clip + Replace(V4.1 Timeline, ADR-040, 2026-09-16 구현 — Physical Review Pending): **Timeline Cell** — Project-owned 파일이 없는 Active Clip은 같은 44 × 78 Geometry, 같은 위치, 같은 Duration Tag, 같은 Signature Orange Selected Outline을 유지한 채 Neutral Dark Surface 위에 Secondary `video.slash` Glyph만 보인다(빨간 / Destructive 처리 없음, Cell 안 Text 없음, Geometry 확장 없음). 기존 Thumbnail 생성 실패 Cell(`film`)과는 다른 상태이며 서로 바꿔 쓰지 않는다. Accessibility Label은 `Clip N of M, X.Xs, unavailable`(Thumbnail 실패는 `…, thumbnail unavailable` 그대로), Selected Value / `앞으로 이동` / `뒤로 이동`은 그대로다. **Preview Shell** — 선택된 Clip이 Unavailable이면 기존 Full Preview Canvas(같은 Black, Card 없음) 중앙에 Secondary `video.slash`(30pt) → Headline `클립을 사용할 수 없어요`(Primary) → Subheadline `파일을 찾을 수 없어요.`(Secondary) → Capsule Button `클립 교체`(Dock Control Surface, Primary Text, 최소 44pt Target, Accessibility Hint `사진 보관함에서 이 클립을 교체합니다.`)를 세로로 보인다. Editor를 열 때 Alert / Modal은 없고 여러 Clip이 Unavailable이어도 각각 선택했을 때만 그 Shell을 본다. Healthy Clip 선택 시 Shell / Replace는 없다(Preview Accessibility Label `Preview, selected clip N`; Unavailable이면 `…, unavailable`). **Delete 관계** — Delete는 계속 Dock 우하단 Trash 하나이며 Shell에 두 번째 Delete를 두지 않는다. **Replace** — 탭 → System PhotosPicker(Video, 정확히 1개 선택) → Phase-5-ready이면 같은 자리에 새 Clip(새 Thumbnail, 자기 Duration), 새 Clip 선택, Total 갱신, Undo Enabled(Hint `클립 교체 실행 취소` / `클립 교체 다시 실행`), VoiceOver `클립을 교체했어요. 실행 취소할 수 있어요.`. 진행 중에는 Replace Button이 Progress를 보이고 `+` / Trash / Undo / Redo / Reorder가 Disabled다. Cancel은 조용히 아무것도 바꾸지 않고, Non-ready / Invalid / Storage는 Add와 같은 Typed Alert(`영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.` 등), 그 밖의 실패는 `클립을 교체하지 못했어요` / `다시 시도해주세요. 프로젝트는 그대로 있어요.` / `확인`이며 Unavailable Clip은 그대로다. Undo Replace는 Unavailable Clip과 Shell을 되돌리고 Redo는 Picker 없이 같은 새 Clip을 되돌린다. Unavailable Clip의 Reorder / Delete / Undo / Redo는 STEP 9 / 10과 동일하다. (2026-11-23 문서 대조: Production Replace는 2026-10-06부터 Phase 6 경로를 쓴다(`a38817d`) — 후보는 Preflight의 단일 후보 규칙을 따르고, 준비가 필요한 후보는 Preparation Sheet로 준비한 뒤 교체하며, 거부 안내는 15절의 단일 후보 Copy를 쓴다. "Phase-5-ready이면" 조건은 Test 전용 구성에만 남아 있다.)

Healthy Clip의 Individual Clip Preview는 사용자가 현재 이 Clip이 실제 Vlog에서 어떻게 보일지 확인하는 경험이어야 하며 Raw Source를 단순 재생하는 별도 원본 확인 경험으로 표현하지 않는다.

Individual Clip Preview는 현재 Trim, Framing / Scale / Position, applicable Transform, Project Orientation, Direct-recorded Front Clip의 Mirrored Appearance, SDR 해석과 존재하는 Audio를 반영하며 정확한 진입 방식과 Playback Control은 Phase 8 Structural UX Gate에서 결정한다.

Unavailable Clip 자체에는 Video Preview를 제공하지 않고 사용자가 Replace 또는 Delete Flow를 통해 해결할 수 있게 한다.

---

## 20. Reorder Clips

사용자는 Long Press + Drag로 Clip 순서를 변경하며 Move Earlier / Move Later와 같은 Non-drag Accessibility 대안을 사용할 수 있어야 한다.

Drag 중 현재 Clip의 위치와 삽입될 위치를 명확하게 표시한다(V4.1 구현: 들린 Clip + 이웃 Reflow가 삽입 위치를 나타내며 별도 Indicator는 없다 — 19절 STEP 9 Reorder Interaction).

순서 변경은 Drop 즉시 화면에 보이지만 확정된 Project State는 Autosave가 확인(`completed`)된 뒤에만 바뀐다(DECISIONS ADR-050 050-D D8.5c 2026-10-07 개정).

즉시 보이는 배치(Drop한 Clip이 놓은 자리에 남는 표시)와 확인된 Project State의 게시는 서로 다른 것이다: 저장이 확인되기 전에는 Drop한 순서를 표시 전용으로 유지할 뿐 Project, 선택, History를 바꾸지 않는다.

저장이 `completed`이면 같은 순서를 확정하고 움직임 없이 표시 전용 순서를 해제하며, 알려진 실패이면 마지막으로 확인된 순서로 돌아가 기존 저장 실패 Alert를 보이고, 확인 불가 · 미확정 결과나 Save 전 정지이면 기존 잠금 Alert 아래에 마지막으로 확인된 순서를 보인다.

이때 보이는 순서는 마지막으로 확인된 화면일 뿐 현재 저장소 상태의 증거가 아니다.

별도의 Save Button을 요구하지 않는다.

---

## 21. Delete Clip

개별 Clip 삭제 시 매번 Confirmation Dialog를 표시하지 않는다.

삭제는 즉시 수행하고 짧은 시간 동안 Undo Action을 제공하는 방향을 사용한다.

예시는 다음과 같다.

`Clip removed · Undo`

ADR-038(2026-09-16): Undo Action은 Snackbar가 아니라 Navigation Bar 우상단의 상시 Undo / Redo Session History(`실행 취소` / `다시 실행`)로 제공하며 위 `Clip removed · Undo` 예시는 당시 기록이다. Delete Control 배치와 Selection Fallback은 19절 STEP 10 항목을 따른다. Undo Window Duration이라는 결정 항목은 더 이상 존재하지 않는다.

Clip 삭제가 Photos Library의 원본 영상 삭제로 오해되지 않도록 한다.

Unavailable Clip의 Delete도 기존 Clip Delete / Undo 의미를 변경하지 않는다.

ADR-053(2026-12-15): Delete는 Dock의 `편집`으로 여는 Edit Mode의 도구 줄 `삭제`에 있으며 Trim 초안에 변경이 있는 동안에는 비활성이다; 확인 없이 지우고 Undo로 되돌리는 의미는 같다(16절).

2026-12-18 ADR-059: `영상 편집` Dock의 도구 줄에 `삭제`가 다시 생겼고 확인 Alert 뒤에 지운다(23b절); Edit Mode 안의 `클립 삭제`는 그대로다.

---

## 22. Delete Project

전체 Project 삭제는 Clip 삭제보다 훨씬 큰 결과를 가져오기 때문에 Confirmation을 요구한다.

Confirmation은 Project와 Mellow 내부 미디어가 삭제된다는 사실을 명확하게 설명해야 한다.

Photos Library의 원본 영상에는 영향을 주지 않는다는 점을 필요에 따라 안내한다.

Destructive Action은 시각적으로 명확하게 구분한다.

V1 구현 위치와 문구(2026-11-23, 소유자 승인 — ADR-036 Revision 1): Projects 화면 Navigation Bar Trailing의 `더 보기` Menu(`ellipsis.circle`)에 Destructive `프로젝트 삭제`를 둔다.

저장 Project가 없으면 Menu를 표시하지 않고, 화면이 Idle이 아니면 비활성화한다.

확인 Alert는 Title `프로젝트를 삭제할까요?`, Message `이 프로젝트와 Mellow에 저장된 프로젝트 영상이 삭제돼요. 사진 앱의 원본 영상은 그대로예요.`, Actions `취소` / `삭제`(Destructive)이다.

삭제가 확인되면 별도 안내 없이 화면이 기존의 저장 Project 없음 상태(Headline `아직 프로젝트가 없어요`, `기존 프로젝트 불러오기` 비활성, `더 보기` Menu 없음, `새 프로젝트 시작` 사용 가능)로 바뀌며 재실행 뒤에도 그대로다(이전 Build가 남긴 더 오래된 Project가 있어도 같다 — ADR-033 Clarification, 2026-11-24).

삭제되지 않았고 Project가 그대로임이 확인된 경우의 Alert는 Title `프로젝트를 삭제하지 못했어요`, Message `다시 시도해주세요. 프로젝트는 그대로 있어요.`, Action `확인`이다(승인 2026-11-24).

삭제 결과를 확인할 수 없는 경우에는 그 문구를 쓰지 않고 `프로젝트를 확인하지 못했어요` / `프로젝트 화면에서 다시 확인해주세요.` / `확인`을 쓴다.

---

## 23. Full Vlog Preview

사용자는 현재 Project 전체를 실제 Export 결과와 유사한 형태로 연속 재생할 수 있어야 한다.

Full Vlog Preview는 Raw Clip을 단순 연결하는 기능이 아니라 현재 Vlog 전체가 Export될 때의 effective edited result를 확인하는 경험이어야 한다.

Preview에서는 다음 요소를 반영한다.

- Clip order
- Trim
- Fill + Crop과 current Framing / Scale / Position
- applicable Transform
- Project orientation
- Direct-recorded Front Clip의 Mirrored Appearance
- SDR interpretation
- 존재하는 Clip Audio와 Audio가 없는 Imported Clip의 Silent 상태

Full Vlog Preview와 Export는 동일한 Composition Semantics를 사용하며 Clip order, Trim, Framing, Transform, Orientation, Mirroring, SDR 및 Audio의 의미가 달라지지 않아야 한다.

Clip 사이에는 MVP에서 자동 Video Transition, Audio Fade 또는 Audio Crossfade를 적용하지 않고 현재 Clip Order를 직접 이어서 사용한다.
(2026-12-21, ADR-057 Revision 3: Clip 경계에는 여전히 Audio Fade가 없고, 원본 소리는 Project 전체 끝에서만 `min(0.3초, Project 길이 ÷ 3)` 동안 한 번 Fade-out한다.)

0 Clip Project 또는 Unresolved Unavailable Clip이 있는 Project에서는 Full Vlog Preview를 제공하지 않으며 문제 Clip을 조용히 생략한 완성본처럼 재생하지 않는다.

다른 Clip이 Unavailable이어도 Healthy Clip의 개별 Preview는 계속 가능하다.

Clip Add, Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability 변경 후에는 기존 Preview가 최신 Vlog 결과처럼 남지 않으며 다음 유효 Preview는 최신 Project State를 반영한다.

정확한 Playback Controls, Scrubber, Navigation, Entry / Exit Transition, Control Placement와 Fullscreen Behavior는 Phase 8 Structural UX Gate에서 결정한다.

**2026-12-14 갱신(ADR-052):** Full Vlog Preview는 Editor Canvas에서 재생하며 Canvas와 Timeline Dock 사이의 44pt Transport 줄(재생 / 일시정지, 전체 길이 Scrubber, `현재 / 전체` 시간)로 조작한다; 별도 Preview 화면 · Transition · Fullscreen은 두지 않는다.

**2026-12-15 갱신(소유자 iPhone 12 Feedback):** Timeline 선택은 재생 위치의 Clip을 Clip 경계 시점에 바로 따라간다.
선택 강조, Dock Clip 위치와 자동 Scroll 시작은 하나의 상태 변경을 따르며 새 Clip의 첫 Frame이 화면에 나타나는 Display Refresh에 함께 바뀐다; 이 시점은 고정 Offset이 아니라 해당 UI Update가 화면에 반영될 UIKit의 예상 표시 시각(`UIUpdateInfo.estimatedPresentationTime`)을 Player Timebase로 환산한 Item Time과 Composition Frame Grid(1/30 s)로 정하고 Seek나 재생 중단을 일으키지 않는다.
자동 Scroll 명령은 선택 변경과 같은 UI Update에서 시작한다.
선택은 그 변경이 보이는 Refresh보다 한 UI Update 먼저 바뀌므로, 그 사이에 재생이 멈추면(일시정지, 편집 시작, Background 이동) 선택은 화면에 실제로 보이는 Frame의 Clip으로 돌아가고 Delete는 먼저 재생을 멈춘 뒤 그 선택을 대상으로 한다.
Thumbnail Strip은 활성 Clip을 Strip의 실제 Viewport 가운데에 오도록 자동 Scroll하고(Centered Tracking) Content 양 끝에서 멈추며 인위적인 빈 공간을 만들지 않는다.
약 다섯 Clip이 보이는 iPhone 12 Layout에서 Clip 1–3은 Strip을 앞쪽 끝에 두고 Clip 4부터 가운데에 오며 Clip 9개면 Clip 7이 마지막으로 가운데에 오고 Clip 8–9는 뒤쪽 끝에 보인다; 위치는 고정 Clip 번호가 아니라 실제 Viewport 폭과 Thumbnail 크기로 계산한다.
자동 Scroll은 활성 Clip이 바뀔 때(재생, 완료된 Scrubber 이동, Clip Tap)만 0.22초로 부드럽게 움직이고 Reduce Motion에서는 즉시 이동하며 재생 Tick마다 움직이지 않는다.
**2026-12-16 갱신(소유자 승인, Option A):** Scrubber를 손가락으로 끄는 동안에도 활성 Clip이 바뀔 때마다 그 Clip을 Animation 없이 즉시 가운데로(양 끝에서는 Clamp) 옮기며, 선택 강조 · Dock Clip 위치 · Strip 위치는 같은 UI Update에서 바뀐다.
빠르게 앞뒤로 끌 때는 중간 Scroll Animation을 쌓지 않고 마지막 목표만 따르며, 손을 뗄 때 이미 가운데인 Clip은 다시 Scroll하지 않는다; Scrubber를 잡기만 하고 Clip이 바뀌지 않으면 Strip은 움직이지 않는다.
VoiceOver 증감처럼 한 번에 끝나는 위치 변경은 손으로 끄는 중이 아니므로 기존처럼 0.22초 Animation으로 따라간다.
사용자가 Strip을 직접 Scroll하는 동안과 끝난 뒤 2초, Reorder Drag 중에는 자동 Scroll하지 않는다; 재생을 따른 선택 변경은 Seek나 재생 중단을 일으키지 않는다.
재생 / 일시정지 Button은 사용자의 재생 의도를 표시하며 Scrub이나 Seek 중에도 바뀌지 않는다; 재생 중이던 Preview는 마지막 Seek가 끝난 위치에서 한 번만 다시 재생되고 일시정지 상태였다면 일시정지로 남으며 0으로 Scrub하면 첫 Frame을 정확히 표시한다.
Dock 우측 열의 `Total` Duration Metadata(Phase 5 STEP 8 / STEP 10 기록)는 Transport 줄의 `경과 / 전체` 시간과 중복되므로 제거하고 같은 자리(Delete Control 위, Caption2 Monospaced Secondary, 우측 정렬, 최소 44pt 폭)에 선택 Clip 위치를 1부터 센 `현재 / 전체 Clip 수`(예: `6 / 9`)로 표시한다.
이 위치는 재생, Clip 선택, Scrub과 편집(Add · Delete · Replace · Reorder · Undo / Redo)에 따라 바로 갱신되며 빈 Project는 `0 / 0`이고 Accessibility Label은 `9개 중 6번째`(빈 Project는 `클립 없음`)이다.

---

## 23a. Sound — Clip Original Sound and Background Music — ADR-057 Revision 1 (2026-12-17 통합 화면 승인 · 구현, Needs Device Test)

2026-12-17 이전 판의 제안 배치(Clip Edit Mode의 `소리` 도구 + Dock의 별도 `음악` 화면)는 ADR-057 Revision 1의 통합 `소리` 화면으로 대체되었다.

2026-12-18 ADR-059: 아래 진입(Dock `소리`), Navigation Bar의 `취소` / `적용`, `현재 클립 반복` 기본 켜짐은 23b절의 `소리 편집` 단계로 대체되었다(기록으로 남김).

**진입:** Editor Dock 오른쪽 열의 `편집` 옆에 `소리`(세 Slider 기호 + `소리`, 44pt 이상, 주황) 하나만 둔다. Clip이 있고 다른 편집 · 저장이 진행 중이 아닐 때 사용할 수 있다.

**`소리` 화면 (Editor 안의 Mode, 별도 Navigation 없음)**

- Navigation Bar: 왼쪽 `취소`, 가운데 `소리`와 `클립 n / N`, 오른쪽 주황 `적용`; 뒤로 가기와 Undo / Redo는 이 화면에서 제공하지 않는다.
- Preview Canvas는 그대로이며 좌우에 46pt 원형 `이전 클립` / `다음 클립` 화살표(처음 · 끝 Clip에서는 비활성)를 둔다.
- Dock 자리에 `소리` Panel: 재생 / 일시정지, Scrubber와 `현재 / 길이`(반복 중에는 그 Clip 구간 기준), `현재 클립 반복` Toggle(켜짐 = 주황 `repeat.1`, 기본 켜짐, 저장 안 됨).
- 음량 두 줄을 한 Panel(#131314, 둥근 16)에 동시에 표시한다:
  - `원본 소리` · `클립 n` · 주황 `n%`; 스피커 버튼(44pt, 음소거 시 주황 `speaker.slash`) + Slider(주황 Track, 흰 Thumb, 0–100, 1 %). 오디오 Track이 없는 Clip은 `클립 n · 소리 없음`, 값 `—`, Control 비활성.
  - `배경음악` · `전체 영상` · 주황 `n%`; 같은 구성. 음악이 없으면 값 `—`(짧은 막대)와 Control 비활성; 글자는 보조 색으로 낮추되 대비 기준을 지킨다.
- 음악 줄(50pt): 곡 Tile, 곡 이름 또는 `음악 없음`, `곡 선택` / `곡 변경`, `›`; 번들 Asset이 없거나 읽을 수 없으면 `음악을 재생할 수 없어요`.

**음악 목록 (Sheet, 어두운 배경)**

- 제목 `배경음악`, 닫기 X(`목록 닫기`), 안내 `재생 버튼을 눌러 미리 듣고, 제목을 눌러 선택하세요.`
- `음악 없음` 줄과 10곡 줄: 왼쪽 46pt Tile은 미리 듣기 버튼(재생 ↔ 정지, `미리 듣는 중`), 가운데 제목과 길이(`m:ss`, 내림), 오른쪽 선택 Radio(주황 Check). 선택된 줄은 중립 어두운 바탕 + 얇은 주황 테두리(흰 글자 대비 유지).
- 목록을 열면 Preview 재생을 멈추고, 닫으면 재생 중이었던 경우에만 다시 재생한다; 미리 듣기는 선택 · 저장하지 않고 목록을 닫거나 앱이 Background로 가면 멈춘다; 곡 제목을 누르면 선택하고 목록을 닫는다.

**동작**

- 모든 변경은 초안이며 Preview가 즉시 들려준다(Composition 재생성 · Seek · 일시정지 없음). `적용` = 저장 한 번 · Undo 한 단계(모든 Clip 음량과 음악 설정 함께); `취소` = 전부 버림; 변경 없는 `적용`은 저장 · 기록 없이 닫는다. 저장 실패 시 화면과 초안을 유지한다.
- Slider 조작은 시작한 Clip에 묶인다(재생이 다음 Clip으로 넘어가 선택이 바뀌어도).
- 음악 처음 선택 40 %, 곡 변경 시 음량 유지, 스피커 버튼은 마지막 0 아닌 값으로 복원. (2026-12-21 소유자 결정: 처음 고를 때의 음량을 50 %로 바꾼다 — 이미 저장된 Project의 음악 음량은 다시 쓰지 않으며, 50 %의 청취 적합성은 iPhone 14 Pro 확인 대상이다.)
- 접근성: Slider가 이름(`클립 n 원본 소리`, `전체 영상 배경음악`)과 값(`n%` / `음악 없음`)을 읽고, 보조 기술 조절은 10 % 단위; 반복 Toggle은 `켬` / `끔`; 적용 · 취소 · 반복 전환은 음성 안내(Announcement). 터치 영역 44pt 이상, 한국어 · 영어, 자동 접근성 검사(대비 · 터치 영역 · 설명) 통과; 수동 VoiceOver 확인은 ADR-054에 따라 Excluded.
- Prototype 전용 데모(외부 참고 Gallery, 합성음, Sample 장면, 초기화 데모, 로컬 파일 Import)와 Toast는 넣지 않았다; Toast 문구는 접근성 Announcement로만 전달한다.

## 23b. Three-Stage Editing Workflow — ADR-059 (2026-12-18 승인 · 구현, Needs Device Test)

2026-12-18 ADR-059: Editor는 `영상 편집` → `소리 편집` → `최종 확인` 세 단계로 나뉜다(소유자 승인 Prototype `Mellow-Flow-V3`). 23a의 진입(Dock `소리`), `취소` / `적용`과 반복 기본 켜짐은 아래로 대체되었고, `소리` Panel · 음악 목록 · 접근성 규칙은 23a 그대로다.

**1단계 `영상 편집`**

- Navigation Bar: 시스템 뒤로 가기(Projects), Undo / Redo(Leading), 가운데 제목 `영상 편집`과 그 아래 `클립 n / N`(보조 색, VoiceOver는 `n개 중 m번째`), 오른쪽 주황 Capsule `다음`(Clip이 없거나 다른 편집 · 저장이 진행 중이면 비활성).
- Preview Canvas와 재생 줄(재생 · Scrubber · `현재 / 길이`)은 그대로다.
- Dock(어두운 둥근 20 표면, 높이 약 160pt): 위에 Thumbnail Strip과 오른쪽 끝 `+`(클립 추가, Strip 밖에 고정), 가는 구분선, 아래 도구 줄 `길이 · 구도 · 자막 · 순서 · 삭제`(기호 위 이름, 같은 폭, 44pt 이상). 이전의 Dock 오른쪽 열(`편집` · `소리` · 위치 표시)은 없앴다.
- `길이` · `구도` · `자막`은 건강한 Clip이 선택됐을 때 Clip Edit Mode를 그 도구로 연다(16절의 Edit Mode, 한 번의 `완료`); `순서`는 Clip이 둘 이상일 때; `삭제`는 선택한 Clip(사용할 수 없는 Clip 포함)에 대해 확인 Alert `클립을 삭제할까요?` / `이 클립을 빼고 남은 클립을 이어 붙여요. 실행 취소로 복구할 수 있어요.` / `취소` · `삭제`(Destructive) 뒤에 지운다.

**`순서` Panel**

- Navigation Bar: `취소` / 가운데 `순서 변경`과 `클립 n / N` / 주황 `완료`.
- Preview 아래 Panel: `n / N번째 위치`, 초안 순서의 작은 Thumbnail 칸(48×84, 아래 번호 배지; 옮길 Clip은 주황 테두리 · 주황 배지), `앞으로` / `뒤로`(끝에서는 비활성). 칸을 누르면 그 자리로 옮긴다; `완료` = Reorder 한 번, `취소` = 변경 없음. Long Press Drag Reorder는 Strip에서 그대로 쓸 수 있다.

**2단계 `소리 편집`**

- Navigation Bar: `‹ 이전` / 가운데 `소리 편집`과 `클립 n / N` / 주황 `다음`. 뒤로 가기와 Undo / Redo는 없다.
- 23a의 Panel 그대로이되 `현재 클립 반복`은 기본 꺼짐(전체 Project 연속 재생)이며 저장하지 않는다. 음악 없이도 `다음`으로 갈 수 있다.
- `이전` / `다음`은 방문 중 모든 변경을 한 번에 저장한다(변경이 없으면 저장 없음); 저장 실패 시 화면에 머물고 `변경사항을 저장하지 못했어요` 안내를 보인다.

**3단계 `최종 확인`**

- Navigation Bar: `‹ 이전`(`소리 편집`으로) / 가운데 `최종 확인` / 원형 크게 보기 버튼(`크게 보기` ↔ `원래 크기로`).
- 큰 Preview와 재생 줄만 두며 Clip Timeline, 도구, 선택 테두리, 정렬 Guide는 없다. 들어올 때 0초에서 시작한다.
- 아래 동작: `영상 저장`(`square.and.arrow.down`) · `공유`(`square.and.arrow.up`) Capsule은 Phase 9 전까지 비활성이며(읽을 수 있는 보조 색 글자, 테두리만) 아래에 `영상 저장과 공유는 아직 준비 중이에요.`를 표시한다.
- 2026-12-21 Phase 9(ADR-061): `영상 저장`(주황 Capsule) · `공유`가 활성화되었고 준비 중 안내는 없앴다; 누르면 미리보기가 멈추고 진행 화면(준비 → 영상 만들기 비율 · `취소` → 사진 앱에 추가) 뒤 결과 화면(`공유하기` · `완료`, 저장하지 못했으면 `다시 저장`)이 열린다.
- 크게 보기: Navigation Bar, 상태 막대, 아래 동작을 숨기고 영상과 재생 줄만 남기며 왼쪽 위 원형 버튼으로 돌아온다.

**공통**

- 단계를 바꿀 때 재생과 미리 듣기를 멈추고 Player는 하나뿐이다; 선택한 Clip은 유지되며 `최종 확인`에서 돌아오면 들어가기 전 선택을 되살린다.
- 한국어 · 영어(`Video Editing` / `Sound Editing` / `Final Review` / `Next` / `Back` / `Length · Framing · Captions · Order · Delete` / `Save Video` / `Share`), 자동 접근성 검사(대비 · 터치 영역 · 설명) 통과; 시스템 삭제 확인 Alert는 UIKit 표면이라 Screenshot 증거만 남긴다. 수동 VoiceOver는 ADR-054에 따라 제외한다.

## 24. Export

Export는 Project 작업의 명확한 Completion Action으로 제공한다.

사용자가 Export 버튼을 눌렀다고 Project가 삭제되거나 완료 상태로 강제 전환되지는 않는다.

Export는 현재 Project State를 기준으로 하나의 결과 Video를 생성하는 동작이다.

Export에는 시간이 걸릴 수 있으므로 진행 상태를 사용자에게 표시해야 한다.

0 Clip Project 또는 Unresolved Unavailable Clip이 있는 Project에서는 Export를 시작하지 않으며 사용자가 Replace 또는 Delete로 문제를 해결해야 한다.

Export Result Flow는 최소한 Exporting, Export rendered / local result ready, Saved to Photos, Photos save failed, Sharing, Share cancelled / returned와 unsaved Result의 Discard Confirmation을 의미상 구분할 수 있어야 한다.

Export Rendering이 성공한 상태는 Validation을 통과한 Local Export Artifact가 준비된 상태이며 `Saved to Photos` 상태와 동일하지 않다.

`Saved to Photos`는 실제 Photos Save가 성공한 뒤에만 표시하며 이 상태에서 Share와 Done을 제공할 수 있다.

Photos Save Failure는 Export Rendering Failure와 구분해 표시하고 Local Result, Save Retry와 Share 가능 상태를 유지해야 한다.

Share Cancel 또는 Share Sheet에서 돌아온 상태는 Export Failure가 아니며 Local Result와 Save / Share 재시도 가능 상태를 유지해야 한다.

Photos Save에 성공하지 않은 Result Flow를 Done 또는 close하려는 경우에는 silent cleanup 대신 unsaved Result임을 알리고 명시적 Discard Confirmation을 제공해야 한다.

정확한 Screen Layout, Button Hierarchy, Copy, Retry Placement와 Discard Confirmation Presentation은 Phase 9 Structural UX Gate에서 결정한다.

`Share`는 iOS Share Sheet를 사용한다.

---

## 25. Autosave

Mellow는 Project 편집 과정에서 별도의 Save Button을 요구하지 않는다.

사용자의 변경사항은 가능한 한 자동 저장한다.

다음과 같은 변화가 발생하면 Project State를 자동으로 보존한다.

- Clip 추가
- Clip 삭제
- Clip Reorder
- Trim 변경
- Imported Video 추가
- Project Metadata 변경

Autosave 과정 자체를 사용자에게 반복적으로 알리지 않는다.

---

## 26. Permissions UX

Permission은 앱 최초 실행 시 한꺼번에 모두 요청하지 않는다.

ADR-033에 따라 첫 실행 Onboarding은 Camera, Microphone, Photos Add를 각각 설명한 뒤 한 번에 하나씩 요청하며 Location은 요청하지 않는다. 이후 Photos Import 등은 실제 기능을 처음 사용하는 시점에 Contextual하게 요청한다.

사용자가 권한을 거부한 경우 Mellow가 해당 권한을 왜 필요로 하는지 짧고 명확하게 설명한다.

Settings 이동이 필요한 경우 적절한 Action을 제공한다.

Camera 또는 Photos Add Permission이 없으면 Direct Recording을 성공 Capture로 완료할 수 없으며 Settings Recovery를 제공한다. Microphone은 선택 권한이며 Denied / Restricted이면 무음으로 촬영을 계속할 수 있고 `mic.slash` 상태 Control이 `.notDetermined` → 요청, `.denied` → Settings, `.restricted` → 설명으로 동작한다.

Permission 안내는 Recording만 제한된다는 사실과 Photos Video Import는 계속 사용할 수 있다는 사실을 구분하여 전달해야 한다.

Camera 권한이 거부되었거나 제한된 경우 Camera 화면의 안내는 Title `Camera access is off`, Body `Allow camera access in Settings to record. You can still import videos from Photos in Projects.`, Action `Open Settings`이며 Upper-trailing `Projects` 진입은 그대로 사용할 수 있다(2026-11-24, 소유자 승인 문구; 이전 Body `Allow camera access in Settings to use Mellow.`를 대체).

Camera / Microphone Permission Denied가 앱 전체를 차단하거나 Import Action을 숨기는 상태가 되어서는 안 된다.

정확한 Permission Screen Layout과 Copy는 Phase 3 Structural UX Gate에서 결정한다.

**구현된 Onboarding 화면(2026-11-23 문서 대조; `HomeView` · `PermissionOnboardingModel`):** 한 화면이며 Title `Before you start`, Subtitle `A few permissions help Mellow capture and save moments.` 아래에 Camera(`Capture your moments`, `Required`), Microphone(`Add sound to your clips`, `Optional`), Photos(`Save your clips`, `Required`) Row를 순서대로 하나씩 드러낸다. 각 Row의 Trailing Control은 상태에 따라 `Allow` / `Allowed` / `Settings`(Microphone은 `Muted`) / `Unavailable`(Microphone은 `Muted`)이다. 앞 Row가 허용 또는 거부로 결정되어야 다음 Row가 나타나고, 세 권한이 모두 결정되면 `Start Mellow`가 나타나며 거부된 권한이 있어도 진행할 수 있다. 현재 Copy는 English이며 Localization은 이후 Polish다.

---

## 27. Error UX

Error Message는 기술적인 원인보다 사용자가 무엇을 해야 하는지 중심으로 작성한다.

다음과 같은 기술적인 표현은 사용자에게 노출하지 않는다.

- AVFoundation Error
- Asset Export Failed
- Session Invalid
- Permission Status Error

사용자가 이해할 수 있는 표현을 사용한다.

예시는 다음과 같다.

- `Camera access is needed to record a clip.`
- `There isn’t enough storage to save this video.`(Phase 6 Import Storage 부족 안내는 15절의 승인 Copy `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.`를 사용한다)
- `This vlog couldn’t be exported. Try again.`

Camera의 Photos 저장 실패 안내(2026-11-24, 소유자 승인): Clip을 Photos에 추가하지 못했고 Recording을 보관한 경우 Title `Couldn’t save clip`, Body `Mellow kept this clip and will try to save it to Photos the next time the app starts.`, Action `OK`다.

승인된 Korean Body는 `촬영한 영상은 Mellow에 보관했어요. 다음에 앱을 실행하면 사진 앱에 다시 저장해 볼게요.`이지만 App Target이 English만 Ship하므로 지금은 표시되지 않는다(ADR-033 Clarification의 Localization 상태).

(2026-11-24 갱신, ADR-051) App 언어가 Korean이면 Title `클립을 저장하지 못했어요`, 위 Korean Body, Action `확인`이 표시된다. Photos 권한 거부는 Korean에서 `설정에서 Mellow가 사진 보관함에 추가할 수 있도록 허용해주세요.`와 `설정 열기`다.

Photos 권한이 거부된 경우는 `Allow Mellow to add to your Photos library in Settings.`와 `Open Settings`를 그대로 쓴다.

저장 공간 부족으로 Recording을 시작하지 못하면 `Not enough storage` / `Free up space on your iPhone to record.` / `OK`를 표시한다(Available Capacity 200 MiB 미만 — ADR-024 Clarification).
- `Recording was interrupted.`

정확한 최종 Copy는 Localization 단계에서 결정한다.

---

## 28. Motion

Motion은 Mellow의 차분한 분위기를 강화하는 방향으로 사용한다.

Animation 자체가 사용자의 관심을 빼앗아서는 안 된다.

Motion은 다음 역할을 위해 사용할 수 있다.

- State transition
- Clip insertion
- Clip reorder
- Delete Undo
- Export completion
- Recording feedback

과도한 Bounce, Spring, Zoom Effect 사용을 피한다.

---

## 29. Haptics

MVP Recording Haptic의 사용 여부와 의미는 다음과 같이 확정한다.

| Recording Event | Haptic Policy |
| --- | --- |
| Recording Start | Haptic 없음 |
| Successful Manual Stop | 완료 시 subtle completion haptic |
| Successful selected-maximum Auto-stop | 완료 시 subtle completion haptic |
| Recording Error / Interruption | 별도 Pending |

Manual Stop과 Auto-stop의 Haptic은 모두 "이 Clip의 Recording이 종료되었다."라는 동일한 의미를 갖는다.

Record Button Tap이나 Recording Start 성공에는 Haptic을 제공하지 않으며 종료 직전 예고를 위해 Completion Haptic을 앞당기지 않는다.

Haptic은 보조 Feedback이며 유일한 Recording State Indicator가 아니다.

기존 Visual Recording State, Circular Progress와 Completion State는 그대로 유지하며 Haptic을 사용할 수 없거나 사용자가 인지하지 못해도 Recording 상태를 이해할 수 있어야 한다.

Recording Error / Interruption에는 Camera / App Interruption, Permission Issue, Recording Failure와 Media Write Failure가 포함되며 이 경우의 Haptic은 이번 정책에서 확정하지 않는다.

정확한 Haptic API, Style, Intensity, Sharpness, Pattern, Duration과 Generator 구현은 특정 기술로 확정하지 않고 Phase 4의 Native iOS 구현 및 실제 iPhone 12 Tuning 대상으로 남긴다.

Phase 12에서는 승인된 의미를 유지하는 Subtlety, Consistency, Perceived Quality와 Accessibility Regression만 다듬으며 Start Haptic 추가 등 정책 변경은 Exception and Replanning Protocol에 따른 사용자 승인이 필요하다.

다음 Recording 외 사용 지점은 기존 검토 후보로 유지하며 이번 정책으로 사용 여부를 확정하지 않는다.

- Clip reorder placement
- Export completion

모든 Button Tap에 Haptic을 사용하지 않는다.

Haptic은 실제 iPhone 테스트를 통해 승인된 의미 안에서 강도와 체감 품질을 조정한다.

---

## 30. Color Direction

ADR-028에 따라 Cream 기반 Background를 제거하고 Native iOS Light / Dark Appearance를 자동으로 따른다.

systemBackground, label, secondaryLabel, secondarySystemBackground와 separator 등 Semantic Color를 우선한다.

Launch, Recent Projects와 Camera Placeholder의 전체 Page / Safe-area Background는 Light에서 Pure White, Dark에서 Pure Black으로 보여야 하며 Cream, Grouped Background나 Material로 Page를 착색하지 않는다.

Card만 Neutral Adaptive Secondary Surface를 사용할 수 있으며 Primary Label의 Contrast를 검증한다.

### Mellow Signature Colors

Recording Progress Ring Visual 탐색에서 승인된 Warm Peach / Orange 계열을 Feature 전용 색상 아이디어에서 공유 **Mellow Signature Palette**로 승격한다. Swift Token은 `MellowDesignSystem.signature*`이며 Raw Hex를 View에 흩뿌리지 않는다.

#### Foundation Palette

| Token | Hex | Intended role |
| --- | --- | --- |
| Peach 50 | #FFD7C7 | soft tint / subtle supporting accent |
| Peach 100 | #FFB89C | light warm accent |
| Peach 300 | #FF8A65 | signature Peach / gradient start |
| Orange 400 | #FF7A45 | primary warm accent / gradient midpoint |
| Orange 500 | #FF5E3A | strong Orange / gradient end |

이 단계에서 추가 Shade를 발명하지 않는다.

#### Signature Gradient

`Peach 300 → Orange 400 → Orange 500` = `#FF8A65 → #FF7A45 → #FF5E3A` (`MellowDesignSystem.signatureGradient`). 사각형 Primary Action에는 단순 Horizontal 진행을 사용하고, 특정 Component가 다른 Geometry를 요구할 때만 예외로 한다(Recording Ring은 Angular).

의미: 따뜻하고 친근하며 현대적이고, 순간을 만들고 담는 행위와 연결되며, 순수 Red보다 경고감이 적다. **Positive Creation / Capture / Primary-action Energy**를 뜻하며 Mellow Brand Accent로 **선택적으로** 사용한다.

#### Usage

- Recording: Recording Progress Ring은 이 Signature 계열에 속한다(Ring은 Peach 50 → Orange 500 다섯 Stop Angular).
- Projects: `새 프로젝트 시작` Primary CTA는 Signature Gradient를 사용한다.
- 이후 명시적으로 승인된 Creation / Start Action에만 확장한다.
- Secondary Action(`기존 프로젝트 불러오기` 등)은 Neutral을 유지한다.
- Destructive(예: 대체 확인의 `새 프로젝트 만들기`)는 System Destructive / Red Semantics를 유지하며 Mellow Orange를 쓰지 않는다: Mellow Orange = 생성 / 긍정 Primary, System Red = 파괴적 결과.
- Error / Warning / Disabled / 모든 Selectable Element에 Signature Color를 쓰지 않는다. Brand Color 과용을 피한다.

#### Accessibility

- Foreground는 Contrast에 따라 고른다. 승인된 Palette는 여러 Stop에서 White Text의 일반 Text Contrast가 부족하므로 Signature Gradient 위에는 기본적으로 White / Light Text를 두지 않고 Near-black Semantic Dark Foreground(`MellowDesignSystem.signatureForeground`, #1C1C1E)를 사용한다.
- Brand Color가 가독성을 덮어쓰지 않는다. Audit을 통과시키기 위해 Palette 값을 바꾸지 않는다 — Palette는 Canonical이고 Foreground가 적응한다.
- Light / Dark에서 같은 Gradient를 사용한다(Dark에서 반전 / White 대체 없음). 주변 System Surface만 Appearance에 적응한다.
- Color만으로 상태를 전달하지 않는다.

---

## 31. Typography

Typography는 영상보다 시각적으로 강하지 않아야 한다.

기본적으로 iOS에서 자연스럽게 느껴지는 Typography System을 우선한다.

많은 Font Weight와 Font Size를 사용하지 않는다.

Primary, Secondary, Metadata 정도의 명확한 Hierarchy를 유지한다.

정확한 Typeface와 Size는 디자인 테스트 후 결정한다.

### 31.1 Width-adaptive Typography — ADR-063 (2026-12-22 승인, Option C)

App UI 글자는 기기 모델이 아니라 창의 사용 가능 폭으로 Compact(400pt 미만) · Standard(400–419pt) · Wide(420pt 이상)를 나눈다.

Compact는 지금까지 승인된 Semantic Text Style 그대로이고, Standard와 Wide에서만 주요 화면 제목 · 구역 제목 · 편집 단계 제목 · 주요 동작 Button · 편집 도구 이름이 1–2pt 커진다.

본문 · 보조 설명 · 각주 · 작은 Metadata는 모든 폭에서 같은 크기다.

모든 크기는 Dynamic Type을 따라 한 번만 확대되며, 영상 자막의 글꼴 · 크기 · 위치와 Export 결과는 바뀌지 않는다.

사용자의 시스템 글자 크기가 접근성 크기(AX1–AX5)이면 폭에 따른 추가 확대를 하지 않고 모든 폭에서 Compact 크기를 쓴다(D1-B); 기본 Dynamic Type 확대와 기존 상한은 그대로다.

같은 접근성 크기에서는 몇몇 부품이 접근성 배치로 바뀐다(ADR-063 A1–A7): 권한 행은 상태를 아래 줄로 내리고, Projects 시작 Button은 최대 360pt까지 넓어지며, 자막 글꼴은 3 + 2로 놓이고, 편집 제목 · 도구 이름은 넘칠 때만 조금 줄며, Export 결과 Sheet는 전체 높이로 열리고, 구간 선택의 안내는 별도 줄로 간다; 기본 글자 크기의 배치는 그대로다.

공식 최적화 최소 폭은 390pt(iPhone 12)이며 iPhone mini와 SE는 별도 최적화 범위가 아니다; 더 좁은 화면은 Compact 배치로 표시된다.

크기 표와 적용 Component는 ADR-063을 따른다.

---

## 32. Shape Language

Mellow의 UI는 부드러운 Rounded Geometry를 기본 방향으로 사용한다.

Button, Card, Thumbnail Container 등에 과도하게 다른 Corner Radius를 사용하지 않는다.

Camera Recording Control은 기능적 가독성을 우선한다.

---

## 33. Accessibility

Mellow는 초기 구현부터 Accessibility를 고려한다.

### Required Direction

- 충분한 Touch Target
- VoiceOver Label
- Dynamic Type 고려
- Color만으로 상태를 전달하지 않음
- 충분한 Contrast
- Reduce Motion 대응 검토

Camera와 Video Preview 위의 Control도 접근 가능한 Label을 가져야 한다.

이 기준은 Phase 12에서 처음 적용하지 않으며 각 관련 UI Phase의 Implementation, Acceptance Criteria와 Exit Criteria에 처음부터 연결한다.

최소한 Phase 2의 Home / Recent, Phase 3 / 4의 Camera / Recording, Phase 5의 Clip Management, Phase 6의 Normalization-required Import Presentation, Phase 7의 Trim / Framing, Phase 8의 Preview와 Phase 9의 Export에서 해당 화면에 적용 가능한 위 기준을 구현하고 검증한다.

각 Phase는 Touch Target, VoiceOver Label과 Control 식별, Dynamic Type에서의 핵심 Flow, Color만으로 상태를 전달하지 않는지와 Contrast를 확인하고 해당 Motion이 있다면 Reduce Motion 대응을 검토·검증한다.

화면별 검증 결과와 적용 범위 또는 미해결 사항을 남기며 필요한 접근성 검증을 Phase 12로 미룬 채 해당 Phase를 완료 처리하지 않는다.

Phase 12에서는 이미 적용된 Accessibility의 화면 간 일관성, Regression과 Edge Case를 종합 검증하고 Hardening한다.

이 적용 시점 원칙은 새로운 수치 기준이나 별도의 Accessibility 기능을 확정하지 않는다.

---

## 34. Safe Areas

UI Control은 iPhone의 Dynamic Island, Notch, Home Indicator와 충돌하지 않아야 한다.

Camera Preview가 Full Screen일 경우에도 Interactive Control은 Safe Area를 고려한다.

Landscape Mode에서도 Control이 안전하게 배치되어야 한다.

---

## 35. Portrait and Landscape UI

Mellow는 Project Orientation에 따라 실제 Camera와 Editing UI도 적절하게 대응해야 한다.

9:16 Project에서는 Portrait 중심의 Layout을 제공한다.

16:9 Project에서는 Landscape 상태에서도 Camera Control과 Editing Control이 자연스럽게 사용할 수 있어야 한다.

Landscape 지원을 단순히 Portrait UI를 회전한 형태로 처리하지 않는다.

실제 iPhone 크기와 Safe Area를 기준으로 별도 Layout 검증을 수행한다.

---

## 36. Confirmed Design Decisions

현재 확정된 Design 및 UX 결정은 다음과 같다.

- 기존 프로젝트에 접근하는 화면의 명칭은 `프로젝트`를 사용한다(ADR-035 / ADR-036; `Recent Projects`는 Post-V1 Multi-project Browser의 명칭이다).
- 사용자에게 `Draft`라는 내부 개념을 주요 UI 용어로 노출하지 않는다.
- New Vlog 생성 시 프로젝트 이름 입력 단계를 두지 않는다.
- Launch는 형식 선택 없이 Portrait Camera로 진입하며 Launch만으로 Project를 저장하지 않는다(ADR-032).
- 프로젝트 화면 비율은 생성 이후 자동 변경하지 않는다.
- 기기 방향이 Project Orientation과 다르면 조용한 회전 안내를 표시한다.
- Camera Preview는 촬영 화면의 가장 중요한 시각 요소다.
- 하나의 Clip은 최대 5초까지 자유롭게 촬영한다.
- 사용자는 선택한 최대 Duration 이전 언제든 녹화를 종료할 수 있다.
- 선택한 최대 Duration에 도달하면 자동으로 녹화를 종료한다.
- Recording Progress는 Record Button 주변의 Progress Ring 방향을 우선한다.
- 큰 Countdown 숫자는 사용하지 않는다.
- Recording Start에는 Haptic을 사용하지 않는다.
- Successful Manual Stop과 Successful selected-maximum Auto-stop 완료 시 동일한 Recording 종료 의미의 subtle completion haptic을 제공한다.
- Haptic은 기존 Visual Recording State / Circular Progress / Completion State를 보조하며 종료 직전 예고 신호로 사용하지 않는다.
- Front / Rear Camera Switch는 녹화하지 않는 상태에서만 가능하다.
- 녹화 중 Camera Switch는 허용하지 않는다.
- Rear Camera는 기본 1× Wide를 사용하며 Preview와 Recording 중 1× 이상 Continuous Zoom을 지원한다.
- Rear Zoom은 같은 Recording과 Timer를 유지하며 0.5× Ultra Wide / Telephoto / Lens Selector 및 Front Camera Zoom은 MVP에서 제공하지 않는다.
- Front Preview와 Direct-recorded Front Clip의 Preview / Editing / Export는 동일한 Mirrored Appearance를 유지하며 Mirror Toggle은 제공하지 않는다.
- Camera 또는 Photos Add Permission이 없으면 Direct Recording을 시작하지 않고 Microphone이 없으면 무음으로 기록하며(ADR-033) Photos Import는 계속 사용할 수 있다.
- Project Orientation mismatch, Face Up / Down / Unknown / Unstable 상태에서는 새 Recording을 시작하지 않고 quiet Rotate Device Guidance를 제공한다. (ADR-033 Amendment 3, 2026-12-21: Face Up / Face Down은 이번 Camera 방문에서 확정된 방향이 없는 거의 수평 자세(θ > 80°에서 진입, 75° 이하에서 해제)만 뜻한다. 앞뒤 기울기 자체는 새 Recording 시작을 막지 않으며, 확정된 Portrait는 거의 수평까지 숙이거나 올려도 유지된다.)
- Mid-record Rotation은 현재 Recording을 자동 Stop / Restart하거나 Project Orientation을 변경하지 않으며 다음 Recording 전에 Orientation을 다시 확인한다.
- Photos에서 가져온 영상은 1.0초 미만이면 거부하고(ADR-042) `1.0s <= duration <= 5.0s`(양 끝 포함)이면 전체를, 5.0초 초과이면 `구간 선택`에서 고른 1.0–5.0초 구간을 가져온다(ADR-058).
- Imported Clip의 Trim은 Project-owned Clip Media 범위 안에서만 가능하다.
- Project Orientation과 다른 Imported Video는 기본적으로 Fill + Crop 처리한다.
- 사용자가 Imported Video의 Framing을 조절할 수 있어야 한다.
- Clip 삭제는 확인 없이 즉시 적용하고 Editor의 상시 Undo / Redo로 되돌린다(ADR-038).
- Project 삭제는 Confirmation을 요구한다.
- Project Rename은 MVP에서 제공하지 않는다.
- Clip Duplicate는 MVP에서 제공하지 않는다.
- Clip Split은 MVP에서 제공하지 않는다.
- Export 이후 Draft를 자동 삭제하지 않는다.
- 0 Clip Project는 정상적인 Draft이며 Projects 화면의 `기존 프로젝트 불러오기`로 다시 열 수 있고 Import(Editor의 클립 추가)를 허용하지만 Full Preview와 Export는 비활성화한다.
- Unavailable Clip은 기존 Timeline Position에 유지하고 Replace 또는 Delete Action에 접근할 수 있어야 하며 자동 삭제, 자동 대체 또는 조용한 Preview / Export 생략을 하지 않는다.
- Individual Clip Preview는 Healthy Clip의 current effective edited result를 제공하고 다른 Clip의 Unavailable 상태 때문에 차단하지 않으며 Unavailable Clip 자체에는 Video Preview를 제공하지 않는다.
- Full Vlog Preview와 Export는 current Clip Order, Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, SDR 및 Audio Inclusion의 동일한 Composition Semantics를 사용하고 MVP에서 자동 Video / Audio Transition을 삽입하지 않는다.
- Composition에 영향을 주는 Clip Add, Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability 변경 후 다음 유효 Preview는 최신 Project State를 사용한다.
- Project-level Corruption은 다른 Draft에서 격리된 안전한 Failure Presentation을 제공해야 하며 정확한 UI와 Copy는 별도 UX Gate에서 결정한다.
- Export Rendering Success와 Photos Save Success를 구분하여 표시하며 `Saved to Photos`는 실제 Photos Save가 성공한 뒤에만 사용한다.
- Photos Save Failure는 Render Failure로 표시하지 않고 같은 Local Result의 Save Retry와 Share를 제공하며 Share Cancel은 Result를 유지한다.
- Photos Save에 성공하지 않은 Result Flow 종료는 명시적 Discard Confirmation을 요구하고 Export 이후 Draft를 자동 삭제하지 않는다.
- UI는 Content-first 원칙을 따른다.
- Brand Screen에서는 따뜻한 Mellow 스타일을 사용하고 Camera 및 Video Screen에서는 콘텐츠 가독성을 우선한다.

---

## 37. Open Design Decisions

### Decision Timing and Classification

아래 Pending 선택지는 그대로 유지하며 실제 선택은 사용자 승인으로 확정한다.

**Structural / Implementation-blocking Decision**은 핵심 Layout, Control Placement와 정보 Hierarchy, 주요 Interaction / Gesture, 화면 간 Navigation처럼 구현 구조에 영향을 주는 선택이다.

해당 UI를 구현한 뒤 구조를 선택하지 않으며 이를 필요로 하는 가장 이른 Phase의 구현 시작 전에 결정해야 한다.

**Polish / Non-blocking Decision**은 이미 승인된 구조를 유지하는 Spacing, Visual Balance, Corner Radius, 비구조적인 Typography, Visual Hierarchy 미세 조정과 Subtle Motion / Animation Refinement다.

이러한 Refinement는 Phase 12까지 조정할 수 있지만 기능, Layout 구조 또는 기존 Accessibility 기준 충족에 영향을 주면 Structural Decision으로 분류하여 해당 Phase 이전에 해결한다.

| Owning Phase 이전 Gate | Structural Pending 범위 | Phase 12까지 가능한 비구조적 Refinement |
| --- | --- | --- |
| Phase 2 — Home / Recent / New Vlog | Resolved by ADR-028: Adaptive Thumbnail Grid, 최소 Item 정보, Format-first Launch, 전용 Orientation 화면, Item Menu → System Alert, 동일 Item의 0 clips 표현 | 승인된 Layout의 Spacing, 시각적 균형, 기존 Placeholder의 Visual Tuning |
| Phase 3 — Camera Foundation | Resolved 2026-09-13: Full-bleed Camera Preview, UI-only 1–5s Selector / 기본 3s, Flip / Compact Content, 조용한 Mismatch, Camera-only Permission 안내와 Rear 1.0×–2.0× Pinch / Transient Indicator. ADR-032로 Portrait-only V1, Splash 진입과 Camera Chrome Projects Access가 추가되고 Landscape Camera Layout / Control Rail은 V1 범위에서 제외 | Control의 비구조적인 시각 조정과 Portrait Visual Polish |
| Phase 4 — Recording | 확정된 Circular Progress Ring 안에서의 Layout-level 표현, 현재 녹화 시간 표시의 구체적인 배치와 저장 완료 Feedback의 비 Haptic Presentation 구조 | 승인된 Recording 구조의 Visual / Motion Refinement |
| Phase 5 — Clip Management | Resolved by ADR-034 / ADR-035 / ADR-036: Projects 전용 Pushed 화면(ADR-035, Bottom Sheet 아님)에 항상 두 중앙 Action `Start New Project` / `Load Existing Project`(ADR-036, List / Card 없음)와 대체 확인, Ordered Thumbnail Strip(Thumbnail + Compact Duration, Color-only 아닌 Selected State), Long Press + Drag / Move Earlier·Later Reorder, 선택 Clip Delete + Bottom `Clip deleted` + `Undo` Snackbar(ADR-038로 Navigation Bar 상시 Undo / Redo History로 대체), 조용한 Project Duration과 명시적 `Add Clips`, Unavailable Clip Placeholder + 명시적 Replace / Delete, Large Preview Shell(실제 Playback은 Phase 8), Camera Content Slot의 저장 Project Representative Thumbnail 승격(ADR-041로 폐기 — Slot은 Direct-capture 피드백, Representative는 Projects 화면) | 승인된 Delete / Undo Surface와 Clip 표현의 Visual Tuning, Localization Copy, Undo Window |
| Phase 6 — Normalization-required Import | Resolved by ADR-042 Revision 2–4: 1.0초 미만 개별 안내(Rev 2), 다중 선택 Duration Filtering / 통합 안내(Rev 3), 자동 진입 + Blocking Preparation Sheet `영상을 준비하고 있어요` / `잠시만 기다려주세요.` / `2/5` / `취소`, 취소 Cleanup, Runtime 실패 `영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` / `다시 시도` / `취소`, Storage 부족 `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`, Preflight Invalid 제외 `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`, 복합 제외 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`, 안내 우선순위(Rev 4). Segment Selection Gate는 제거됨 | 승인된 Import Presentation의 비구조적 Visual Tuning(Progress 형태, Spacing, Motion Refinement) |
| Phase 7 — Trim / Framing / Text | 명시적 T Tool의 세부 UX와 Text 정책, Trim / Crop 화면 구성, Primary Trim Interaction, Thumbnail Filmstrip / Scrubbing 구조와 Time Precision 표현, Drag / Position Framing 세부 구조, Pinch 포함 여부, Crop Reset 필요 여부, Portrait / Landscape Editing Control 배치 (Trim은 ADR-053, Framing · Pinch · Crop Reset · Portrait Control 배치는 ADR-055로 해결; Text 정책과 Landscape 배치는 Pending) | 승인된 구조의 Trim Handle Visual과 Spacing Refinement |
| Phase 8 — Full Vlog Preview | Playback Control Structure / Hierarchy, Preview 진입·종료와 Project 화면 복귀 Navigation, Scrubber와 Empty / Unavailable Project Preview Block의 상태 표현이 해당 UI 구현에 영향을 주는 부분 | 승인된 Control의 Visual Hierarchy 미세 조정 |
| Phase 9 — Export | Export Action 배치, Exporting / local result ready / Saved to Photos / Photos save failed / Sharing / Share cancelled or returned Result State Presentation, Save Retry Placement, Share / Done 배치와 unsaved Discard Confirmation, Storage Preflight와 Render Failure 및 Empty / Unavailable Project Export Block의 상태 표현이 UI 구조에 영향을 주는 부분 | 승인된 Export UI의 Visual Balance와 Spacing Refinement |

Phase 3은 Camera Shell과 현재 Phase의 Control 구조만 구현하며 이후 Phase의 Recording / Import 기능을 미리 구현하지 않는다.

Phase 4 전용 표현이 Phase 3 Layout 구조에 이미 영향을 준다면 필요한 공통 구조 결정만 Phase 3 이전에 해결한다.

ADR-042 당시 Phase 6은 구간 선택을 구현하지 않았고 ADR-058(2026-12-18)이 `구간 선택`을 추가했으며 Trim / Framing Interaction 구조 전체는 Phase 7 구현 전에 결정한다. Phase 6의 Normalization-required Import Presentation 구조는 Phase 6 구현 전에 결정한다.

이미 확정된 New Vlog의 Primary Action 역할, Project Orientation 고정, Front / Rear Camera, 최대 5초 Recording과 Circular Progress Ring, Drag Framing / Reorder, Share / Done 및 Draft 유지 동작은 다시 Open으로 만들지 않는다.

Rear 1× Wide와 1× 이상 Continuous Zoom, 0.5× / Telephoto / Lens Selector 및 Front Zoom 제외, Front Mirrored Preview / Result Parity와 Permission / Orientation 동작은 ADR-023을 따르며 다시 Open으로 만들지 않는다.

Rear Zoom 구조는 1.0×–2.0× Pinch와 Gesture 중 Transient Numeric Indicator로 승인되었으며 Persistent Button / Slider는 제공하지 않는다.

Clip Delete / Undo Presentation은 ADR-038에 따라 Editor Session Undo / Redo History(시간순 LIFO, Session-local, Process 종료 후 미유지, 동일 Clip Identity / Media 복원)를 따르며 "가장 최근 삭제 한 건" 제한과 Snackbar는 폐기되었다.

Trim / Framing 구조는 ADR-022의 Working Media Crop bake-in 금지와 Metadata 기반 Framing 계약을 유지한다.

ADR-013의 Shared Preview / Export Composition 실행 계약과 ADR-025로 확정된 Export Result Lifecycle은 이 표에서 다시 결정하지 않으며 Background Export, 재Export가 필요한 경우의 Retry 세부 정책과 Exact Result UI는 해당 UI 구현 전에 해결해야 한다는 시점만 정의한다.

Recording Start에는 Haptic 없음, Successful Manual Stop / selected-maximum Auto-stop에는 subtle completion haptic이라는 승인 정책은 29절을 따르며 이 Structural UX 분류로 다시 Open으로 만들지 않는다.

Error / Interruption Haptic은 별도 Pending이며 정확한 구현과 Completion 의미 안의 Tuning은 미확정 구현 세부사항으로 유지한다.

ADR-026의 Empty Project, Unavailable Clip, Preview / Export Eligibility와 Project-level Corruption 격리 동작은 확정되어 있으며 이 표에서 다시 Open으로 만들지 않는다.

Phase 2 Empty Project의 동일 Item / Neutral Placeholder 구조는 ADR-028로 확정하며 비구조적 Visual Tuning, Corrupted Project의 Exact Visual, Replace UI와 Thumbnail Crop / Frame Presentation은 각 Owning Gate에서 결정한다.

Accepted Representative Source와 Derived-data 책임은 다시 Open으로 만들지 않는다.

Phase 12는 핵심 UX 구조를 처음 선택하거나 대규모 Structural Redesign을 수행하는 Phase가 아니며 구조 변경이 필요하면 `ROADMAP.md`의 Exception and Replanning Protocol을 따른다.

### Home

- Recent Adaptive Thumbnail Grid와 최소 Item 정보 — Resolved by ADR-028.
- Launch Orientation Chooser와 기존 Project 진입 Action — Resolved by ADR-028; Orientation Chooser는 ADR-032로 V1에서 제거되고 Projects 진입은 Camera Chrome으로 이동한다.
- 0 Clip Project의 동일 Item / Neutral Placeholder 구조 — Resolved by ADR-028; 비구조적 Visual Tuning은 유지.

### Orientation

- 9:16 / 16:9 선택 화면의 정확한 Visual Style — Post-V1(ADR-032: V1에는 선택 화면이 없다)
- Orientation mismatch 안내의 정확한 Icon / Wording / Banner / Toast / Overlay 형태, Animation과 위치 — 구현됨: 화면 중앙의 작은 Capsule `Rotate your iPhone`
- 정확한 Orientation Detection API / Threshold / Debounce는 구현 세부사항으로 유지

### Camera

- Record Button 정확한 Size
- Recording Timer 표시 여부 — Resolved by ADR-033: 표시하지 않음(Progress Ring만)
- Camera Switch 위치
- Import 버튼 위치 — Resolved: Root Camera에 두지 않음(ADR-033 / ADR-041)
- Clips 진입 방식 — Resolved: Root Camera에 두지 않음(ADR-033 / ADR-041)
- Camera UI Overlay 배치
- Rear Zoom의 최종 Gesture / Interaction, Zoom Factor Indicator와 Visual Feedback
- Rear Zoom의 Maximum Product Quality Limit과 Interaction Sensitivity
- Camera / Microphone Permission 안내의 정확한 Layout과 Copy — 구현됨: 6.1절의 2026-11-23 기록

### Recording

- 선택한 최대 Duration의 종료 전 어느 시점부터 Visual 종료 Feedback을 강화할지
- 승인된 Completion 의미 안의 정확한 Haptic 구현과 Timing Tuning
- Recording Error / Interruption Haptic 정책
- 자동 종료 시 Animation
- Clip 저장 완료 Feedback — 구현됨: 좌하단 Slot의 Thumbnail 갱신과 Completion Haptic(Toast 없음)

### Imported Video

- Trim과 Crop을 하나의 화면에서 처리할지 — Resolved by ADR-055: 같은 Clip Edit Mode 한 화면, 도구 줄로 전환
- 두 단계로 분리할지 — Resolved by ADR-055: 분리하지 않음
- Crop 시 Pinch to Zoom을 MVP에 포함할지 — Resolved by ADR-055: 포함(연속, Preset 없음)
- Crop Reset 기능 필요 여부 — Resolved by ADR-055: `초기화` 하나

### Project

- ADR-030의 Ordered Thumbnail Strip 안에서의 세부 Layout — Resolved(19절 STEP 8 / 9 / 11 구현)
- ADR-030의 Long Press + Drag 및 Non-drag Accessibility 대안의 세부 표현 — Resolved(19절 STEP 8 / 9 / 11 구현)
- Project 전체 Duration 표시 위치 — Resolved(19절 STEP 8 / 9 / 11 구현)
- Add Clip Action의 위치 — Resolved(19절 STEP 8 / 9 / 11 구현)
- Unavailable Clip의 Exact Icon, Placeholder, Label, Color와 Replace / Delete Button Hierarchy — Resolved by ADR-040 (19절 STEP 13)
- Replacement의 Trim, Framing, Transform, Thumbnail Reset을 사용자에게 알리는 방식 — Resolved by ADR-040: Phase 5에는 사용자 Trim / Framing이 없어 안내할 Reset이 없고 새 Clip은 새 Thumbnail을 갖는다

### Trim

- Thumbnail Filmstrip 사용 여부 — Resolved by ADR-053 (16절)
- Trim Handle Visual — Resolved by ADR-053 (16절)
- Time Precision — Resolved by ADR-053: Clip 자신의 Frame 경계, 표시 0.1초, 최소 0.1초
- Scrubbing UX — Resolved by ADR-053: 선택 구간 안을 끌어 Scrub, Handle을 끌면 그 경계 Frame 표시

### Preview

- Playback Control 형태
- Scrubber 제공 여부
- Preview에서 빠르게 Clip으로 돌아가는 Interaction
- Empty / Unavailable Project에서 Full Preview가 Blocked일 때의 Exact State Presentation
- Preview Entry / Exit Transition과 Fullscreen Behavior

### Export

- Export Action의 위치
- Export Progress UI
- 완료 화면 구성
- Share와 Done의 Visual Priority
- Export Rendering Success와 Photos Save Success의 상태 표현
- Photos Save Failure, Save Retry와 Share의 배치
- unsaved Result의 Discard Confirmation Presentation
- Empty / Unavailable Project에서 Export가 Blocked일 때의 Exact State Presentation

### Brand

- 최종 Color Palette
- Typography
- Corner Radius System
- Icon Style
- Animation Curve
- Logo 사용 위치

이 Open Decision은 실제 화면 Prototype과 iPhone 사용성을 확인하되 Structural 항목은 해당 Owning Phase 구현 전에 사용자 승인을 받고 Polish 항목은 기존 구조와 Accessibility 기준을 유지하는 범위에서 Phase 12까지 조정한다.
