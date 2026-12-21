# Mellow — Architecture Definition

## 1. Document Purpose

이 문서는 Mellow의 기술 아키텍처와 구현 원칙을 정의한다.

`PRODUCT.md`가 제품의 목적을 정의하고, `FEATURES.md`가 기능 범위를 정의하고, `DESIGN.md`가 사용자 경험을 정의한다면, 이 문서는 해당 요구사항을 안정적으로 구현하기 위한 기술 구조를 정의한다.

이 문서는 Mellow iPhone 애플리케이션의 실제 구현에 대한 source of truth로 사용한다.

제품 요구사항을 기술적 편의를 이유로 임의로 변경하지 않는다.

제품 또는 UX 변경이 필요한 기술적 제약이 발견되면 문제, 영향 범위, 가능한 대안을 먼저 제시하고 승인 이후 반영한다.

---

## 2. Architecture Goals

Mellow의 기술 아키텍처는 다음 목표를 우선한다.

- 안정적인 Video Recording
- 사용자가 촬영한 영상의 안전한 보존
- 여러 Draft Project의 안정적인 복구
- 많은 Clip을 가진 프로젝트에서도 예측 가능한 동작
- Preview와 Export 결과의 일관성
- Portrait 9:16과 Landscape 16:9의 정확한 처리
- iPhone 12에서도 원활한 사용자 경험
- 불필요하게 높은 Memory 사용 방지
- SwiftUI와 AVFoundation의 명확한 책임 분리
- 테스트 가능한 구조
- MVP에 불필요한 Architecture Complexity 방지
- 향후 기능 확장을 방해하지 않는 구조

Mellow는 초기부터 전문 영상 편집기를 위한 범용 Architecture를 만들지 않는다.

현재 Mellow의 Mini Vlog 경험을 안정적으로 구현하기 위한 가장 단순하고 유지보수 가능한 구조를 우선한다.

---

## 3. Platform Strategy

Mellow는 iPhone-first Native Application으로 개발한다.

### Language

- Swift

### UI

- SwiftUI

### Minimum Deployment Target

- iOS 18.0

### Official Device Quality Baseline

- iPhone 12 and later

### Primary Physical Test Device

- iPhone 12

`iPhone 12 and later`는 Mellow의 공식 개발 및 QA 기준이며 App Store에서 이전 기기의 설치를 인위적으로 차단하기 위한 조건으로 사용하지 않는다.

Mellow의 Camera, Preview, Trim, Import, Export 성능은 최소한 iPhone 12에서 만족스러운 수준으로 동작해야 한다.

최신 Pro 모델에서만 원활하게 동작하는 구현은 Mellow MVP의 성능 기준을 충족한 것으로 판단하지 않는다.

---

## 4. Core Apple Frameworks

Mellow MVP는 가능한 한 Apple의 Native Framework를 사용한다.

### Primary Frameworks

- SwiftUI
- AVFoundation
- PhotosUI
- Photos
- SwiftData
- CoreMedia
- CoreGraphics
- OSLog

필요하지 않은 Third-party Dependency는 추가하지 않는다.

Third-party Library가 없어도 합리적인 수준으로 구현할 수 있다면 Apple Native API를 우선한다.

---

## 5. Video Resolution Policy

Mellow MVP의 Project Output / Export Resolution은 1080p이며 Imported Working Media는 1080p-class를 기준으로 한다.

아래 Pixel Size는 Project Output Canvas이며 Imported Working Media를 이 Canvas로 미리 Crop한다는 의미가 아니다.

### Portrait Project Output

- Resolution: 1080 × 1920
- Aspect Ratio: 9:16

### Landscape Project Output

- Resolution: 1920 × 1080
- Aspect Ratio: 16:9

### Default Frame Rate

- 30 fps

Mellow MVP에서는 720p를 기본 작업 해상도로 사용하지 않는다.

Mellow MVP에서는 4K Export를 제공하지 않는다.

Photos에서 4K를 포함한 고해상도 Video를 Import할 수 있다.

Imported Video는 전체 길이가 5초 이하인 Source 전체(ADR-042) 또는 더 긴 Source에서 사용자가 고른 1.0–5.0초 구간(ADR-058)을 기준으로 1080p-class / 30 fps / SDR Working Media로 정규화한다.

1080p-class는 고해상도 Source를 제한·정규화하는 Working Target이며 저해상도 Source를 무조건 Upscale하라는 요구사항은 아니다.

Source Presentation Aspect Ratio와 이후 Framing 가능한 영역을 보존한다. Raster Dimension Rule은 ADR-045 / ADR-047로 확정되었다: 절대 Upscale하지 않으며 `scale = min(1.0, 1080 / width, 1920 / height)`로 Scale-down만 수행하고 각 변을 짝수로 내림한다(720×1280 → 720×1280, 1080×1440 → 1080×1440, 2160×3840 → 1080×1920).

사용자의 Photos Library에 존재하는 원본 Video는 Resolution 변환 과정에서도 수정하지 않는다.

---

## 6. Video Input Policy

입력 Video의 Resolution은 Mellow의 Working Resolution과 동일할 필요가 없다.

Mellow는 다음과 같은 Source Media를 받아들일 수 있는 구조를 가져야 한다.

- 720p
- 1080p
- 4K
- High-resolution Video
- SDR Video
- HDR / Dolby Vision Video
- Portrait Video
- Landscape Video(ADR-043 Revision 1: Landscape / Square 등 Non-portrait Presentation은 V1 Photos Import에서 Preflight 제외 — 구조적 허용 범위이지 V1 지원 입력이 아님)
- 서로 다른 Frame Rate의 Video

입력 포맷이 다양하더라도 Mellow Project 내부에서는 가능한 한 일관된 Working Media를 사용한다.

MVP에서는 다양한 Source Format을 Project 내부에 그대로 혼합하여 처리하는 것보다 1080p-class / 30 fps / SDR Working Media로 정규화하여 Preview와 Export Pipeline의 복잡성을 낮춘다.

---

## 7. Frame Rate Policy

Mellow MVP의 기본 Project Frame Rate는 30 fps다.

Mellow Camera에서 새로 촬영하는 Clip은 1080p 30 fps를 기본 Capture Profile로 사용한다.

Photos에서 가져오는 Source Video의 Frame Rate는 30 fps와 다를 수 있다.

30 fps보다 높은 Source도 Import할 수 있지만 Imported Working Media는 30 fps 기준으로 정규화하며 Final Validation과 Preview / Export도 이 기준을 따라야 한다.

Photos Source 자체의 Frame Rate는 변경하지 않는다.

Variable Frame Rate 또는 비정상 Source의 구체적인 변환 구현 방식은 여기서 고정하지 않으며 Working Media Validation과 최종 30 fps Output 기준에 모순되지 않아야 한다.

60 fps Export는 MVP에서 제공하지 않는다.

Slow Motion 또는 Variable Speed Editing은 MVP 범위에 포함하지 않는다.

---

## 8. HDR Policy

ADR-022에 따라 SDR, HDR 및 Dolby Vision Source Import를 허용하며 HDR / Dolby Vision Source는 Project-owned SDR Working Media로 정규화한다.

Photos Source 자체는 수정하거나 삭제하지 않으며 HDR Metadata와 Dolby Vision을 Working Pipeline에서 보존하는 것을 MVP requirement로 하지 않는다.

MVP Preview와 Export는 SDR을 기준으로 하고 HDR Export는 MVP 범위에서 제외한다.

HDR → SDR 변환 결과는 Final Working Media 등록 전에 Validation하며 심각한 Highlight Clipping, 잘못된 색 변환 또는 Source Orientation 손상 등 명백한 변환 실패를 정상 Media로 취급하지 않는다.

Preview와 Export가 동일한 SDR 해석을 사용하도록 45절의 Shared Composition / Color Handling 원칙을 적용한다.

정확한 Tone-mapping Algorithm과 Apple API 조합은 고정하지 않으며 Apple Native Framework 우선 원칙을 유지한다.

정확한 SDR Color Profile / Tagging과 Tone-mapping 구현 방법은 ADR-045(2026-09-18)로 확정되었으며(Rec.709, 내장 Compositor) SDR 정규화 방향 자체를 다시 Open으로 취급하지 않는다.

---

## 9. High-level Architecture

Mellow는 Feature-oriented SwiftUI Architecture와 명확한 Service Boundary를 사용한다.

전체 구조는 다음 책임으로 구분한다.

```text
SwiftUI Views
    ↓
Feature State / View Models
    ↓
Domain Models / Policies
    ↓
Services / Repositories
    ↓
Apple Frameworks
    ↓
Camera / Files / Photos / AVFoundation / Persistence
```

SwiftUI View에서 AVFoundation Session, FileManager, SwiftData 등의 Low-level API를 직접 조작하지 않는다.

View는 화면 표현과 사용자 Interaction을 담당한다.

Camera, Media Processing, Persistence, File Management는 별도의 Service가 담당한다.

---

## 10. Architecture Style

Mellow MVP에서는 과도한 Clean Architecture 또는 복잡한 Module System을 도입하지 않는다.

다음 원칙을 사용한다.

- Feature-first folder organization
- SwiftUI View
- Feature State 또는 View Model
- Protocol-based Service Boundary
- Repository Pattern
- Dependency Injection
- Swift Concurrency
- Actor-based Media Operations
- Typed Error Model

추상화는 실제 테스트 또는 책임 분리가 필요한 Boundary에 사용한다.

모든 Class 또는 Struct에 불필요한 Protocol과 Layer를 만들지 않는다.

---

## 11. Initial Project Structure

초기 Xcode Project는 다음 구조를 기본 방향으로 사용한다.

```text
Mellow/
├── MellowApp/
│   ├── App/
│   │   ├── MellowApp.swift
│   │   ├── AppEnvironment.swift
│   │   └── AppRouter.swift
│   │
│   ├── Domain/
│   │   ├── Models/
│   │   ├── Policies/
│   │   └── Errors/
│   │
│   ├── Features/
│   │   ├── Home/
│   │   ├── VlogCreation/
│   │   ├── Camera/
│   │   ├── VideoImport/
│   │   ├── ProjectEditor/
│   │   ├── Trim/
│   │   ├── Preview/
│   │   └── Export/
│   │
│   ├── Core/
│   │   ├── Camera/
│   │   ├── Media/
│   │   ├── Persistence/
│   │   ├── Photos/
│   │   ├── Permissions/
│   │   ├── Storage/
│   │   ├── Thumbnails/
│   │   └── Logging/
│   │
│   ├── DesignSystem/
│   └── Resources/
│
├── MellowTests/
├── MellowUITests/
├── docs/
└── AGENTS.md
```

초기에는 각 Feature를 별도 Swift Package로 분리하지 않는다.

실제 코드 규모가 커져 Module 분리가 명확한 이점을 제공할 때 별도로 검토한다.

---

## 12. Domain Model

Mellow의 핵심 Domain Object는 `VlogProject`와 `VlogClip`이다.

UI State와 Persistent Model을 무조건 하나의 객체로 통합하지 않는다.

Domain Rule은 UI 구현과 독립적으로 검증할 수 있어야 한다.

---

## 13. VlogProject

`VlogProject`는 하나의 Mini Vlog Project를 표현한다.

### Core Properties

- `id`
- `createdAt`
- `updatedAt`
- `orientation`
- `clips`

사용자에게 표시되는 자동 Project Name은 `createdAt`을 기반으로 생성한다. V1의 Projects 화면과 Editor는 이 이름을 표시하지 않으며(ADR-036) Production에서 이를 보여주는 화면은 없다.

MVP에서는 사용자 지정 Project Name을 저장하지 않는다.

`VlogProject`는 Clip Count가 0인 상태도 유효한 Persisted Domain State로 허용한다.

0 Clip Project는 Reopenable Draft이며 Project Orientation을 유지하고 Photos Import(Editor의 클립 추가)의 유효한 Target으로 남는다(Recording은 Project를 Target으로 하지 않는다 — ADR-033).

Project의 존재와 Full Preview 또는 Export Eligibility를 같은 Invariant로 취급하지 않는다.

---

## 14. Project Orientation

Project Orientation은 명시적인 Domain Type으로 관리한다.

### Supported Values

- `portrait9x16`
- `landscape16x9`

Project Orientation은 프로젝트 생성 이후 자동 변경하지 않는다.

Device Orientation과 Project Orientation은 서로 다른 개념으로 취급한다.

기기를 회전했다고 해서 Project Orientation이 변경되지 않는다.

---

## 15. VlogClip

`VlogClip`은 Vlog를 구성하는 하나의 Video Segment를 표현한다.

### Core Properties

- `id`
- `projectID`
- `sourceKind`
- `mediaRelativePath`
- `createdAt`
- `sourceDuration`
- `trimStart`
- `trimDuration`
- `framing`
- `editableEnd` (선택, Phase 7 ADR-053)
- `sortOrder`

`editableEnd`는 받아들여진 편집 범위의 끝이다: 값이 없으면 아직 Trim하지 않은 Clip이고 그 끝은 미Trim 범위의 끝(`trimStart == 0`일 때 `trimDuration`)이며, 첫 Trim이 이 값을 기록하고 Re-trim은 이 끝을 넘거나 바꾸지 않는다.

`sourceDuration`은 검증된 Working File 길이 그대로이며 Normalization Padding(최대 1/30초)을 포함할 수 있으므로 편집 범위의 기준으로 쓰지 않는다.

`sourceKind`는 최소한 다음을 구분할 수 있어야 한다.

- Recorded
- Imported

Project에서 실제 사용하는 하나의 Clip Duration은 최대 5초다.

Logical Clip의 존재와 참조 Media의 현재 Usability는 분리한다.

Committed Clip Metadata가 존재해도 Media가 Missing, Unreadable, Corrupt, Validation 실패 또는 Expected Reference와 불일치할 수 있으며 이 상태만으로 Logical Clip Metadata를 자동 삭제하지 않는다.

---

## 16. Clip Duration Invariant

5초 제한은 단순 UI Rule로만 관리하지 않는다.

Domain Layer에서 다음 Invariant를 강제한다.

`0 < effectiveClipDuration <= 5 seconds`

5초 제한은 여러 Feature에 Magic Number로 반복하지 않는다.

공통 Domain Policy에서 관리한다.

예시 개념은 다음과 같다.

`ClipPolicy.maximumDuration`

ADR-029의 현재 제품 기준 값은 5초다.

Phase 2까지 구현된 기존 Domain / Test의 10초 기준은 과거 구현 Baseline이며 이 문서 작업에서 Swift를 변경하지 않는다.

Phase 4에서 실제 Media Recording을 도입하기 전에 Domain Policy와 관련 Test를 새 5초 Invariant에 정렬하며 Phase 6–7도 같은 기준을 사용한다.

---

### Capture / Editor Project Continuity

Camera Recording은 Project Identity를 갖지 않으며 Projects → Editor → Export만 같은 Persisted Vlog Project Identity를 사용하고 화면 진입으로 새 Project를 만들지 않는다(ADR-033 / ADR-041이 ADR-030의 Camera 포함 문장을 대체).

Thumbnail 생성과 Persistence는 SwiftUI View에 직접 구현하지 않는다(Camera의 Content Slot은 아래 ADR-041 문단을 따른다).

ADR-041에 따라 Camera Bottom-left Content Slot은 저장 Project 유무와 무관하게 Phase 4의 Session-only Latest-recording 피드백(Project Identity / Playable URL 없음, Non-navigable)에 속하며 Project Representative나 Editor 진입으로 승격하지 않는다. Project 접근은 Upper-trailing `Projects` Control이고 Project Representative Thumbnail은 Projects 화면 Visual이 표시한다. Latest Capture Review는 Playback / Media Lifetime / Permission Architecture 승인 전까지 구현하지 않으며 이 Control을 위해 Camera Staging Media를 보관하지 않는다.

ADR-034에 따라 Phase 5 `Select Clips`는 Phase-5-ready media(Phase 6 편집 / Normalization 없이 Project 요구사항을 이미 만족하는 Media)만 App-managed Project Storage로 Materialize / Copy(ADR-020)하여 단일 저장 Project를 Bootstrap한다. HDR / Dolby Vision → SDR, 4K → 1080p-class Normalization, Frame-rate Normalization과 Portrait Source의 Transform 처리는 Phase 6 소유, Trim은 Phase 7 소유이며(ADR-043 Revision 1: Non-portrait Presentation Source(Landscape / Square)는 V1 미지원으로 Preflight 제외), Non-ready Media는 부분 Commit 없이 Typed `requires import preparation` 결과로 처리한다. ADR-042에 따라 Long-source Segment Selection과 원본 범위 Re-trim은 어느 Phase도 소유하지 않는 제외 기능이며 5초 초과 Source의 `.tooLong` 거부가 최종 동작이다. (2026-11-23 문서 대조: Production Select Clips는 2026-10-06부터 Phase 6 경로로 Normalization-required 항목을 준비해 받아들인다(`f61e66b`); 이 문단의 Phase-5-ready 전용 동작과 `requires import preparation` 결과는 Phase 6 서비스가 없는 Test 전용 구성에만 남아 있다.)

Ordered Strip의 Clip Selection은 명시적인 Clip Identity를 대상으로 하며 Reorder는 기존 Project Order / Persistence 경계를 사용하고 Preview / Export도 같은 순서를 반영한다.

Editor의 큰 Preview와 가벼운 Tools는 기존 Feature / Composition 경계를 사용하며 별도 Dashboard, Multi-track Model이나 새로운 Architecture Layer를 이 결정으로 추가하지 않는다.

Clip Text의 Metadata / Persistence와 Composition 연결 계약은 Phase 7 구현 전에 결정하고 Phase 8 Preview / Phase 9 Export에서 같은 승인 결과를 표현하며 이 문서 작업에서 Schema나 Rendering 기술을 선택하지 않는다.

2026-12-16 ADR-056: Clip Text는 Domain `VlogClip.captions`(`ClipCaption` 목록)이고, 저장은 `PersistedVlogClip.captionsData`(선택 속성, 버전이 있는 JSON Envelope)로 하며 기존 Row는 Lightweight Migration으로 빈 목록이 된다.

읽을 수 없거나 버전이 맞지 않거나 내용이 잘못된 자막 Data는 빈 목록으로 바꾸지 않고 기존 Persisted Metadata 오류로 처리하며, 사용자 글자는 Log에 남기지 않는다.

ADR-056 Revision 1: `ClipCaptionTypography`(Core Preview)가 스타일별 한글 · 일본어 글꼴 쌍을 글자 묶음 단위로 고르는 유일한 경로이며, Layout · 스타일 견본 · 목록 견본이 모두 이것을 쓴다; 글꼴은 `Resources/CaptionFonts`(원본 TTF와 OFL 고지)를 앱 `Info.plist`의 `UIAppFonts`로 등록한다.

`ClipCaptionLayout`(Core Preview)이 글자 배치 · 줄바꿈 · 윤곽선 · 상자 · 화면 안 제한을 1080 폭 기준으로 한 번 계산해 결과 화면 크기로 비례시키므로 Preview와 이후 Export Burn-in이 같은 계약을 쓴다; Framing과 마찬가지로 미디어는 바꾸지 않는다.

ADR-056 Revision 2: 불투명도(`ClipCaptionStyle.opacity`)는 칠하기 속성이라 Layout Cache Key와 측정에 들어가지 않으며, `ClipCaptionLayout.draw`가 100 % 미만일 때만 자막 하나를 Transparency Layer로 묶어 한 번의 Alpha로 합성한다; Export Burn-in도 이 의미를 따라야 한다.

자막 Envelope은 모든 자막이 100 %이면 `version 1`(기존 바이트), 아니면 `version 2`로 쓰고 둘 다 읽으며, 이전 Build가 옅은 자막을 조용히 100 %로 바꿔 저장하지 못하게 한다; SwiftData Schema는 바뀌지 않는다.

ADR-056 Revision 4: `ClipCaptionSize`는 Slider 위치(0–1000)이고 `ClipCaptionLayout`이 기준 눈금 세 개의 기존 결과, 그 사이의 직선 보간, `크게` 줄 구성을 유지한 `최대` 맞춤(잉크 + 윤곽선이 1080 × 1920 너비 또는 높이에 닿는 크기)을 한 곳에서 계산하며, 기준 결과와 `최대` 크기를 따로 Cache해 재생 중 다시 측정하지 않는다; Slider 표시 값(`ClipCaptionLayout.occupancy`)도 같은 결과에서 나온다.

자막 Envelope은 `sizeLevel`이 필요한 자막이 있을 때만 `version 3`으로 쓰고(기준 눈금은 기존 `size` Key 유지) `version 1`–`3`을 읽으며, 이전 Build는 `version 3`을 거부해 연속 크기를 조용히 잃지 않는다; SwiftData Schema는 바뀌지 않는다.

---

## 17. Project Duration

전체 Vlog Duration에는 고정 최대 제한을 두지 않는다.

Project Duration은 각 Clip의 Effective Duration 합으로 계산한다.

전체 Duration을 authoritative 값으로 별도 중복 저장하지 않는 방향을 우선한다.

Clip Reorder 또는 Trim 변경으로 Project Duration이 잘못된 상태가 되지 않아야 한다.

---

## 18. Clip Count

하나의 Project에 포함할 수 있는 Clip 개수에는 제품 차원의 고정 최대 제한을 두지 않는다.

Architecture는 Clip 개수가 증가하더라도 모든 Video Frame을 동시에 Memory에 유지하지 않는다.

Project 및 Clip Metadata는 가벼운 데이터 구조로 유지한다.

---

## 19. Persistence Strategy

Mellow는 Metadata와 실제 Media File을 분리하여 저장한다.

### Metadata

다음 정보는 구조화된 Persistence Store에서 관리한다.

- Project
- Orientation
- Clip 목록
- Clip 순서
- Trim
- Framing
- Creation Date
- Last Edited Date

### Media

실제 Video File은 File System에서 관리한다.

대용량 Video Binary Data를 SwiftData Blob으로 저장하지 않는다.

---

## 20. Metadata Persistence

MVP Metadata Persistence에는 SwiftData를 사용한다.

Minimum Deployment Target이 iOS 18.0이므로 SwiftData를 기본 Persistence Technology로 확정한다.

Feature Layer는 SwiftData를 직접 사용하지 않는다.

Persistent Model의 변화가 App 전체 Feature에 직접 전파되지 않도록 Repository Boundary를 유지한다.

---

## 21. Relative Media Paths

SwiftData에는 Media File의 Absolute Path를 저장하지 않는다.

Project Storage Root 기준 Relative Path를 저장한다.

App Container의 Physical Path가 변경되어도 Project Media Reference를 다시 구성할 수 있어야 한다.

---

## 22. Project Repository

Feature Layer와 Persistence 사이에는 `ProjectRepository` Boundary를 사용한다.

**저장 Project 대체(ADR-033 Revision 1 / ADR-050 OD-14, 2026-10-02):** `replaceProject(previousID:with:)`는 A 존재, B ID 부재, B Clip Identity 충돌 없음, B Metadata 변환을 먼저 검증한 뒤 Autosave를 끈 전용 `ModelContext`에서 B 삽입과 A(Active / Pending-deleted Clip Row 포함 Cascade) 삭제를 한 번의 명시적 Save로 Commit한다. Media는 다루지 않는다. 오류는 이전 Durable 상태를 증명하지 않으며 한 번의 Save는 강제 종료 · 전원 손실 Atomicity 보장이 아니다. 구현 · Test 완료, Coordinator 연결 Pending(현재 `ProjectCompositionCoordinator.compose`는 두 Save). (2026-10-05 갱신: Select Clips에 연결되었고 두 Save 분기는 제거되었다 — 아래 "Select Clips 결과 처리 연결".)

**Save 결과 관측(ADR-050 050-D OD-10, 2026-10-02):** `SwiftDataProjectRepository.observePersistedState(for:)`는 `ProjectSaveExpectation`에 필요한 `PersistedStateObservation`을 만든다. 관측마다 새 전용 `ModelContext`(Autosave 꺼짐, `includePendingChanges = false`)를 쓰며 공유 Context의 저장하지 않은 변경을 읽거나 저장하거나 버리지 않고 Metadata를 바꾸지 않는다. Fetch 실패와 Domain 변환 실패는 `.unreadable`, 행 없음은 `.absent`이며 만든 ID는 정렬된 Bounded Batch로 Store 전체에서 조회한다(실패한 Batch는 빠진 것으로, 다른 Batch의 충돌은 그대로). 이것은 구현 정책이며 모든 공유 Cache를 우회하거나 모든 실패에서 독립적인 Durable 진실을 확립한다는 보장이 아니고, 여러 Fetch로 이루어져 원자적 Snapshot이 아니다; Lifecycle Gate 직렬화와 분류기 · Coordinator 연결은 Pending이다. (2026-11-23 문서 대조: Gate 안 관측과 분류기는 Select Clips(`56ebd68`)와 Editor(`8e06ece`), Phase 6 Coordinator(`d910c68`)에 연결되었다.)

**Lifecycle Gate 적용 범위(ADR-039 §8 확장 / ADR-050 050-D D6 · D8.4 직렬화 전제조건, 2026-10-02):** `ProjectLifecycleOperationGate`를 잡는 구간은 Cleanup Pass, Startup Recovery Section, `ProjectCompositionCoordinator.compose`, Editor Load, Representative Load, 그리고 이제 `HomeModel.delete(_:)`과 `ProjectEditorModel`의 Add / Replace 보호 구간이다. Add / Replace는 Workspace → Picker 전송 → `ProjectClipAppendCoordinator.validate`(예약 공간 · 검증)를 Gate 밖에서, Repository 재확인(Project 존재, Replace 대상의 Active Identity) → `materialize(_:for:)` → `commitEdit`(동기) → Save 시도 전 실패 시 파일 제거(Save 시도 뒤에는 보존 — "Save 뒤 Media 보존")를 Gate 안에서 실행하고 Workspace는 Gate 밖에서 Discard한다. Gate 안의 모든 `await`(Materialize · 파일 확인 · 파일 제거)는 Gate를 다시 잡지 않으므로 중첩 획득이 없다. 남은 우회: Editor의 동기 Commit(Reorder · Delete · Undo · Redo)은 Gate를 잡지 않는다 — 중단 지점이 없고 Live Session 동안 Cleanup · Recovery가 그 Project를 건너뛰며, 삭제된 Project에는 `update`가 `projectNotFound`로 실패한다(재생성 없음). `HomeModel.createProject`(새 ID)와 DEBUG UI-Test Seeding도 Gate 밖이다. Gate를 기다린 삭제는 Alert가 잡은 Project에만 적용되고, 끝난 뒤의 Recent 복귀는 확인 시점 이후 Navigation이 바뀌지 않았거나 현재 경로가 삭제된 Project의 Route를 담고 있을 때만 일어난다(기존 `openedProject` Identity 확인 유지; 나중의 무관한 Navigation은 되돌리지 않음). 결과 판정 연결 전 필수 후속: (1) Target 무효 시 재사용 중인 `addFailed` / `replaceFailed` 안내 문구의 소유자 결정, (2) Save 뒤 Media 삭제 결함(`.replacingSaved`에서 A 삭제 실패에도 A Media를 지우는 기존 코드 등) 수정 — 2026-10-02 수리됨(아래 "Save 뒤 Media 보존"). 이 Slice는 둘 다 해결하지 않으며 모든 Editor 변경을 직렬화하지도 않는다(동기 Reorder · Delete · Undo · Redo Commit은 Gate 밖). Prior Snapshot 시점, 관측 Helper · 분류기 · `replaceProject` 연결, Save 결과별 처리, Rollback, Retry, 취소, Late Result, 안내 Copy는 Pending이다. (2026-10-05 갱신: Select Clips의 Prior Snapshot · 관측 · 분류 · `replaceProject` 연결 · 결과별 처리 · 안내는 D8.5b로 연결되었다; Select Clips의 저장 공간 확인과 Media 검증은 이제 Gate 밖이다. Editor 부분, Rollback, Retry, 취소, Late Result는 그대로 Pending이다.) (2026-10-05 추가 갱신: Editor의 Reorder · Delete · Undo · Redo도 같은 Gate 안의 하나의 내부 Commit을 쓴다 — 동기 Commit의 Gate 밖 예외는 없어졌다; 아래 "Editor 결과 처리 연결".)

**Save 뒤 Media 보존(ADR-050 050-D D8.0, 2026-10-02):** `ProjectCompositionCoordinator.compose`와 `ProjectEditorModel`의 Add / Replace는 Save 시도 전 실패에서만 이번 Operation이 만든 Media를 지운다. Save 시도 뒤에는(오류를 던진 Save, 성공한 Save 뒤의 확인 실패) Row를 되돌리지 않고 Media를 보존하며, 두 Save `.replacingSaved`는 B 확인 + A 삭제 반환 + 다시 읽은 A Row 부재가 모두 성립할 때만 A Media를 지운다. (2026-10-05: Select Clips 경로는 아래 D8.5b 연결로 대체 — 단일 Save와 관측 · 분류.) 참조되지 않는 보존 파일은 기존 Startup Recovery가 다음 실행에서 정리한다. 실패 안내의 부정확성, Editor의 이전 메모리 상태 복귀(이후 편집 거부 가능), 결과 판정 연결, Startup Cleanup 개정은 Pending이다. `.replacingSaved`에서 B의 Save가 오류를 던졌지만 반영되었거나 Save 뒤 확인이 실패하면 B Row는 보존되고 A는 건드리지 않으므로 A와 B가 함께 저장된 상태로 남을 수 있다(Single Saved Project에서 벗어남, A가 B 뒤에 가려짐) — 이 처리는 OD-13 / D8.5와 함께 Pending이다.

**Save 결과 처리 결정(ADR-050 050-D D8.5a, 2026-10-02 Accepted — Production 미구현):** Prior Snapshot은 Gate 안에서 Materialize 전에 Fresh-read로 읽고 Save · 관측 · 분류를 Gate 안에서 끝낸다(P1). `committedUnverified` / `indeterminate`이면 Editor는 저장되지 않는 Reconciliation 필요 상태로 모든 변경을 막고 자동 Reload 없이 프로젝트 화면으로 돌아가 기존 Gate 안 Load로 다시 연다(P2, U1 / U2 문구 P3). Save 오류 뒤 `completed`는 오류를 Log에만 남기고 실패 Alert 없이 정상 성공(P4), Projects는 완료가 아닌 결과 뒤 다시 읽고 Load 실패는 "모름"으로 만들기 · 열기를 막으며 `다시 불러오기` Action을 둔다(P5). `priorConfirmed`는 이번 Slice에서 Rollback · Retry 없이 확인 전용 문구를 쓰며, 그 "저장되지 않았어요" 문구는 Save 오류 뒤의 `priorConfirmed`에만 쓰고 Save 성공이나 `indeterminate`에는 쓰지 않는다(P6, 임시). Select Clips `.replacingSaved`는 `replaceProject`로 연결하고 두 Save 분기를 제거한다(P8). 동기 Editor 변경의 결과 처리(P7)는 보류이며, Stale Editor · Prior 읽기 불가 정지의 안내와 Projects "모름" 상태 문구는 미정이다. (2026-10-05 갱신: Select Clips 부분은 연결되었고 Projects "모름" 상태 문구와 Select Clips의 Prior 읽기 불가 안내는 D8.5b로 결정되었다; Editor 부분 · Editor 정지 안내 · P7은 미구현 · 미정이다.) (2026-10-05 추가 갱신: Editor 부분, Editor 정지 안내, P7은 D8.5c로 결정 · 연결되었다.)

**Select Clips 결과 처리 연결(ADR-050 050-D D8.5b, 2026-10-05):** `ProjectCompositionCoordinator.compose`는 저장 공간 확인과 Media 검증을 Gate 밖에서 하고, 한 Gate 구간에서 Prior Fresh-read(`observePersistedProject(id:)`, 읽을 수 없음 ≠ 부재) · 대체 Target 재확인(현재 Project도 Fresh-read `observeCurrentProjectID()`, 기존 순서, 판단 불가 = Fail-closed) · Materialize · Save 전 B 확인 · `create` 또는 `replaceProject` 한 번 · 관측(`observePersistedState(for:)`)과 분류를 끝낸다; 두 Save 분기는 없다. `completed`이고 A Row 부재가 관측된 경우에만 A Media를 지운다. `ProjectsEntryModel`은 Load 실패를 "모름"으로 두고 성공한 Load 전까지 만들기 · 열기를 막으며 `다시 불러오기`를 보인다; 완료가 아닌 Save 결과 · Prior 읽기 불가 · 대체 Target 무효 뒤에는 한 번만 다시 읽고 Composition을 자동 재시도하지 않는다. 대체 호출이 시도된 뒤의 오류(`projectNotFound` 포함)는 D8.0 분류를 따른다. Save 전 Project 확인 실패 · "모름" 상태 · 대체 Target 무효 · 그 밖의 준비 실패 문구는 Select Clips 한정 결정이다. Editor 결과 처리(P2 · Editor 문구)와 P7은 미구현이다. (2026-10-06 갱신: Production Select Clips는 더 이상 `compose`를 쓰지 않고 Phase 6 경로 — Preflight → `ImportRetryController` / `ImportAttemptCoordinator` — 를 공유 `ImportOperationPresenter`로 진행한다; `compose`는 Phase 6 서비스가 없는 Test 전용 구성에만 남는다.)

**Editor 결과 처리 연결(ADR-050 050-D D8.5c, 2026-10-05):** `ProjectEditorModel`은 공유 Lifecycle Gate를 주입받고 Reorder · Delete · Undo · Redo · Add · Replace 모두 Gate를 잡은 상태를 전제로 하는 하나의 `commitInsideGate`(Prior 확인 → `update` Expectation → Save → 관측 → 분류)를 쓴다; Add / Replace는 Gate를 다시 잡지 않는다. Fresh Prior가 Editor 기준과 정확히 같지 않으면(다름 · 읽기 불가 · 없음) Save · Materialize 전에 정지하고 Editor를 잠근다. 진행 중 표시는 Gate 대기 전에 세워져 모든 변경 · Drag와 Back을 막으며, `completed`일 때만 Project와 History가 한 번에 바뀐다. `priorConfirmed`는 확인 전용 문구, `committedUnverified` / `indeterminate`와 정지는 `EditorReconciliation` 잠금과 `프로젝트 화면으로`(`AppRouter.leaveProjectEditor`)이며 자동 Reload는 없다. 일반 Late Result · 취소 정책, Rollback, Retry는 미결이다. (2026-10-06 갱신: Production Editor Add / Replace는 `commitInsideGate`가 아니라 Phase 6 경로 — Preflight → `ImportRetryController` / `ImportAttemptCoordinator`(Target `.add` / `.replaceClip`) — 를 쓰며, 그 `priorConfirmed`는 D7a Rollback 뒤 R4 §3 `다시 시도` / `취소`이고 `completed`일 때만 Project · 선택 · History 하나가 함께 바뀐다(ADR-050 050-D D7b Editor 결정 1–3). Reorder · Delete · Undo · Redo는 이 문단대로 `commitInsideGate`를 쓴다.)

**제한된 복구 계약(ADR-050 050-D D7a, 2026-10-05 Accepted — 내부 Rollback 실행기만 구현, 연결 없음):** Save 시도 전 실패 · 받아들인 취소와 Save 오류 뒤 `priorConfirmed`에서만 Operation 자신의 후보를 Rollback한다(Ready 파일은 원래 Workspace 경로로 되돌리고 정규화 출력은 제거하며, 덮어쓰기 · Symlink 추적 · 관계없는 Media 접근 없이 확인한다); 다른 결과는 파괴적 Rollback을 허용하지 않는다. 복원이나 정리가 실패하면 Retry를 막고 풀리지 않은 파일을 보존하며 정리가 성공한 것처럼 말하지 않는다. 같은 Set Retry는 확인된 정리 · 유효한 Source · 유효한 Target 뒤 새 Storage Work Set으로만 시작하며, 취소는 Save 호출 직전까지(그 사이 `await` 없음) 받는다. Target 무효화는 Gate 안 Save 전에 감지해 거부한다. 용량 재검사 연결과 부족 Presentation(050-C)은 2026-10-06 Accepted · 미구현이고, Startup Cleanup, 일반 Late Result는 미결이며, 이 계약은 현재 구현된 D8.5a P6 확인 전용 경로를 대체하지 않는다. (2026-10-05 갱신: 내부 Rollback 실행기 `ProjectMediaStore.rollBackAttempt(_:)`가 기록된 Record만 다루고 확인된 결과를 `verifiedClean` / `unresolved`로 돌려주도록 구현되었다; 어떤 흐름에도 연결되지 않았다.) (2026-10-06 갱신: 내부 단일 Attempt Coordinator `ImportAttemptCoordinator`가 이 계약과 050-C C1 / C2 / C3, D8.0 분류를 Attempt 하나에 적용한다 — Admission · C2 · Commit Gate Section과 Gate 밖 준비, Mutation 전 소유 Record, `await` 없는 마지막 취소 확인과 Save; 어떤 흐름에도 연결되지 않았다.) (2026-10-06 추가 갱신: 내부 `ImportRetryController`가 승인된 Retry 자격 분류로 같은 Set Retry를 조정하며 Retry Admission은 같은 지점에서 C1 대신 CR을 검사하고, 풀리지 않은 정리의 Workspace는 계속 소유한다; 연결 없음.) (2026-10-06 갱신: 이 계약은 이제 Select Clips(`f61e66b`)와 Editor Add / Replace에 연결되었고 두 흐름에서 D8.5a P6 확인 전용 경로를 대체한다 — ADR-050 050-D D7b.)

### Responsibilities

- Project 생성
- Project 조회
- Recent Project 조회
- Project 수정
- Clip 추가
- Clip 삭제
- Clip 순서 변경
- Trim 저장
- Framing 저장
- Project 삭제

Phase 5 STEP 10 Contract: `update(project)`는 Whole-Project Autosave이며 Active Clip과 Pending-deleted Clip을 합친 Durable Clip Set을 Identity로 Reconcile한다. Incoming Project에 Store의 Clip이 빠져 있으면 삭제하지 않고 `missingDurableClip`으로 거부한다 — 일반 Project Update는 절대 Clip Metadata를 물리적으로 지우지 않는다. 물리적 Metadata 제거는 오직 명시적 `finalizeDeletedClip(projectID:clipID:)`(Pending-deleted Clip에만 허용, Active Clip이면 `clipNotPendingDeletion`)로만 일어나며 STEP 10은 이 경계를 만들고 Test로 고정했을 뿐 호출하지 않는다.

Production Implementation은 SwiftData 기반으로 구성한다.

Test에서는 In-memory 또는 Mock Repository를 주입할 수 있어야 한다.

---

## 23. Project Storage Layout

Draft Media는 Application Support 영역의 Mellow 전용 Directory에 저장한다.

개념적인 구조는 다음과 같다.

```text
Application Support/
└── Mellow/
    └── Projects/
        └── <Project UUID>/
            └── Media/
                ├── <Clip UUID>.mov
                ├── <Clip UUID>.mov
                └── ...
```

Thumbnail은 Project / Clip Media와 별도 Lifecycle을 갖는 다시 생성 가능한 Cache Data로 취급한다.

Thumbnail Cache의 정확한 Directory, Filename, Resolution, Image Format과 Eviction Policy는 이 Storage Layout에서 고정하지 않는다.

Temporary Import와 Export File은 Temporary Directory 또는 별도의 Temporary Workspace에서 관리한다.

Recording과 Import에서 재실행 복구에 필요한 Staging Media와 Operation 정보는 복구 가능성을 유지할 수 있는 저장 수명으로 관리하며 일반 Disposable Temporary Data와 동일하게 정리하지 않는다.

---

## 24. MediaStore

Project Media File 작업은 `MediaStore`가 담당한다.

SwiftUI View 또는 Feature View Model에서 FileManager를 직접 사용하지 않는다.

### Responsibilities

- Project Directory 생성
- Recording File 저장
- Imported Media 저장
- Temporary Media 관리
- Atomic File Move
- Clip File 삭제(STEP 12A: `removeCommittedMedia` — Canonical Committed Path 완전 일치만, Idempotent, 잔존 시 Throw)
- Project Media 삭제
- Recovery Classification 이후 Confirmed Orphan 정리(STEP 12B: `ProjectMediaLayout` 분류 + `enumerateProjectDirectories` / `enumerateCommittedMedia` / `enumerateWorkspaces` Shallow 열거 + `removeOrphanProjectDirectory` / `removeAbandonedWorkspace` — Canonical UUID 기반, Symlink 거부, Missing = 성공, 잔존 = Throw; `liveWorkspaceIDs` Registry)
- Storage Availability 확인 지원

`MediaStore`는 Actor 기반으로 구성하는 방향을 사용한다.

동시 File Operation으로 Project Storage가 손상되지 않도록 한다.

MediaStore Actor 하나만으로 Repository, Preview, Export와 Producer 사이의 Cross-service Media Lifetime Race가 해결된다고 가정하지 않는다.

Repository / Operation Lifecycle / Media Storage 사이에는 60절과 61절의 Active Media Usage, Project Validity와 Deferred Physical Cleanup을 조정하는 책임이 존재해야 한다.

구체적인 Reference Counter, Lease Class, Coordinator Type 또는 Database Schema는 이 계약에서 고정하지 않는다.

Phase 5 STEP 12A: 이 조정 책임의 첫 구현은 `ProjectMediaCleanupCoordinator` + `ProjectLifecycleOperationGate`(60절 "Phase 5 STEP 12A Implementation", ADR-039)이며 Known Pending Clip에 한정된다.

---

## 25. Safe Media Write

Recording과 Import는 다음 Media Commit Lifecycle을 공통으로 따른다.

이 계약은 `DECISIONS.md`의 ADR-020을 따르며 최초 Production Media를 생성하는 Phase 4 이전에 확정되어 있어야 한다.

### Media Commit Lifecycle

1. Media Operation 시작
2. Durable Operation Identity 확보
3. Staging에 Media 작성
4. Staged Media 작성 완료
5. Staged Media Validation
6. 필요한 경우 Normalization
7. Final Working Media Validation
8. Project-owned Media 위치로 Materialization
9. Clip Metadata Persistence
10. Commit Complete
11. Temporary / Intermediate Cleanup

Process Death 이후에도 Operation과 Media의 관계를 식별하고 처리 완료 지점을 확인할 수 있는 Durable Operation Identity가 필요하다.

**ADR-039 / ADR-047 Clarification(V1 Project Media):** Phase 5 Composition / Add / Replace와 Phase 6 Import Normalization은 Repository Row 자체가 Commit이며 별도의 Durable Resumable Operation ID를 두지 않는다. Operation Workspace UUID는 Ephemeral이고 Process 종료 이후 Operation-owned Artifact는 Discardable Temporary Media로 분류되어 다음 시작의 Workspace Sweep이 정리한다(Resume 없음). Boundary C / E / F의 Recovery Candidate 보존은 Live Process 안의 같은 Accepted Set Retry를 위한 것이다.

Operation Identity, 대상 Project Identity, Clip Identity와 관련 Media의 연결은 재실행 후에도 복구와 중복 Commit 방지에 사용할 수 있어야 한다.

Operation 정보의 Persistence는 정상 Clip Metadata의 등록과 구별하며 Media 생성 전에 Operation 정보를 남기는 것이 Committed Clip 생성을 의미하지 않는다.

Sidecar Manifest, Persistence Record 등 구체적인 Durable Representation이나 Type / Class 이름은 강제하지 않는다.

구현 시점에 이 계약을 만족하는 가장 단순한 방법을 선택할 수 있다.

### Definition of Committed Clip

Clip은 다음 조건을 모두 만족한 뒤에만 Commit 완료로 인정한다.

- Project-owned Final Media가 존재한다.
- Final Media Validation이 성공했다.
- 해당 Media를 참조하는 Clip Metadata Persistence가 성공했다.
- Project가 여전히 유효한 상태다.

Commit 완료 전 Media는 정상 Project Clip으로 사용자 UI에 노출하지 않는다.

SwiftUI State의 Recording Progress 또는 Import Progress는 Committed Clip을 의미하지 않는다.

Final Media File이 존재해도 Metadata Persistence가 완료되지 않았다면 Committed Clip이 아니다.

Project 유효성 확인과 Metadata Commit은 삭제되었거나 존재하지 않는 Project의 Late Result가 정상 Clip으로 등록되지 않도록 일관성을 유지해야 한다.

Recording / Import Finalization은 61절의 Project-scoped Operation Validity를 Commit 직전에 다시 검증하며 Project Logical Deletion 이후의 결과로 Project를 재생성하지 않는다.

### Validation Contract

Staged Media와 Final Working Media의 Validation은 최소한 다음 성질을 확인한다.

- File이 존재한다.
- 읽기 가능한 Media Resource다.
- 최소 하나의 유효한 Video Track이 존재한다.
- Duration이 유효하다.
- 현재 Phase에서 확정된 Clip Duration Policy를 준수한다.
- 필요한 Audio / Video Track Metadata에 접근할 수 있다.
- 불완전한 Write 또는 Partial Output을 Final Media로 취급하지 않는다.

ADR-042에 따라 Import Source 전체 Duration에 1.0초 최소를 적용하고 5.0초 초과 Source는 ADR-058에 따라 `구간 선택`을 거치며(1.0초 미만 Source는 Validation 단계에서 거부, Normalization 미시작; ADR-058 이전에는 5.0초 초과도 거부; Validation 결과는 Below-minimum / Above-maximum / Normalization 필요 / Invalid Media를 구분) Project Clip에는 확정된 Clip Duration Policy를 적용한다.

Normalization을 수행했다면 그 Output을 Final Media로 등록하기 전에 다시 Validation한다.

Imported Working Media에는 ADR-022 및 38절의 SDR / Frame Rate / Spatial Normalization Validation을 함께 적용한다.

정확한 SDR Color Profile / Tagging, Codec / Container, 최소 Clip 길이 등 Pending 값을 Validation 구현 편의를 위해 임의로 확정하지 않는다.

### Failure Boundary Contract

| Boundary | 기대 결과 |
| --- | --- |
| A. Media File 생성 전 실패 | Committed Clip은 없으며 Operation을 안전하게 정리할 수 있다. |
| B. Media Write 도중 실패 | Partial Output을 Committed Media로 등록하지 않으며 Incomplete Output과 Completed Staging Media를 구별할 수 있어야 한다. |
| C. Staged Media 작성 완료 후 Crash | Valid Staging Media는 Recovery Candidate로 보존하며 단순 Temporary Cleanup으로 즉시 제거하지 않는다. |
| D. Validation 실패 | 정상 Clip Metadata를 등록하지 않으며 Invalid Candidate의 Cleanup 가능 여부는 Source Ownership과 Operation State를 확인한 뒤 판단한다. |
| E. Normalization 도중 실패 | Incomplete Normalized Result는 Final Media가 아니며 Valid Source / Staging Media를 보존하여 Retry 또는 Recovery가 가능하게 한다. |
| F. Final Working Media 생성 후 Metadata Persistence 실패 | Media를 즉시 Orphan으로 삭제하지 않으며 Recoverable Operation의 Candidate를 보존하여 재실행 후 Metadata Commit을 재시도할 수 있어야 한다. |
| G. Metadata Persistence 성공 후 UI Update 이전 Crash | Relaunch 시 Persisted Metadata를 Source of Truth로 사용하며 동일 Clip을 중복 생성하지 않는다. |
| H. Cleanup 실패 | 이미 Committed Clip의 유효성에 영향을 주지 않으며 Cleanup을 재시도할 수 있어야 한다. |

Storage Preflight를 통과한 뒤 Runtime Disk Full 또는 Write Failure가 발생해도 이 Failure Boundary 계약을 그대로 적용한다.

Storage 실패로 생성된 Partial / Incomplete Output을 정상 Clip으로 Commit하거나 성공으로 표시하지 않고 기존 Committed Media, 다른 Draft와 Photos 원본을 보호한다.

Final Media 생성 후 Metadata Persistence가 Storage 부족으로 실패하면 해당 Media를 즉시 Orphan으로 삭제하지 않고 Boundary F의 Recovery Candidate로 유지한다.

Storage Pressure는 Recovery Classification, Project Validity 또는 Active Usage 확인을 생략할 근거가 아니다.

### Atomicity and Ordering

File과 SwiftData Metadata를 하나의 Atomic Transaction으로 취급하지 않는다.

가능한 File Finalization은 동일 Container / Filesystem 내 Atomic Move 또는 Rename을 우선한다.

Partial Filename 또는 Staging Namespace는 Final Project Media와 명확히 구별되어야 한다.

- Valid Final Media 확보 전 Clip Metadata를 Commit하지 않는다.
- Metadata Persistence 완료 전 사용자에게 Committed Clip으로 표시하지 않는다.
- Commit 완료 전 Recovery Information을 파괴하지 않는다.
- Temporary / Intermediate Cleanup은 Commit 또는 Recovery Classification 이후 수행한다.

MediaStore와 ProjectRepository 사이의 실패 경계는 Durable Operation 정보와 59절의 Reconciliation으로 복구할 수 있어야 한다.

Media 생성이 실패했는데 정상적인 Clip Metadata만 남는 상황을 방지한다.

---

## 26. Camera Architecture

SwiftUI View에서 `AVCaptureSession`을 직접 관리하지 않는다.

`CameraCaptureService`가 Camera Session과 Recording Lifecycle을 관리한다.

Phase 3 Correction의 승인 범위는 Camera Authorization과 Preview Foundation만 포함하며 Microphone Authorization / Input과 Recording API는 Phase 4가 소유한다.

Phase 3의 Ready는 Preview Ready이며 Direct Recording Ready를 의미하지 않는다. ADR-033에 따라 Direct Recording Ready는 Camera Authorization, Photos Add Authorization, Required Capture Device, Session 구성과 upright Portrait 자세를 요구하며 Microphone은 Audio 포함 여부만 결정한다.

Rear Zoom은 동일한 Wide Camera의 1.0×–2.0×로 Clamp하며 다른 Lens로 전환하지 않는다.

### Responsibilities

- Capture Session 구성
- Camera Device 선택
- Rear Camera 구성
- Front Camera 구성
- Microphone Input 구성
- Camera / Photos Add Authorization과 Recording Readiness 확인(Microphone은 Audio 포함 여부만 결정 — ADR-033)
- Camera Switching
- Rear Continuous Zoom
- Preview 연결
- Recording 시작
- Recording 종료
- 선택한 Maximum Duration 적용
- Device / Project / UI / Video Presentation Orientation 정보 분리와 Recording Start Eligibility 처리
- Front Camera Mirroring Transform Ownership 유지
- Session Interruption 처리
- Recording 결과 반환

MVP Camera Capability는 Rear 1× Wide, Front Camera, Rear Continuous Zoom과 Idle 상태의 Front / Rear Switching으로 제한한다.

0.5× Ultra Wide, Telephoto, 사용자 Lens Selector, Front Camera Zoom, Dual Camera와 Recording 중 Front / Rear Switching은 MVP Camera Capability에 포함하지 않는다.

Camera Permission이 없거나 Required Capture Device가 unavailable하면 Typed Failure를 반환할 수 있어야 하며 부분적으로 Direct Recording을 시작하지 않는다(Microphone Permission이 없으면 무음으로 기록한다 — ADR-033).

---

## 27. Camera Capture Profile

Mellow MVP의 기본 Camera Capture Profile은 다음과 같다.

- 1080p
- 30 fps

Mellow Camera에서 4K 촬영 옵션을 MVP에서 제공하지 않는다.

Mellow Camera에서 60 fps 선택 옵션을 MVP에서 제공하지 않는다.

사용자가 촬영 Resolution이나 Frame Rate를 매번 설정하도록 하지 않는다.

Mellow는 Camera Configuration보다 기록 경험의 단순함을 우선한다.

Rear Camera Capture Device는 기본 1× Wide Camera를 사용한다.

Rear Continuous Zoom은 해당 Wide Camera가 지원하는 Zoom Capability 안에서 1× 이상으로 동작하고 Phase 3에서 승인한 Product Maximum Quality Limit을 넘지 않도록 Clamp한다.

Device가 보고하는 이론적 Maximum Zoom Factor를 Product Maximum으로 자동 채택하지 않는다.

정확한 Capture Device Discovery와 Zoom API는 이 문서에서 고정하지 않으며 기대한 Capability가 없거나 사용할 수 없으면 Typed Failure로 처리한다.

---

## 28. Camera Threading

`AVCaptureSession`의 구성, Start, Stop, Input 변경을 SwiftUI Main Thread에서 직접 수행하지 않는다.

Camera Session 관련 작업은 안전한 Serial Execution Context에서 처리한다.

Rear Zoom 변경은 Camera Configuration State Change와 같은 안전한 실행 경계에서 직렬화한다.

구체적인 Actor / Queue / Lock Type은 이 문서에서 강제하지 않는다.

SwiftUI State Update만 Main Actor에서 수행한다.

Camera Configuration이 UI Rendering을 Block하지 않도록 한다.

---

## 29. Camera Preview

Camera Preview는 AVFoundation Preview Layer를 SwiftUI에 Bridge하여 구성한다.

SwiftUI View의 `body` 재평가가 Capture Session을 새로 생성하지 않아야 한다.

Camera Session Lifecycle과 SwiftUI Rendering Lifecycle을 분리한다.

Rear Preview는 Recording 전 Continuous Zoom 상태를 반영할 수 있어야 한다.

Front Preview는 Mirrored Appearance를 사용하며 저장된 Direct-recorded Front Clip과 사용자-visible Framing이 일치해야 한다.

---

## 30. Video Recording

MVP Recording은 `AVCaptureMovieFileOutput`을 우선 사용한다.

ADR-033에 따라 Direct Camera Recording은 Project와 분리된다. 결과는 App-owned Temporary Staging File에 기록되고 Finalize / 검증(`1.0s <= duration <= selected maximum`, Playability) 후 Photos Add 권한으로 사용자 Photos Library에 저장되며 저장 성공 후 Staging File을 삭제한다. Recording은 VlogProject나 Clip Metadata를 만들지 않으며 Project-owned Media로 Materialize하지 않는다.

Recording State는 `idle → preparing → recording → finishing → savingToPhotos → idle`이고 실패 시 `failed / cleanup → idle`이다. Photos Save 실패는 성공 Capture가 아니며 Staging Asset은 명시적 Recovery Policy에 따라 보존 / 정리한다. Background / Interruption은 즉시 정지 / Finalize하고 1.0초 규칙으로 저장 또는 폐기하며, Hard Crash 이후에는 다음 실행에서 Best-effort Staging Recovery만 수행한다.

Recording 중에는 Duration Picker, Flip, Projects와 Navigation을 잠그고 Shutter만 Manual Stop으로 유지한다.

현재 MVP에는 실시간 Filter 또는 Frame-by-frame Video Processing 요구사항이 없다.

따라서 초기부터 `AVCaptureVideoDataOutput`과 `AVAssetWriter`를 이용한 Custom Recording Engine을 만들지 않는다.

향후 실시간 Video Look 또는 Camera Filter가 실제 제품 요구사항이 되면 Recording Pipeline 교체를 별도로 검토한다.

Rear Continuous Zoom은 Capture-time Camera Behavior이며 Preview와 Active Recording에서 같은 Rear Camera의 Field of View를 변경한다.

Active Recording 중 Zoom 변경은 동일 Clip과 Media Operation Identity 안에서 이어지며 Recording을 Stop / Restart하거나 Clip Boundary를 만들거나 선택한 최대 Duration Timer를 Reset하거나 Project Orientation을 변경하지 않는다.

Recording 중 Zoom을 이유로 Capture Session 전체를 불필요하게 재구성하는 설계를 기본으로 하지 않는다.

Capture Zoom은 Phase 7 Editing Framing과 별개의 책임이다.

Capture Zoom은 실제 촬영 결과에 반영되며 이후 Metadata Framing으로 Zoom 이전의 전체 1× Field of View를 복원할 수 있다고 보장하지 않는다.

Editing Framing은 기존 Working Media 영역 안에서 Metadata 기반 Fill + Crop / Position / Scale을 적용하며 ADR-022의 Non-destructive Framing 계약을 유지한다.

---

## 31. Selected Maximum Recording Duration

선택한 최대 Recording Duration 제한은 UI Timer에만 의존하지 않는다.

Capture Pipeline 자체에서도 선택한 Maximum Duration을 강제하며 Domain의 전체 Clip 상한 5초도 준수한다.

Camera는 `1s / 2s / 3s / 4s / 5s` 최대 Recording Duration을 제공하고 기본 선택은 `3s`다.

선택은 Camera / Capture-level 설정으로 Clip 사이에 변경할 수 있으며 Project-level 불변 속성이 아니다.

Preset은 정확한 Output 길이를 강제하지 않으며 3s 선택 후 1.4초 수동 종료가 가능하다.

ADR-033에 따라 Direct Capture의 최소 길이는 1.0초이며 Manual Stop / Interruption / Background로 1초 미만에 끝난 Capture는 폐기한다. Encoder / Timestamp Tolerance는 제품 규칙을 바꾸지 않는다.

Project Orientation은 기존 Project-level 불변 속성으로 유지한다.

사용자는 선택한 최대 Duration 이전 언제든 Recording을 직접 종료할 수 있다.

Recording이 선택한 최대 Duration에 도달하면 정상적인 Recording Completion Flow를 통해 자동 종료한다.

Progress Ring은 실제 제한을 결정하는 Source가 아니라 사용자에게 Recording 상태를 표현하는 UI다.

---

## 32. Recording Progress

UI Recording Progress는 Capture Pipeline이 보고하는 실제 기록된 Media Time을 선택한 최대 Duration으로 나눈 값이다.

별도의 Wall Clock이나 UI Timer에 의존하지 않는다.

Progress Animation과 실제 Recording Stop Policy를 분리한다.

---

## 33. Camera Switching

Front Camera와 Rear Camera는 Recording이 진행 중이지 않을 때만 전환할 수 있다.

Recording 중에는 Camera Switch Operation을 허용하지 않는다.

Camera Input 교체가 실패할 경우 가능한 한 기존 유효한 Camera Configuration을 유지한다.

Rear Continuous Zoom은 다른 Camera 또는 물리 Lens로 전환하는 의미가 아니며 Recording 중 Zoom을 Camera Switching으로 처리하지 않는다.

---

## 34. Device Orientation

Device Orientation과 Project Orientation을 서로 별도로 관리한다.

Architecture는 Device Rotation을 이유로 Project Orientation 값을 변경하지 않는다.

9:16 Project는 항상 Portrait Project로 유지한다.

16:9 Project는 항상 Landscape Project로 유지한다.

Capture Metadata와 Video Transform은 올바른 Orientation을 유지할 수 있도록 처리한다.

Orientation mismatch 상태는 Feature Layer에 전달하여 `DESIGN.md`에서 정의한 안내 UI를 표시할 수 있어야 한다.

Project Orientation은 영속적인 Project State이며 9:16 Portrait 또는 16:9 Landscape로 Project Lifetime 동안 고정한다.

Device Orientation은 Recording Start Eligibility에 사용하는 일시적인 Physical State이며 UI Orientation, Video Connection Orientation과 Track Presentation Transform을 같은 값으로 취급하지 않는다.

Portrait Project는 Portrait Posture에서, Landscape Project는 Landscape Left 또는 Landscape Right에서 새 Recording을 시작할 수 있다. (V1 Capture는 Portrait만 제공하며 Landscape 부분은 Post-V1 복원 계획이다 — ADR-032.)

Face Up, Face Down, Unknown 또는 안정적으로 판단할 수 없는 Orientation은 Recording Start에 충분한 Evidence가 아니다. (ADR-033 Amendment 3, 2026-12-21: Face Up / Face Down은 이번 Camera 방문에서 확정된 방향이 없는 거의 수평 자세(θ > 80°에서 진입, 75° 이하에서 해제)만 뜻한다. 앞뒤 기울기 자체는 새 Recording 시작을 막지 않으며, 확정된 Portrait는 거의 수평까지 숙이거나 올려도 유지된다.) `GravityPostureClassifier`는 θ ≤ 75°(거의 수평 상태가 아니면 80°까지)에서만 φ로 방향을 판정하고, 거의 수평 구간에서는 `current`가 Definite이면 그대로 돌려준다.

Record Request는 Camera / Photos Add Authorization과 Capability, 저장 공간 및 Orientation Eligibility를 확인한 뒤 Media Writing을 시작해야 한다(Microphone과 Project Validity는 조건이 아니다 — ADR-033).

Orientation이 유효하지 않으면 Committed Recording Operation, Recording Progress와 선택한 최대 Duration Timer를 시작하지 않는다.

Recording 시작 후 Device Orientation이 변경되어도 현재 Recording을 자동 Stop / Restart하거나 새 Clip을 만들거나 Project Orientation / Clip Aspect Ratio를 변경하지 않는다.

Mid-record Rotation만으로 Active Rear Zoom Factor를 Reset하지 않고 현재 Clip의 Presentation Orientation은 Recording 시작 시의 Project Orientation 계약을 유지한다.

ADR-033에 따라 `A Mellow V1 Camera clip is Portrait for its entire recording lifetime.` Recording 시작 시 Clip Orientation이 Portrait으로 확정되며 이후 Landscape / Face Up / Face Down / Unknown / Unstable 자세 변경은 Stop / Restart / Orientation 변경을 일으키지 않고 Active Recording 중 `Rotate your iPhone` 차단 상태를 표시하지 않는다. Recording 종료 직후 자세를 재평가하여 다음 Recording의 Readiness를 결정한다.

Recording 종료 후 다음 Record Request 전에 Orientation Eligibility를 다시 확인한다.

Landscape Left와 Landscape Right에서 생성된 Clip 모두 뒤집히거나 180° 잘못 회전되지 않도록 Capture Metadata, Connection Orientation과 Presentation Transform을 올바르게 정규화한다. (Post-V1 복원 계획 — ADR-032.)

정확한 Orientation Detection API, Threshold, Debounce와 Sensor-to-video Mapping은 구현 및 iPhone 12 검증 대상으로 남긴다.

---

## 35. Front Camera Mirroring

Front Camera Preview는 Mirrored Appearance를 사용한다.

Mellow에서 직접 촬영하고 Commit한 Front Clip은 이후 Preview, Editing과 Export에서도 촬영 중 사용자가 본 Mirrored Framing과 동일한 사용자-visible Appearance를 유지한다.

Preview Transform, Capture / Working Media Transform과 Composition Transform 사이에 Double-mirroring 또는 Accidental Un-mirroring이 발생하지 않도록 하나의 명확한 Transform Ownership을 정의해야 한다.

구현은 Capture Connection Mirroring, Transform Metadata, Normalization 또는 Composition Transform 중 하나의 특정 방식을 이 문서에서 강제하지 않지만 Shared Preview / Export Composition 계약과 일치해야 한다.

Front Camera Zoom과 Mirror Toggle은 MVP에 포함하지 않는다.

Photos Import Source에는 Front Camera Mirroring 정책을 소급 적용하지 않고 Source의 원래 Presentation을 기준으로 처리한다.

---

## 36. Video Import Architecture

Photos Import는 가능한 한 SwiftUI의 System Photos Picker를 우선 사용한다.

사용자가 명시적으로 선택한 Video에만 접근하는 방향을 사용한다.

Photos Library 전체에 대한 불필요한 Read Permission을 요구하지 않는다.

Import 과정에서 SwiftUI View가 직접 File Processing을 수행하지 않는다.

Import Media는 `Core/Projects/Import`의 `ImportSelectionPreflight` · `ImportAttemptCoordinator` · `ImportRetryController`와 `PhotosVideoSelector`가 처리하고 Feature Layer는 `ImportOperationPresenter`로 표시한다(`VideoImportService`라는 이름의 Type은 없다).

---

## 37. Imported Video Duration

ADR-042에 따라 Photos에서 Import하는 원본 Video는 **전체 Duration**이 `1.0s <= sourceDuration <= 5.0s`(양 끝 포함)일 때만 받아들인다.

1.0초 미만 원본 Video는 Import하지 않는다. 원본 Source Reference 유지는 존재하지 않는다. (ADR-058 이전 기록: 5.0초 초과 원본도 Import하지 않았고 Segment Selection UI가 없었다. ADR-058 이후의 Long-source 구간 계약은 아래 `Long Source Range Import (ADR-058)`을 따른다.)

범위 안의 원본 Video는 전체가 하나의 Clip이 되며 정확히 1.0초 / 5.0초와 1.3초, 2.7초, 4.5초처럼 정수가 아닌 길이도 허용되고 Camera Preset에 맞출 필요가 없다. 0.4초 / 0.8초 같은 1.0초 미만은 Below-minimum 거부, 5.0초 초과는 Above-maximum 거부, 0 이하 / 읽을 수 없음은 Invalid Media다. ~~Product 경계는 정확히 1.0초 / 5.0초이며 현재 구현의 1-frame Quantization 허용치 / 5초 Clamp는 구현 세부사항으로 Phase 6 Technical Gate에서 경계 비교 정책을 검증한다.~~ — **ADR-042 + ADR-045 §1 / §11로 해소:** Source Eligibility는 정확한 Rational(`MediaTime`) 비교로 `1.0 s ≤ source duration ≤ 5.0 s`(양 끝 포함)를 판정하고 Frame 기반 허용치를 적용하지 않는다. 현재 Phase 5 Validator의 1-frame 허용치 / 5초 Clamp는 Phase 6 Preflight로 대체될 기존 구현 동작이며 Product 규칙이 아니다. ADR-045 §7의 출력 Duration 허용 범위는 Normalization 출력 Validation 규칙으로 Source Eligibility와 별개다.

구현 상태: 5.0초 초과 거부(`.tooLong`)는 Phase 5가 구현했다. 1.0초 미만 거부는 아직 구현되지 않았으며(`Phase5ReadyMediaValidator`는 `0 < d`만 검사) Phase 6 구현 요구사항이다. — **구현 상태(2026-10-02):** 정확한 `1.0 s ≤ duration ≤ 5.0 s` 판정은 Phase 6 `ImportPreflightClassifier`(`efbcff9`)와 `ImportSelectionPreflight`(`c570d5b`) 구성요소에 구현되었으나 아직 Select Clips / Editor Add / Replace 흐름에 연결되지 않았으므로 현재 사용자 흐름은 여전히 `Phase5ReadyMediaValidator`를 사용한다. (2026-11-23 문서 대조: Production 세 경로는 2026-10-06부터 `ImportSelectionPreflight`를 사용하며(`f61e66b` · `a38817d`) `Phase5ReadyMediaValidator`는 Phase 6 서비스가 없는 Test 전용 구성에만 남아 있다.)

System PhotosPicker는 Duration으로 항목을 미리 숨기지 못하므로 사용자가 5초 초과 Video를 탭할 수 있다. Mellow는 Broad Photos Read 권한 없이 선택 File을 전송받은 뒤 Metadata Validation에서 해당 항목을 거부하고(5.0초 초과: `requires import preparation(.tooLong)`, `영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`; 1.0초 미만: Phase 6이 추가할 Below-minimum 결과, Copy는 `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.` — ADR-042 Revision 2) Materialize / Normalize / Persist / Append / Replace / Commit 어느 것도 하지 않는다. Select Clips / Add / Replace 세 경로가 같은 Validator를 사용한다(Phase 5 STEP 6 / 11 / 13 구현). (2026-11-23 문서 대조: 지금은 세 경로 모두 Phase 6 Preflight가 판정하며 5.0초 초과와 1.0초 미만 거부가 모두 Production에서 동작한다.)

---

## 38. Imported Media Processing

Imported Video는 사용자가 Clip 추가를 확정한 후 Project-owned Media로 Materialize하는 방향을 사용한다.

4K Source Video가 선택된 경우에도 전체 4K Video를 Draft Storage에 그대로 복사하는 것을 기본 동작으로 하지 않는다.

Duration Eligibility(37절)를 통과한 5초 이하 Source 전체를 기준으로 Mellow Working Media를 생성한다. Normalization은 Eligibility 검사 이후에만 시작한다.

Imported Working Media는 ADR-022의 1080p-class / 30 fps / SDR 기준으로 정규화한다.

이 과정에서 Photos의 원본 Video는 변경하지 않는다.

Import는 25절의 공통 Media Commit Lifecycle을 사용하며 Source Validation과 Normalized Output의 Final Validation을 구별한다.

Normalization 실패 시 Valid Source / Staging Media를 보존하고 Materialization 이후 Metadata Persistence 실패 시 Recovery Candidate로 유지한다.

이 보존 계약은 진행 중이거나 복구 가능한 Import를 위한 것이며 Commit 이후 원본 Source Reference는 유지하지 않고 Re-trim은 Project-owned Working Media 범위 안에서만 가능하다(40절, ADR-042).

### Source, Working Media and Project Output

| Layer | Ownership and Contract |
| --- | --- |
| Source Media | Photos가 소유한 원본이며 SDR / HDR / Dolby Vision, 4K / High-resolution 및 30 fps 초과 Source를 포함할 수 있고 Mellow가 수정하거나 삭제하지 않는다. |
| Project-owned Working Media | 5초 이하 전체 Source를 기반으로 Mellow Project가 소유하며 1080p-class / 30 fps / SDR을 기준으로 하고 이후 Framing 가능한 Source Content를 보존하며 Project Crop을 bake-in하지 않는다. |
| Project Output / Export | 고정된 Project Orientation에 따라 Portrait 9:16은 1080 × 1920, Landscape 16:9는 1920 × 1080이며 30 fps / SDR로 출력하고 Trim / Framing / Transform / Order를 Composition에서 적용한다. |

### Spatial Normalization Contract

Normalization standardizes media characteristics, but does not commit the user's project framing.

- Source의 Presentation Aspect Ratio를 불필요하게 파괴하지 않는다.
- Project 9:16 또는 16:9 Fill + Crop을 Normalization Output에 bake-in하지 않는다.
- 이후 사용자가 Framing에 사용할 수 있는 Source의 유효 화면 영역을 보존한다.
- Codec Alignment 등을 위한 기술적 Padding이 필요하더라도 사용자-visible Framing 영역을 임의로 제거하지 않는다. — **ADR-047 Revision 1(2026-10-01):** V1 Working Media는 짝수 정렬을 위해 Padding · Letterbox · Pillarbox를 쓰지 않는다; 전체 Presentation Frame을 계획된 짝수 Raster로 축별 Resample한다(영향받는 변당 최대 1 출력 Pixel의 Parity Quantization).
- Source Rotation / Presentation Transform을 올바르게 해석한다.
- Working Representation은 이후 Framing Metadata를 적용할 수 있어야 한다.

비율이 다른 Portrait Source(예: 4:3 Portrait)를 9:16 Project에 가져온다는 이유로 Import 때 중앙 9:16 영역만 잘라 저장하지 않으며 이후 Framing에 필요한 Source 영역을 유지한다. (ADR-043 Revision 1: 16:9 Landscape나 1:1 Square Source는 V1 Import 대상이 아니므로 이전의 "16:9 Source → 9:16 Project" 예시는 적용되지 않는다.)

실제 Crop Region, Position과 Scale은 Editing Metadata로 유지하고 Preview / Export Composition에서 적용한다.

Trim / Fill + Crop / Framing은 가능한 한 Metadata 기반 비파괴 Editing으로 유지하며 일반 편집 때마다 Working Media를 다시 인코딩하지 않는다.

### Color and Frame Rate Validation

SDR, HDR 및 Dolby Vision Source 모두 승인된 SDR Working Pipeline으로 진입하며 HDR Metadata 보존을 성공 조건으로 요구하지 않는다.

Final Working Media 등록 전 SDR 변환 결과, 30 fps 기준, 승인된 1080p-class Working Target, Presentation Aspect Ratio / Transform 및 Framing 영역 보존을 검증한다. **ADR-048 Revision 2(2026-10-02):** 30 fps 기준은 정확한 Presentation-time Grid(0 시작, 모든 인접 간격이 `1/30`보다 빠르지 않은 계획 Frame Duration `d`와 정확히 같음, 정확한 `E`에서 끝나는 짧은 마지막 Sample 허용)로 검증하며 `nominalFrameRate`나 `sampleCount / duration` 같은 평균 Rate는 진단용이고 30 또는 30.5를 넘는다는 이유만으로 출력을 거부하지 않는다.

심각한 Highlight Clipping, 잘못된 색 변환, Orientation 손상 또는 Incomplete Normalization Output 등 명백한 변환 실패를 정상 Working Media로 등록하지 않는다.

실패 시 ADR-020의 Valid Source / Recovery Candidate 보존 계약을 따르며 Cancellation과 Deleted Target / Active Usage는 ADR-021의 경계를 그대로 적용한다.

### Long Source Range Import (ADR-058, 2026-12-18)

- **Preflight:** `ImportPreflightClassifier`는 5.0초 초과를 거부하지 않고 `segment` Normalization 이유를 항상 마지막에 붙인다(`ImportPreflightPolicy.requiresSegment`). 다른 Gate의 순서와 결과는 그대로이고 길이 비교는 정확한 `MediaTime`이다.
- **구간 Model:** `ImportSourceSegment`(start, duration; `0 ≤ start`, `1 ≤ duration ≤ 5`, `start + duration ≤ source`)가 확인된 구간이다. `ImportAcceptedItem.selecting(_:)`은 구간을 붙이고 `sourceDuration`을 구간 길이로 바꾸며 원본 길이는 `fullSourceDuration`으로 남긴다. 구간이 없는 긴 항목(`requiresRangeSelection`)으로 계획을 만들면 `segmentMismatch`로 실패한다.
- **구간 단계:** Select Clips(`ProjectsEntryModel`)와 Add / Replace(`ProjectEditorModel`)가 Preflight 뒤, 계획 · Estimate · Preparation 전에 `ImportRangeSelectionSession`(@MainActor @Observable)을 띄우고 결과를 기다린다. `ImportRangeResolution.apply`가 확인된 구간을 붙이고 건너뛴 항목을 뺀다; 취소나 Route 제거는 Workspace를 버리고 아무것도 바꾸지 않는다. Session의 `segment(start:end:in:)`은 1/600초 단위로 바꾸고 원본 끝에 닿은 구간은 정확히 원본 끝에서 끝나게 한다.
- **화면 Infrastructure:** `ImportRangeSelectionView`는 View만 가지며 재생은 `RangePreviewController`(기존 `PreviewPlaybackEngine`의 `loadSource`로 원본 하나를 재생, 구간 끝에서 처음으로), Filmstrip 이미지는 `RangeThumbnailStore`가 맡는다. Main Actor에서 Decode하지 않는다.
- **Filmstrip Store(2026-12-18 개정):** View는 칸마다 요청하지 않고 원본 ID · URL · 길이 · 보이는 칸 · 선택 구간을 한 번에 `update(Demand)`로 넘긴다; Store가 원본 ID + 칸 번호를 Key로 Queue(구간 안, 가운데 가까운 순)를 만들고 활동 상태(대기 2 · 재생 1 · 끄는 중 0)만큼만 `RangeFrameGenerating`으로 생성한다; 요청마다 Token이 있어 취소 · 다른 원본의 늦은 결과는 저장하지 않는다; 칸 시간 범위의 허용 오차로 요청하고 돌아온 실제 시각이 칸 밖이면 정확한 Frame으로 다시 뽑는다; 실패는 최대 3번 다시 시도하고 그 뒤에는 실패 표시(끄기가 끝나면 보이는 칸을 다시 시도); 최대 108×192, LRU 80장.
- **구간 미리보기(2026-12-18 개정):** `RangePreviewController`는 `interactive`(구간 안쪽으로만 최대 0.5초 허용 오차) / `exact` Seek을 구분하고 한 번에 하나만 보내며 기다리는 요청은 최신 것만 남긴다; 완료는 원본 세대와 요청이 같을 때만 반영한다; 이미 정확히 보이는 위치면 재생 전 Seek을 건너뛴다. `PreviewPlaybackEngine`에는 허용 오차 Seek과 `automaticallyWaitsToMinimizeStalling` 설정이 추가되었으나 Editor 재생은 쓰지 않는다.
- **DEBUG 측정:** `RangePerfTrace`(`-rangePerfTrace`, `tmp`의 JSONL, 최대 50,000줄, 파일 이름 · 경로 · 기기 정보 없음)와 `RangeFrameProbe`(AVPlayerItemVideoOutput과 Display Link로 새 Frame이 화면 주기에 나타난 시각을 간접 측정); Release Build에는 들어가지 않는다.
- **계획:** `WorkingMediaNormalizationPlan`은 구간 시작(`segmentStart`)과 구간 길이(`sourceDuration`)를 가지며 Fast-path 복사는 없다. 구간이 있으면 AAC Passthrough 대신 ADR-048 AAC-LC Transcode 설정을 쓴다.
- **Normalizer:** Video Reader는 `[S − min(S, 1 s), S + D]`를 읽고 Cadence Planner가 구간 시작에 보이던 Frame부터 원본 Frame 시각으로 그리며, 모든 Sample Timing을 `−S`만큼 옮겨 Output Timeline이 0에서 시작한다. Audio Reader는 `[S, S + D]`만 Decode해 같은 만큼 옮긴 뒤 Encode한다. 재검증은 원본 Facts와 `segmentStart`로 구간을 다시 만들어 계획과 비교한다.
- **Metadata:** Clip의 `trimDuration`과 Editable End는 구간 길이, `sourceDuration`은 기존대로 검증된 출력 파일 길이다. 원본 경로와 원본 길이는 저장하지 않는다; Schema 변경은 없다.

### Import Preparation Operation Lifecycle (ADR-042 Revision 4)

Select Clips / Editor Add / Replace의 Photos Import는 다음 순서를 따른다(2026-10-06 Production 연결 — `f61e66b` · `a38817d`; 정확한 Copy는 ADR-042 Revision 4 / DESIGN 15절).

1. **Preflight 분류:** 선택 항목마다 전체 Source Duration Eligibility(ADR-042), Readable / Video / Protected, Source Container Eligibility(ADR-044: 신뢰성 있는 Media / Container Inspection — 실제 File Type / Brand — 으로 QuickTime Movie만 Container-eligible, MP4 / ISO BMFF / 기타 / Unknown은 Unsupported; 확장자만으로 판정 금지; H.264 / HEVC 모두 가능), Video Codec Family Eligibility(ADR-046: Format Description Media Subtype 기준 H.264 `avc1` / `avc3` 또는 HEVC `hvc1` / `hev1`만; ProRes / ProRes RAW / MJPEG / 기타 / Unknown은 Unsupported — Container 다음 · Orientation 이전, Codec Family는 Normalization 사유 아님), Presentation Orientation(ADR-043 Revision 1: `naturalSize`에 `preferredTransform`을 적용한 Presentation Geometry에서 `presentationHeight > presentationWidth`일 때만 Eligible; Landscape(`<`)와 Square(`==`)는 Non-portrait Presentation = V1 미지원; 자연 크기 1920×1080 + 90° Transform = Portrait, Mirroring은 Orientation을 바꾸지 않음; naturalSize 단독 판정 금지), Preflight에서 신뢰성 있게 판별되는 Malformed / Unreadable / Unsupported 여부를 검사하고 Portrait 항목에 대해 Phase-5-ready / Normalization-required를 판정한다. **ADR-048(2026-09-30):** Orientation 다음 · Normalization 사유 이전에 Working-raster Feasibility(ADR-047 알고리즘의 짝수 정렬 출력이 `outputHeight > outputWidth`여야 함; 예: 1080×1081 → 1080×1080은 거부)와 Audio Facts 신뢰성(Audio Track이 있으면 Format / Sample Rate / Channel을 신뢰성 있게 검사할 수 있어야 하고 Facts가 모순되지 않아야 함)을 검사하며 둘 다 기존 Invalid / Unsupported 범주다. Canonical 순서: Duration → Readable / Video / Protected → Container → Codec Family → Orientation → Working-raster Feasibility → Audio Facts → Normalization 사유(HDR → Frame Rate → Raster → Audio Transcode). **ADR-049(2026-10-01):** Inspector는 첫 번째 지원 Video Format Description에서 Encoded Raster · Clean-aperture 사각형(Encoded Sample 좌표의 원점과 크기) · Pixel Aspect Ratio · Full / Non-full Aperture 판정을 신뢰성 있게 수집하며(Clean-aperture Extension 부재 = Full; 표현 오차만 흡수하는 0.001 Sample 이하 허용 오차) Filename · 확장자 · Photos Metadata로 판정하지 않는다. Normalization 사유 다음에 Aperture / Tone-map 경로 호환성 단계를 둔다: 사유 없음 → Aperture와 무관하게 Fast-path Copy; 사유 있음 → Full Aperture는 ADR-045 §4 내장 Compositor 정규화, Non-full + 신뢰성 있는 SDR Rec.709(긍정적 709 / 709 / 709, HLG / PQ / Rec.2020 / Dolby Vision 없음; 10-bit여도 가능)는 Geometry 전용 정규화, Non-full + HDR / Wide-color / SDR 미증명 또는 신뢰할 수 없는 Aperture 증거는 기존 Invalid / Unsupported 범주 거부. 앞선 단계의 우선순위는 그대로이며 이 거부는 어떤 사유로도 뒤집히지 않는다. **ADR-049 Revision 1(2026-10-01):** 사유가 있는 항목은 경로 선택 전에 (1) 선택된 Video Track의 모든 관련 Video Format Description이 신뢰성 있는 Aperture 증거 · 같은 Full / Non-full 상태 · 하나의 Plan과 호환되는 Geometry, 그리고 Geometry 전용 경로에서는 Description마다 긍정적 SDR Rec.709 증명으로 합의해야 하고(첫 번째 Description만으로 판정하지 않음), (2) Preferred Transform이 Translation · 1/4 회전 · Mirroring · 유한하고 0이 아닌 축 정렬 Scale로만 이루어진 가역 Mapping이어야 한다(Shear · 임의 각도 회전 · 비유한 · 비가역은 거부). 실패는 같은 기존 Invalid / Unsupported 범주이며, 사유 없는 Fast-path 항목은 Aperture / Transform / Description 수 때문에 새로 거부되지 않는다. 이 Transform 경계는 ADR-043 Orientation 판정과 별개의 질문이다.
2. **제외 경계:** Duration-ineligible 항목, Non-portrait Presentation 항목, Preflight 판별 Invalid / Unsupported 항목(Unsupported Container 포함 · Working-raster Infeasible · 신뢰할 수 없거나 모순된 Audio Facts 포함(ADR-048); Normalization이 필요한 Non-full Clean Aperture의 HDR / Wide-color / SDR 미증명 Source 포함(ADR-049); 서로 독립적인 Preflight 분류)은 Per-item으로 제외되며 Remux / Container 변환 경로 없이 임시 / Project-owned Media를 만들지 않고 Workspace / Materialize / Normalize / Persist 어느 Transaction에도 들어가지 않는다. 남은 항목이 **Accepted Set**이고 Phase-5-ready와 Normalization-required 항목이 공존할 수 있다. Replace는 후보가 하나이며 Preflight 거부 시 기존 Clip / Media를 보존한다. (ADR-049 Revision 1: Normalization이 필요한 항목의 Description 불일치와 부적격 Normalization Transform도 같은 기존 Invalid / Unsupported 제외다.)
3. **Storage Preflight:** Accepted Set의 Materialization / Normalization을 시작하기 전에 Estimated Required Space + Safety Reserve를 검사한다(62절). 부족하면 어떤 Media도 생성하지 않고 Project를 변경하지 않는다. Formula / Reserve / Free-space API / Race 처리는 Technical Gate다. (2026-11-23 문서 대조: Formula와 Reserve는 ADR-050 050-A / 050-B / 050-C로 승인 · 연결되었고 Free-space API · 신선도 · Race 처리만 미결이다 — ROADMAP Phase 6 "Pending Technical Gate".)
4. **Preparation Operation:** Accepted Set에 Normalization-required 항목이 있으면 자동으로 하나의 취소 가능한 Preparation Operation을 시작하고(Feature Layer는 Blocking Sheet와 `current/total` Progress를 표시) Workspace 안에서 Materialize / Normalize한다. 전부 Phase-5-ready이면 기존 Copy 경로만 사용한다.
5. **취소:** Cooperative Cancellation 요청 후 그 Operation이 만든 임시 / 부분 생성 파일을 모두 제거하고 Project / Clip Metadata를 변경하지 않는다(Replace 기존 Clip 보존). ADR-021의 Active Usage 원칙에 따라 실제 Release 이후 정리한다. 구체적 API는 Technical Gate다.
6. **Runtime 실패 Rollback:** Accepted Set 중 하나라도 Preparation / Materialization / Normalization / Persist에 실패하면 Operation 전체가 실패다 — 성공한 부분 집합을 Commit하지 않고 임시 / 부분 파일을 제거하며 Project는 무변경(Select Clips 미생성)이다. Preflight Invalidity(Per-item 제외)와 Runtime 실패(Operation 전체 실패)는 구분되며 Runtime 실패를 Per-item 제외로 바꾸지 않는다. Relaunch를 넘는 Recovery 깊이 / Durable Operation Identity는 Technical Gate다.
7. **Retry 범위:** Retry는 같은 Accepted Set Operation을 Live Operation / Session 안에서 Source Handle이 여전히 유효할 때만 다시 시도하며, Source 접근이 무효이면 Mutation 없이 안전하게 실패한다. Broad Photos 권한을 도입하지 않는다. Source-handle 유지 메커니즘은 Technical Gate다.
8. **Commit:** 성공 시 Accepted Set 전체를 ADR-020 / ADR-037 계약으로 Atomic Commit한다(Materialize → Project State → Persist → Read-back). Replace는 완전 성공 시에만 Media / Metadata를 Atomic하게 교체한다. — **ADR-050 분류 규칙 승인(2026-10-02)에 따른 개정:** Save가 성공한 뒤의 Read-back 실패 · 불일치는 Commit 전 실패가 아니라 "Commit됨 · 확인 안 됨"이며 참조 가능 Media를 보존하고 Rollback하지 않는다; Save 오류는 다시 읽은 상태로 분류한다(ADR-050 050-D D8.0). 순수 분류기만 구현되었고 현재 Production 코드는 아직 이 문구의 이전 동작이며 연결은 Pending이다. (2026-11-23 문서 대조: 분류 규칙은 Select Clips(`56ebd68`) · Editor(`8e06ece`)와 Phase 6 경로(`f61e66b` · `a38817d`)에 연결되어 Production 동작이 되었다.)
9. **안내 우선순위:** 완료된 Operation당 통합 제외 안내 최대 1회; 취소 / 실패가 우선하며 완료되지 않은 Operation에 제외 성공 안내를 표시하지 않는다.

### Technical Gate Before Phase 6 Normalization

다음 항목은 아직 Pending이며 Phase 6 Definition of Ready / Decision Gate에서 사용자 승인을 받아야 한다.

- Working Media Codec
- Working Media Container
- 정확한 SDR Color Profile / Tagging
- Low-resolution Source Upscaling Policy
- 1080p-class Working Media의 정확한 Raster Dimension Rule

이 Gate가 해결되기 전에는 실제 Normalization Pipeline 구현을 시작하지 않는다. — **ADR-045(2026-09-18):** Working Media Codec / Container / SDR Tagging / Raster Scale-down Rule / Tone-mapping 메커니즘은 확정되었다(Phase 6 Production 구현은 미완 — **구현 상태(2026-10-02):** Normalization 구성요소는 Step 4A `75c2cb9` · Step 4B `da1f337`로 구현 · 검증되었고 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현). — **ADR-047(2026-09-18):** Upscaling Policy(No Upscaling)와 Recovery 깊이(No Resume)도 확정되었다. Storage Formula / Reserve는 여전히 Pending. (2026-11-23 문서 대조: Normalization은 사용자 Import 흐름에 연결되었고(`f61e66b` · `a38817d`) Storage Formula와 Reserve는 ADR-050으로 승인 · 연결되었다; 남은 미결은 Free-space API · 신선도 · Race 처리다.)

**Canonical Raster Rule(ADR-045 + ADR-047):** Portrait Presentation Raster `(width, height)`에 대해 `scale = min(1.0, 1080 / width, 1920 / height)`, 출력은 `(width × scale, height × scale)`을 각 변 짝수로 내림한 크기다. Source를 절대 확대하지 않으며 Envelope 안의 Source는 Presentation 크기를 유지하고(720×1280 → 720×1280, 1080×1440 → 1080×1440, 1080×1920 → 1080×1920), 초과 Source만 비율을 보존하며 축소한다(2160×3840 → 1080×1920, 1620×2160 → 1080×1440). 짝수 정렬은 변당 최대 1 Pixel 제거이며 Upscale · Crop · Aspect-fill이 아니다. **Render Geometry(ADR-047 Revision 1, 2026-10-01):** Renderer는 Source Presentation Frame 전체를 계획된 정확한 짝수 Raster에 Render하며 Source Content를 Crop하지 않고 Padding · Letterbox · Pillarbox · 합성 테두리를 넣지 않는다. 짝수 정렬로 홀수 계산 변이 1 Pixel 줄어든 경우에만 가로 · 세로축을 독립적으로 Resample할 수 있으며(예: 1080×1919 → 1080×1918, 2160×3842 → 1078×1920), 이는 영향받는 변당 최대 1 출력 Pixel의 제한된 Parity Quantization일 뿐 일반 Stretch 정책이나 사용자 Fill / Fit / Stretch 옵션이 아니다. 최소 출력 크기는 없다. Classifier의 Raster 사유는 초과 Raster에만 적용되며 HDR / >30 fps 사유로 정규화되는 저해상도 Source는 크기를 유지한 채 정규화된다. **ADR-048(2026-09-30):** 짝수 정렬 결과가 엄격한 Portrait이 아닌 Source는 Plan 단계가 아니라 Preflight의 Working-raster Feasibility 단계에서 기존 Invalid / Unsupported 범주로 거부되며 Accepted Set과 `WorkingMediaPlanBuilder`에 도달하지 않는다(Crop / Pad / 늘리기 / 2 Pixel 여백 우회 없음, Non-portrait으로 재정의하지 않음). **ADR-049(2026-10-01):** ADR-047 Revision 1이 보존하는 Presentation Frame은 Clean-aperture Presentation 사각형이다. Non-full Aperture SDR Rec.709 Source의 Geometry 전용 경로는 Clean Aperture 전체를 이 계획 Raster에 매핑하며(Crop · Padding · 검은 테두리 · Aperture 밖 번짐 없음) Step 4A Raster 계산이 유일한 크기 권위다.

**Interrupted-Normalization Recovery(ADR-047):** Normalization 도중 Process가 종료되면 재개하지 않는다(Checkpoint · Durable Resumable ID · Background Continuation 없음). Workspace UUID는 Ephemeral이며 Source 복사본과 모든 Normalization 출력은 Accepted Set 전체 준비 완료 + Durable Commit 경계 도달까지 Operation Workspace 소유다. Process 종료는 Append / Replace / Metadata 변경 / 부분 결과 노출을 만들지 않으며 Replace는 기존 Clip을 보존한다. 다음 시작의 STEP 12B Workspace Sweep이 버려진 Workspace와 부분 출력을 Idempotent하게 정리한다(Resumable Job Database 없음; Committed Media / Photos 원본 미삭제; Symlink / Containment 보호 유지). Phase 6 구현 요구: Normalizer의 중간 · 출력 파일은 Operation Workspace Directory 안에서만 생성하고 Materialize는 Accepted Set 전체 준비 뒤에만 시작한다. Foreground `취소`는 기존 Cancellation Token 경로로 즉시 정리하며, 시작 시 Sweep은 Process 종료의 Safety Net이다.

**Import / Preflight / Normalization 경계(ADR-045 §11, ADR-046 §8):** `ImportSourceInspector`(AVURLAsset → Facts, Video Codec FourCC / Family 포함) → `ImportPreflightClassifier`(순수 `Sendable`, Duration → Readable / Video / Protected → 실제 Container Brand → **Video Codec Family(H.264 / HEVC만)** → Presentation Orientation → **Working-raster Feasibility → Audio Facts 신뢰성(ADR-048)** → Normalization 사유(HDR → Frame Rate → Raster → Audio Transcode)의 독립 Verdict) → Fast-path Copy 또는 `WorkingMediaNormalizer` → `SDRWorkingMediaContract`(Normalization 출력에만 적용; Fast-path Copy는 Phase-5-ready 규칙으로 검증) → Commit. Spike 코드를 Rename / Copy하지 않고 이 Abstraction으로 재구현한다. **ADR-049(2026-10-01):** 준비 경로는 의미가 구분되는 `fastPathCopy` / `normalizeBuiltInToneMap` / `normalizeSDRApertureGeometry` / 거부(기존 Invalid / Unsupported) 중 하나로 결정적으로 정해지며(코드 이름은 달라도 됨) Classifier와 Plan이 일치해야 하고 Step 3은 Eligible 후보만 유지하며 Step 4B는 Plan / Source 불일치를 거부한다. 두 정규화 경로의 출력 Validation은 동일하고 Remux 경로는 없다. 다섯 번째 제외 범주나 새 안내는 없다. 이 경로 구분은 승인된 계약이며 아직 구현되지 않았다. **ADR-049 Revision 1:** 두 Normalization Engine은 같은 Transform 경계를 공유한다 — 내장 경로는 유효한 축 정렬 Scale을 Bake하고(Scale이 1이 아니라는 이유로 거부하지 않음) Geometry 전용 경로는 그 Scale을 Clean Aperture Mapping의 일부로 Rendering하며 Tone-mapping을 하지 않는다. Runtime Normalizer는 Reader / Writer 전에 Description 합의와 Transform Eligibility를 다시 확인하고 불일치 시 안전하게 실패한다. 아직 구현되지 않았다. — **구현 상태(2026-10-02):** 위 경로 구분, ADR-049 Revision 1의 Description 합의 · Transform 경계 · Runtime 재확인, ADR-048 Revision 1 / 2의 Cadence Grid · 정확한 출력 Validation은 Step 4B(`da1f337`)로 구현 · 검증되었다(iPhone 12 테스트 기기 `MellowTests` 693/693 · Debug / Release 기기 Build 성공 · 독립 Review 승인); 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현. (2026-10-05 갱신: Inspector는 ADR-050 050-A `S_audio`로 정규화 Passthrough와 같은 Track(`ImportAudioTrackSelection`, 정규화도 같은 함수를 쓴다)과 같은 읽기 범위의 압축 Sample 크기 합과 그 Track의 저장 Sample Data Byte를 함께 `audioPayload`로 기록하고(`S_audio` = 둘 중 큰 값, OA-4 명확화 2026-10-05; 하나라도 측정 불가 · 무효 = `.unavailable`, 취소 = 오류 전파), `ImportStorageEstimator.outputAudio(for:sourcePayload:)`가 계획의 Audio 전략을 Estimator 입력으로 바꾼다; 어떤 흐름에도 연결되지 않았다.) (2026-10-05 추가 갱신: `ImportStorageWorkSet`이 Accepted 항목과 실제 계획을 남은 작업이 드러나는 Estimator 입력으로 조합하고 작업별 Metadata(`ImportStorageOperation`)를 계산한다; 계산만이며 검사 경계에 연결되지 않았다.)

**Tone-mapping 메커니즘(ADR-045 §4):** `AVAssetReaderVideoCompositionOutput` + `AVMutableVideoComposition`(colorPrimaries / TransferFunction / YCbCrMatrix = ITU_R_709_2, renderSize = Bounding Box, Layer Instruction으로 Transform Bake) → AVFoundation 내장 Compositor가 8-bit 420 Video-range Rec.709 Pixel Buffer를 제공 → `AVAssetWriterInput`(H.264 High, `AVVideoColorPropertiesKey` 709 / 709 / 709, Identity Transform) 기록; Audio는 AAC Passthrough. **ADR-048(2026-09-30):** Audio 없음 → 출력 Audio 없음(무음 합성 없음); AAC(`aac `) → Passthrough(Normalization 사유 아님); 알려진 non-AAC → `audioTranscode` 사유로 AAC-LC 48 kHz, Mono 96 kbps / 2채널 이상 Stereo 128 kbps(2채널 초과는 명시적 Stereo Downmix) 변환. Audio-only Remux 경로는 없으며 `audioTranscode`만 있는 항목도 출력 전체가 이 Working Media 계약을 만족한다. 이는 Export Audio 결정이 아니다. 공개 메타데이터는 출력 형식과 HLG / PQ / Rec.2020 / Dolby Vision / MDCV / CLLI / AVE 신호 제거를 증명하지만 Tone-curve 품질은 증명하지 못하므로 기기 A/B가 Acceptance Evidence다. AmbientViewingEnvironment 단독은 HDR 판별 신호가 아니다. **ADR-049(2026-10-01):** 이 내장 Compositor 경로는 Normalization이 필요한 Full-aperture Source에만 쓰며 V1의 유일한 승인 Tone-mapping 메커니즘으로 유지된다. Custom Compositor 앞의 Framework HDR Pre-conversion은 대체로 승인되지 않았다(동등한 Tone-curve · Dolby Vision 증거와 새 기기 A/B 없음). 2026-10-01 기기 Probe에서 내장 Compositor는 Full Aperture의 네 경계를 보존했지만, 중앙 소수 원점 홀수 Aperture의 먼 경계 Sample을 잃고 마지막 행을 검게 남겼으며 Offset Aperture에서는 Aperture 밖 Pixel을 경계에 섞었다. 그래서 Non-full Aperture Source는 신뢰성 있는 SDR Rec.709일 때만 Tone-mapping 없는 Geometry 전용 Rendering으로 정규화하고, 그 밖에는 Preflight에서 거부한다.

**출력 Duration 허용 범위(ADR-045 §7):** 30 fps 재타이밍으로 `source duration <= output duration <= source duration + 1/30 s`를 허용하며 범위 밖은 Validation 실패다. **ADR-048 Revision 1(2026-10-01):** Writer Session은 정확한 정규화 종료 시각 `E`에서 끝나므로 마지막 Encoded Sample의 종단 Duration은 출력 Frame Duration보다 짧을 수 있으며, 마지막 Frame Interval을 채우려고 출력을 늘리지 않는다.

**Cancellation / Output Ownership(ADR-045 §8):** Idempotent Cancellation Token 하나를 사용자 취소와 내부 Trigger가 공유; `cancelReading` / `cancelWriting`; Partial Output 제거는 그 파일을 만든 Normalization Operation의 책임(반환 전 제거 + 제거 후 존재 재확인); `finishWriting` 이후 취소도 Publish 없음; 실패 경로도 같은 Cleanup Evidence를 남긴다; 진행률 최종값은 Operation Result가 직접 전달한다(UI State에서 읽지 않음).

**원본 획득 불변조건(ADR-045 §5):** `PhotosPicker` `preferredItemEncoding`은 `.current`여야 하며(`.automatic`은 HEVC / HDR 원본 대신 H.264 Rec.709 호환 Transcode를 전달), Operation 후 Source Byte / mtime 불변을 확인한다.

Variable Frame Rate 처리의 구체적인 Apple API 조합은 이 문서에서 강제하지 않으며(Metadata `minFrameDuration` 불일치는 VFR 증거가 아니다) 필요한 미결정 사항을 구현 전에 해결한다. **ADR-048(2026-09-30):** 출력 Frame Duration 유도는 확정되었다 — 유효한(수치이고 0보다 큰) `minFrameDuration` → `max(minFrameDuration, 1/30)`; 없으면 유한하고 0보다 큰 Nominal Frame Rate로 `max(1 / nominalFrameRate, 1/30)`; 둘 다 없으면 `1/30`. 이 Fallback은 새 Normalization 사유나 거부 사유가 아니며 어떤 출력도 30 fps를 초과하지 않는다. 구체적 API 조합과 Rational Timescale 선택은 여전히 구현 세부사항이다. **ADR-048 Revision 1(2026-10-01):** 정규화 출력 Video Sample Timing은 결정적인 Cadence Grid를 따른다 — `d = plan.outputFrameDuration`, Target `t_k = k × d`(`k = 0`부터, 정확한 Session 종료 `E`에 대해 `t_k < E`), 모든 Target에 정확히 한 Frame. 각 Target은 Presentation Time이 `t_k` 이하인 가장 최근 Rendering 결과 Frame(내장 경로는 승인된 AVFoundation Tone-mapping Composition, Geometry 전용 경로는 승인된 Geometry Renderer의 출력)을 쓰고, 새 Frame이 없으면 이전 Frame을 유지하며, 미래 Frame 선택 · 보간 · Blend · 움직임 합성은 없다; 첫 Target 이하에 Frame이 없으면 Typed 실패(검은 Lead-in 없음). Cadence Scheduler는 Renderer 출력과 Writer 사이의 순수 Timing 선택 단계이며 Tone Mapper나 Geometry Renderer가 아니다. Audio는 복제 · 보간 · 재타이밍하지 않고, Cadence Validator는 모든 인접 Video Presentation Time 차이가 정확히 `d`일 것을 계속 요구한다(`2d` 허용 없음). 근거: iPhone 12 테스트 기기에서 실제 iPhone HLG / Dolby Vision 촬영본의 `21/600` Source Interval에 대해 `AVAssetReaderVideoCompositionOutput`이 각 Sample을 다음 Grid 지점으로 올림하고 Grid 지점 하나를 내보내지 않음을 관찰했다(문서화된 API 보장으로 취급하지 않음). **ADR-048 Revision 2(2026-10-02):** 계획 Cadence(`d ≤` 30 fps), 실제 Sample Cadence(0 시작 정확한 Grid, 모든 인접 간격 정확히 `d`, 짧은 마지막 Sample 허용), 평균 / Metadata Rate(진단용, 짧은 마지막 Sample 때문에 30을 넘을 수 있음)를 구별한다. Output Validator는 빠진 Target · 중복 Timestamp · Grid 밖 Timestamp · `d`가 아닌 간격 · 미래 Frame 선택 · Duration 위반을 거부하고, 평균 / Metadata Rate만으로는 거부하지 않는다. 0 이하에 실제 Rendering Frame이 없는 Source(앞쪽 Empty Edit 등)는 Typed Runtime 정규화 실패이며 검은 Lead-in이나 미래 Frame 당김이 없다.

Working Media Codec / Container는 Phase 9의 Export Codec / Container와 별개로 결정할 수 있으며 자동으로 동일하게 설정하지 않는다.

---

## 39. Imported Media Ownership

Mellow Project에 정상적으로 추가된 Clip은 Photos 원본의 Runtime Availability에 의존하지 않아야 한다.

Project-owned Media 생성이 완료된 이후에는 사용자가 Photos 원본을 삭제하더라도 Mellow Draft에서 해당 Clip을 유지할 수 있어야 한다.

Draft를 삭제할 경우 Mellow가 소유한 Project Media만 삭제한다.

Photos 원본은 삭제하거나 수정하지 않는다.

---

## 40. Imported Clip Re-trim

ADR-042로 확정: Imported Clip의 Re-trim은 받아들여진 Project-owned Working Media(5초 이하 전체 Source, ADR-058 이후에는 가져온 구간) 범위 안에서만 가능하다.

원본 Source Reference를 유지하지 않으므로 원본 Source 범위로 다시 접근하는 Re-trim은 존재하지 않는다. Imported Clip과 Recorded Clip은 같은 Trim Model(41절)을 사용하며 `0 < trimDuration <= 5 seconds`, `trimStart + trimDuration <= sourceDuration`을 만족한다.

이전의 "Materialized Segment 내부 Re-trim vs 원본 Source 범위 Re-trim" Pending은 해소되었다(ADR-007 / ADR-022 Non-goals 참조).

---

## 41. Trim Model

Trim은 원본 Video File을 반복적으로 수정하는 방식으로 구현하지 않는다.

Clip은 Time Range Metadata를 가진다.

### Core Trim Properties

- `trimStart`
- `trimDuration`
- `editableEnd` (15절)

Trim 결과는 `0 < trimDuration <= 5 seconds`와 `trimStart + trimDuration <= editableEnd <= sourceDuration`을 만족한다(ADR-053).

Handle 위치는 그 Clip Working Media의 Frame 경계(`minFrameDuration`, 없으면 `nominalFrameRate`, 없으면 1/30초)와 `editableEnd`이며 선택 길이는 0.1초 이상이다(`ClipTrimPolicy`).

Trim 편집 중의 Preview는 그 Clip 하나를 `0 ..< editableEnd` 범위로 구성한 Shared Composition을 재생하고 `forwardPlaybackEndTime`으로 선택 끝에서 멈춘다; Handle 이동은 Seek만 하고 Composition을 다시 만들지 않는다.

Preview와 Export Pipeline은 해당 Time Range를 이용한다.

Trim은 Non-destructive 방식으로 유지한다.

---

## 42. Trim Precision

Trim Time은 반복적인 Floating-point Second 계산에 의존하지 않는다.

가능한 한 CoreMedia의 `CMTime` 의미를 유지한다.

Persistence에서는 `CMTime`을 안정적으로 저장 가능한 Primitive 값으로 변환한다.

예를 들어 Value와 Timescale을 저장하는 방식을 사용할 수 있다.

---

## 43. Framing Model

Imported Video와 Project Aspect Ratio가 다른 경우 사용자의 Framing 값을 Metadata로 저장한다.

Pixel 좌표보다 Normalized Coordinate를 우선한다.

### Candidate Values

- normalizedCenterX
- normalizedCenterY
- scale

MVP에서 Pinch Zoom을 지원하지 않는 경우 Scale은 Aspect Fill 기준값으로 제한할 수 있다.

ADR-055(2026-12-16): Pinch를 지원하며 `scale`은 Aspect Fill 대비 배율(1 이상, 최대 `Fill 폭 / 180 Source Pixel`)이고 `normalizedCenterX / Y`는 Presentation Frame에 대한 Crop 중심이다.

`ClipFramingGeometry`(Domain Policy)가 Crop 사각형과 이동 · 모서리 크기 조절 · Pinch · 가운데 판정을 계산하며, 그 사각형은 `PreviewCanvasGeometry.transform`이 Canvas에 올리는 Presentation 영역과 정확히 같다(Transform을 두 번 적용하지 않음).

기본 Crop은 `framing == nil`로 저장하며 저장 Schema는 바뀌지 않는다; Thumbnail은 Framing이 있는 Clip에만 같은 Crop을 적용한다.

---

## 44. Fill and Crop

Imported Video의 Project Layout 기본값은 Fill + Crop이다.

비율이 다른 Portrait Source(예: 4:3 Portrait)를 9:16 Project에 추가하면 Preview / Export Composition에서 9:16 Canvas를 가득 채운 후 초과 영역을 Crop한다. (ADR-043 Revision 1: Landscape 16:9 / Square 1:1 Source는 V1 Photos Import에서 Preflight 제외되므로 "16:9 Source → 9:16 Project" 예시는 V1에 존재하지 않는다.)

9:16 Source를 16:9 Project에 추가하는 경우에도 동일한 Aspect Fill 원칙을 사용한다(16:9 Project는 V1 이후).

사용자가 Framing 위치를 조절할 수 있어야 한다.

이 Crop은 Working Media File에 bake-in하지 않으며 38절에서 보존한 Source 영역에 Framing Metadata를 적용한다.

Video의 `naturalSize`만으로 Orientation을 판단하지 않는다.

Source Asset의 Display Transform을 반영한 실제 Display Orientation을 기준으로 처리한다.

---

## 45. Shared Composition Builder

Preview와 Export는 물론 Individual Clip Preview도 서로 다른 Editing Logic을 구현하지 않는다.

공통 `VideoCompositionBuilder` 또는 동등한 Shared Composition 책임은 ADR-013의 Canonical Composition Semantics를 만든다.

이 책임은 Project / Clip State에서 하나의 Canonical Composition Description을 만들고 Individual Preview Consumer, Full Vlog Preview Consumer와 Export Consumer가 그 Description의 동일한 Editing Meaning을 사용하게 한다.

구체적인 Swift Type, Public API 또는 AVFoundation Object Graph는 이 문서에서 고정하지 않는다.

### Canonical Composition Inputs

Project-level Input은 Project Orientation과 현재 Clip Order를 포함한다.

Clip-level Input은 Media Identity / Reference, Availability, effective Trim, Fill + Crop을 포함한 Framing / Scale / Position, applicable Transform, Direct-recorded Front Camera의 Mirror Semantics, Source Display Transform과 Audio Presence를 포함한다.

Color Input은 ADR-022의 Shared SDR Interpretation을 포함한다.

Individual Clip Preview는 Full Project 전체 Sequence를 만들 필요 없이 해당 Clip과 Project-level Input에 같은 Composition Rule을 적용한다.

### Responsibilities

- Current Clip Order 적용
- effective Trim 적용
- Project Orientation 적용
- Source Rotation 정규화
- Fill + Crop, User Framing / Scale / Position과 applicable Transform 적용
- Direct-recorded Front Camera의 Mirrored Appearance 적용
- valid Audio Track 구성과 Audio가 없는 Imported Clip의 Silent 상태 유지
- Individual Clip Composition과 Full Project Sequence Composition 생성
- Full Project Timeline 생성
- 1080p Output Canvas 구성
- 30 fps Project Timing 반영
- Shared SDR Interpretation / Color Handling 적용
- Preview와 Export Consumer가 동일한 Edit Rule을 사용하도록 한다.

Preview와 Export는 동일한 Canonical Composition Semantics를 사용한다.

동일한 Logical Project State에서 Clip Order, Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, SDR Interpretation과 Audio Inclusion이 가능한 한 일치해야 하며 HDR Source라는 이유로 Preview는 HDR이고 Export는 SDR인 이중 기본 Pipeline을 두지 않는다.

MVP Full Project Sequence는 현재 Clip Order를 Direct Concatenation Semantics로 연결하며 Clip Boundary에 Fade, Dissolve, Crossfade, Audio Fade 또는 Audio Crossfade를 자동 삽입하지 않는다.
(2026-12-21, ADR-057 Revision 3: Clip 경계에는 여전히 Audio Fade가 없고, 원본 소리는 Project 전체 끝에서만 `min(0.3초, Project 길이 ÷ 3)` 동안 한 번 Fade-out한다.)

Individual Clip Preview, Full Vlog Preview와 Export는 Raw AVAsset 또는 Raw Working Media를 Editing State 없이 직접 재생하는 별도 기본 경로를 두지 않는다.

Composition Builder는 Preview 또는 Export 요청만으로 새로운 Committed Project Clip이나 Working Media를 만들지 않는다.

이 원칙은 Export Codec / Container / Bitrate를 확정하지 않으며 진행 중 Export는 48절의 Immutable Snapshot 의미를 유지한다.

---

## 46. Preview Architecture

Individual Clip Preview와 Full Vlog Preview는 AVPlayer 기반 Composition Preview를 사용한다.

전체 Vlog Preview를 위해 매번 하나의 완성 Video File을 미리 Render하지 않는다.

AVFoundation Composition 기반 Virtual Timeline을 우선 사용한다.

AVPlayer가 필요한 Source Media를 재생하도록 한다.

MVP Preview는 SDR을 기준으로 하며 HDR / Dolby Vision Source에서 시작한 Clip도 SDR Working Media와 공통 Color Handling으로 재생한다.

모든 Clip Video Frame을 Memory에 동시에 Load하지 않는다.

### Preview Eligibility

Individual Clip Preview Eligibility는 대상 Clip의 Media가 Usable이고 해당 Clip의 Required Composition Input이 Valid한지를 기준으로 판단한다.

0 Clip Project에는 Individual Clip Preview 대상이 없다.

다른 Clip 하나가 Unavailable이라는 이유만으로 Healthy Clip의 Individual Clip Preview를 차단하지 않는다.

Unavailable Clip 자체에는 Video Preview를 제공하지 않으며 ADR-026의 Replace 또는 Delete Flow를 사용한다.

Full Vlog Preview Eligibility는 하나 이상의 Usable Committed Clip, Unresolved Unavailable Clip 부재와 Valid Composition Source를 기준으로 판단한다.

0 Clip Project는 Valid Draft이지만 Full Vlog Preview 대상이 아니며 Unresolved Unavailable Clip이 하나라도 있으면 Full Vlog Preview를 차단하고 해당 Clip을 자동 생략하지 않는다.

Eligibility 판단은 Preview View에만 임의로 구현하지 않고 Domain / Composition Boundary에서 판단 가능해야 한다.

### Individual Clip Preview Pipeline

Individual Clip Preview는 Clip Availability Validation, 현재 effective Edit State, Shared Composition Rule, Player Item 또는 동등한 Preview Representation, AVPlayer 순서로 구성한다.

필요한 경우 Single-clip Composition을 생성하며 Raw AVAsset를 Trim, Framing, Transform, Project Orientation, Front Mirroring 또는 SDR Policy를 무시하고 직접 재생하는 것을 기본 구현으로 두지 않는다.

Clip에 valid Audio Track이 있으면 Individual Preview Composition에 포함하고 Audio가 없는 Imported Clip은 Silent Clip으로 정상 처리한다.

### Full Vlog Preview Pipeline

Full Vlog Preview는 Current Project State, Eligibility Check, Current Clip Order Resolution, Per-clip Effective Composition, Project Sequence Composition, AVPlayer Preview 순서로 구성한다.

Full Vlog Preview는 Raw Clip을 별도 Timeline Logic으로 단순 연결하지 않으며 45절의 Canonical Composition Semantics를 사용한다.

Full Vlog Preview용 완성 Video File을 매번 Export / Render하는 것을 기본 Path로 두지 않는다.

### Preview State and Media Usage

Preview는 현재 유효한 Project State로 Composition을 구성한다.

Preview 준비와 Playback이 참조하는 Media의 Active Usage를 추적하며 해당 Reference가 Release되기 전에는 Source Media를 Physical Delete하지 않는다.

Clip Add, Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability 변경으로 Project State가 바뀌면 Stale Composition을 무기한 사용하지 않고 Invalidate하며 다음 유효 Preview는 변경된 State를 반영한다.

필요한 경우 현재 Playback을 중단하고 Composition을 Rebuild할 수 있다.

이전 State로 시작한 비동기 Preview Preparation 결과를 새로운 State의 유효한 Preview로 적용하지 않는다.

Project가 Logical Deleted 상태가 되면 신규 Preview 결과를 적용하지 않으며 가능한 작업에 Cancellation을 요청하고 실제 Media Reference Release 이후에만 Physical Cleanup을 허용한다.

Preview에 사용 중인 File을 강제로 삭제하여 Player Failure를 만드는 구조를 허용하지 않는다.

Preview Invalidation 또는 Stop Request만으로 Preview Consumer의 실제 Media Reference Release가 완료되었다고 가정하지 않는다.

Preview Preparation 또는 Playback Failure는 가능한 범위에서 Clip, Composition 또는 Playback 범위로 식별하며 일시적인 AVPlayer Error 한 번만으로 Clip Metadata를 삭제하거나 Unavailable 상태로 영구 확정하지 않는다.

Media Validation이 실제 Unavailable 상태를 확인한 경우에는 ADR-026을 적용한다.

Preview용 Temporary 또는 Cached Derived Data가 필요하면 Canonical Source Media와 구분하고 Disposable / Cache Lifecycle을 명확히 하며 User Committed Media로 취급하지 않는다.

Preview Cache Key, Revision, Generation, Hash, Player Rebuilding Strategy와 Exact Playback Retry UI는 이 계약에서 고정하지 않는다.

구체적인 UI Transition은 이 계약에서 고정하지 않는다.

---

## 47. Preview Performance

Composition 생성과 Media Metadata 조회가 Main Actor를 장시간 Block하지 않도록 한다.

Thumbnail Generation도 Main Actor에서 수행하지 않는다.

많은 Clip을 가진 Project에서도 Main Thread가 모든 AVAsset을 동기적으로 읽지 않는다.

Preview 준비에 시간이 필요한 경우 Loading State를 Feature Layer에 전달한다.

---

## 48. Export Architecture

Export는 Preview와 동일한 Composition Definition을 사용한다.

MVP에서는 `AVAssetExportSession` 기반 구현을 우선한다.

MVP 초기부터 Custom Encoder Pipeline을 구현하지 않는다.

다음과 같은 요구사항이 실제로 필요해질 경우 `AVAssetReader` 및 `AVAssetWriter` 기반 Pipeline을 검토한다.

- Custom Codec Control
- Advanced HDR Processing
- Frame-level Video Effects
- Complex Rendering
- AVAssetExportSession으로 충족할 수 없는 품질 요구사항

### Immutable Export Snapshot

Export 시작 시 현재 유효한 Project State의 Immutable Logical Snapshot을 사용한다.

Snapshot은 Export 결과를 재현하는 데 필요한 최소한 다음 의미를 포함한다.

- Clip Identity
- Clip Order
- Trim State
- Framing / Transform State
- Project Orientation
- 참조하는 Media Identity / Reference
- 해당 Export의 Audio / Video Composition State

Snapshot은 일관된 하나의 Project State를 나타내며 Snapshot 획득과 Media Usage 등록 사이에 Cleanup으로 Source Media가 사라지는 경합을 허용하지 않는다.

Export 시작 이후의 일반 Clip Edit, Reorder 또는 Clip Delete는 이미 실행 중인 Export 결과를 소급 변경하지 않는다.

Snapshot이 참조하는 Media는 Export Operation이 종료되거나 취소되어 실제 Reference가 Release될 때까지 Physical Delete하지 않는다.

Export 시작 후 Clip Delete와 Undo Window 종료가 발생해도 Export가 사용하는 Source Media는 Release 전까지 보존한다.

Preview / Export Parity는 동일한 Logical Project State에 공통 Composition Definition을 적용한 결과를 기준으로 검증하며 이후 변경된 현재 Preview와 진행 중인 Export Snapshot이 항상 같다고 가정하지 않는다.

구체적인 Snapshot Swift Type은 고정하지 않는다.

### Project Delete During Export

Project 전체 Delete가 확정되면 61절에 따라 Project를 Logical Deleted / Invalid Commit Target으로 전환하고 진행 중인 Project-scoped Export에 Cancellation을 요청한다.

Cancellation은 Cooperative하므로 요청 직후 Operation이 종료되거나 Media Reference가 해제되었다고 간주하지 않는다.

Export의 Late Result는 삭제된 Project State에 신규 결과를 Commit하거나 Project를 재생성하지 않는다.

필요한 Source Media는 Export가 실제로 Release할 때까지 보존하며 취소 이후 생성된 Uncommitted Temporary Artifact는 Ownership, Recovery Classification과 Active Usage를 확인하여 안전하게 정리한다.

이미 Photos에 저장 완료된 외부 Export 결과는 Project Delete로 삭제하지 않는다.

이 계약은 Export의 Source-media Lifetime과 Project Validity를 정의하며 ADR-025와 53절은 Photos Save / Share Result Artifact Lifecycle을 확장 적용한다.

Background Export와 재Export가 필요한 경우의 Retry 세부 정책은 계속 Pending이다.

---

## 49. Export Profile

Mellow MVP의 기본 Export Profile은 다음과 같다.

### Resolution

Portrait:

- 1080 × 1920

Landscape:

- 1920 × 1080

### Frame Rate

- 30 fps

### 720p

- MVP에서 지원하지 않음

### 4K

- MVP에서 지원하지 않음

### User-selectable Resolution

- MVP에서 지원하지 않음

### User-selectable Frame Rate

- MVP에서 지원하지 않음

사용자에게 Resolution과 Frame Rate를 매 Export마다 선택하도록 하지 않는다.

Mellow MVP는 일관된 1080p / 30 fps / SDR 결과를 기본으로 제공한다.

HDR Export는 MVP에서 제공하지 않으며 정확한 SDR Color Profile / Tagging과 Export Codec / Container / Bitrate는 별도 Pending Technical Decision을 따른다.

---

## 50. Export Codec

최종 Video Codec은 아직 확정하지 않는다. (ADR-046의 Capture Codec(H.264)과 ADR-045의 Working Media Codec(H.264)은 Export Codec을 자동으로 결정하지 않는다.)

다음 후보를 검토할 수 있다.

- H.264
- HEVC

Codec은 다음 요소를 고려하여 결정한다.

- iPhone Compatibility
- Export Performance
- File Size
- Share Compatibility
- Photos Compatibility
- Quality
- iPhone 12 Performance

Codec을 구현 편의만으로 임의 결정하지 않는다.

---

## 51. Export Canvas

Project Aspect Ratio와 Export Resolution을 별개의 개념으로 관리한다.

Portrait Project는 항상 9:16 Canvas를 사용한다.

Landscape Project는 항상 16:9 Canvas를 사용한다.

MVP의 실제 Pixel Size는 각각 1080 × 1920과 1920 × 1080이다.

향후 Resolution이 변경되더라도 Project Aspect Ratio 자체는 영향을 받지 않아야 한다.

---

## 52. Large Project Export

Mellow는 전체 Vlog Duration이나 Clip Count에 임의의 Product Limit을 두지 않는다.

많은 Clip이 존재한다고 해서 모든 Source Asset을 동시에 Decode하거나 Memory에 Load하지 않는다.

Composition은 Timeline Metadata 중심으로 구성한다.

Export 전 현재 Immutable Export Snapshot의 Project Duration과 승인된 Output Profile을 기준으로 Operation-specific Storage Requirement를 판단한다.

Estimate에는 Temporary Export Output, Final Local Export Artifact, Photos Save / Share Handoff까지 필요한 Local Artifact와 Safety Reserve를 포함한다.

Storage가 부족하면 Export 시작 전에 해당 Export를 차단하고 사용자에게 안내하며 기존 Draft와 다른 Media Operation을 자동으로 차단하지 않는다.

Local Storage Preflight는 Photos Library의 최종 Save 성공을 보장하지 않는다.

---

## 53. Export Result Artifact Lifecycle

Export Result Lifecycle은 다음 순서를 따른다.

`Export Operation → Temporary Rendering Output → Validation → Successful Local Export Artifact → Photos Save / Share Consumers → Resolved Result State → Safe Cleanup`

Export Result는 먼저 Mellow가 소유하는 Temporary Export Location에 생성한다.

### Render Success Boundary

Export Rendering은 다음 조건을 모두 만족할 때만 성공으로 판단한다.

- Export Process가 성공한다.
- Output File이 존재한다.
- Output Validation이 성공한다.
- Output이 현재 Export Operation Identity와 연결 가능하다.

Photos Save Success는 Export Rendering Success의 조건이 아니며 두 결과를 하나의 Atomic Transaction으로 가정하지 않는다.

Partial 또는 Incomplete Output, Cancel 직전에 존재한 File 또는 Validation을 통과하지 못한 File은 Successful Local Export Artifact가 아니다.

### Durable Export Operation and Result Identity

Export Operation과 Result에는 Crash 이후 Artifact와 Result State를 연결하고 Duplicate Recovery, Save Retry의 동일 Artifact 재사용, Stale Artifact Classification과 Project Delete Race를 판정할 수 있는 Durable Identity가 필요하다.

구체적인 Swift Type, SwiftData Schema, Manifest 또는 Sidecar Format은 이 Architecture에서 강제하지 않는다.

이 Identity는 ADR-020의 Durable Operation Identity와 일관되게 사용하며 동일 Operation의 반복 Recovery가 Duplicate Export Result를 만들지 않게 한다.

### Successful Local Export Artifact

Validation을 통과하고 현재 Export Operation과 연결된 Output은 Mellow가 Lifecycle을 관리하는 Successful Local Export Artifact가 된다.

Successful Local Export Artifact는 Photos Save, Photos Save Retry와 Share에 같은 File을 재사용한다.

단순 Photos Save Failure 또는 Share 재시도 때문에 동일 Project를 다시 Render하지 않는다.

Artifact가 Invalid 또는 Corrupt로 판정된 경우에는 재Export가 필요할 수 있지만 단순 Photos Save Failure만으로 재Render하지 않는다.

### Active Consumers and Cleanup

Photos Save, Photos Save Retry, Share Sheet 또는 Share Handoff와 Result Preview가 Artifact를 직접 사용하는 경우는 Successful Local Export Artifact의 Active Consumer가 될 수 있다.

Active Consumer가 존재하는 동안 Artifact를 Physical Delete하지 않으며 Cancellation 요청이나 UI가 닫힌 사실만으로 Consumer Release가 완료되었다고 간주하지 않는다.

Photos Save가 성공한 Result Flow는 no Active Consumer와 no Retry 또는 Recovery Requirement를 확인한 뒤 Local Artifact를 Cleanup할 수 있다.

Photos Save가 실패했거나 아직 Photos에 저장되지 않은 Result Flow는 Done 또는 close 시 Local Artifact를 자동 삭제하지 않고 explicit user discard, no Active Consumer와 no Recovery Requirement를 확인한 뒤 Cleanup할 수 있다.

Cleanup은 Idempotent해야 하며 Cleanup Failure는 Result Success를 Failure로 되돌리지 않고 재시도 가능해야 한다.

### Export Cancellation

Rendering 중 Export Cancel은 Successful Result가 아니며 Draft와 Source Clip에 영향을 주지 않는다.

Partial Temporary Output은 ADR-020의 Recovery Classification에 따라 안전하게 분류하고 Active Consumer가 남아 있으면 Cleanup을 Defer하며 Cleanup Failure는 재시도 가능하게 유지한다.

### External Ownership

Mellow는 자신이 소유한 Local Export Artifact만 Lifecycle을 관리한다.

Photos Save가 완료한 결과는 Photos가 소유하는 외부 결과이며 Project Delete, Draft Delete 또는 Mellow Local Cleanup으로 삭제하지 않는다.

Share로 외부 App 또는 System에 전달된 결과도 External Ownership이며 Mellow는 이를 회수하거나 삭제하지 않고 외부 App의 최종 Delivery Success를 보장하지 않는다.

---

## 54. Save to Photos

`PhotoLibraryService`는 Successful Local Export Artifact를 Photos에 저장하는 Consumer 역할을 담당한다.

Photos Save Failure와 Video Export Failure를 서로 다른 Error로 취급한다.

Photos Save Success는 External Photos Result를 만들고 Project와 Draft를 유지하며 Local Artifact는 필요하면 Share에 계속 사용할 수 있다.

Photos Save Failure는 Export Rendering Success를 무효화하지 않고 Local Export Artifact, Save Retry와 Share 가능 상태를 유지하며 Typed Error로 Feature Layer에 전달할 수 있다.

Save Retry는 동일한 Valid Local Export Artifact를 사용한다.

단순 Photos Save Failure 때문에 불필요하게 Video를 다시 Export하지 않는다.

---

## 55. Share Sheet

iOS Share Sheet에는 Successful Local Export Artifact의 Local Video URL을 전달한다.

Share Sheet UI는 Feature Layer에서 관리한다.

Export Service 자체가 Share UI에 의존하지 않는다.

Share Sheet가 열려 있거나 Share Handoff가 Active인 동안 Local Export Artifact를 Physical Delete하지 않는다.

Share Cancel 또는 Share Sheet에서 돌아온 결과는 Export Rendering Failure가 아니며 Local Export Artifact, Save와 Share 재시도 가능 상태를 유지한다.

---

## 56. Thumbnail Architecture

Thumbnail은 Project의 authoritative data가 아니다.

Video File에서 다시 생성할 수 있는 Cache로 취급한다.

Project / Clip Metadata와 Project-owned Media가 authoritative하며 Stored Thumbnail Path 자체를 Representative Source 또는 Project State의 Source of Truth로 사용하지 않는다.

### Representative Source Selection

Project Representative Thumbnail Source Selection은 Derived Rule이며 current Project logical Clip Order, Clip Availability, Clip Media Identity와 필요한 current effective Edit State를 Input으로 사용한다.

이 Rule의 Output은 current logical Clip Order에서 첫 번째 Healthy / Usable Clip Identity 또는 usable Representative Source 없음이다.

Unavailable Clip은 Representative Source가 될 수 없으며 0 Clip 또는 All-unavailable Project에서는 unrelated Project Thumbnail이나 임의 Media를 Source로 재사용하지 않고 Placeholder를 사용할 수 있다.

Representative Source의 `첫 번째`는 Clip Creation Time이나 Filename이 아니라 current logical Clip Order를 기준으로 판단한다.

Representative Source Selection은 SwiftUI View나 Stored Thumbnail Path에 숨기지 않고 Domain / Repository 또는 동등한 boundary에서 재평가할 수 있어야 한다.

Clip Add, Delete, Undo Restore, Replace 성공, Reorder, Clip Availability Change, Representative Media Identity Change와 Project Reload 또는 Reconciliation 뒤에는 Representative Source를 Invalidate 또는 Re-evaluate한다.

Trim은 selected Thumbnail Frame Semantics에 영향을 줄 수 있으므로 Trim, Framing 또는 Transform 변경도 Thumbnail Derived Data의 Invalidation 대상이 될 수 있어야 한다.

Replacement가 완료되기 전 또는 실패한 경우에는 ADR-026의 Unavailable Placeholder와 current Representative Source 상태를 유지하며 successful Replacement 뒤에만 current logical Clip Order를 기준으로 다시 평가한다.

Representative Thumbnail은 가능한 범위에서 current effective edited appearance와 일치하도록 Project Orientation, Framing, Transform, Direct-recorded Front Mirror Semantics와 Shared SDR Interpretation을 반영한다.

Effective edited appearance의 의미는 45절의 Canonical Composition Semantics를 기준으로 하며 Thumbnail Generation이 별도 Editing Rule을 재구현하지 않는다.

정확한 Thumbnail Frame Timestamp, Generation Algorithm, Image Crop Implementation, Cache Key / Revision과 Invalidation Implementation은 이 계약에서 고정하지 않는다.

### Derived-data Failure and Cache Lifecycle

Thumbnail Absence, Corruption, Generation Failure 또는 Cache Cleanup은 Clip Media Corruption이나 Project Corruption을 의미하지 않는다.

Thumbnail Failure는 Project / Clip Metadata Delete, Recording / Import / Editing 차단, Recent 전체 Load Failure 또는 다른 Project Cleanup의 근거가 아니며 Placeholder Fallback과 Retry를 허용할 수 있다.

Thumbnail Cache 삭제는 Project-owned Media 삭제를 의미하지 않으며 Thumbnail 재생성을 위해 Source Media를 변형하지 않는다.

`ThumbnailService`가 AVAsset 기반 Thumbnail 생성을 담당한다.

Thumbnail 생성은 Main Actor에서 수행하지 않는다.

Thumbnail Cache가 삭제되어도 Project와 Clip은 정상적으로 유지되어야 한다.

Thumbnail Generation과 기타 비동기 Derived Result는 Source Media의 Active Usage를 추적하고 결과 적용 시 Project가 존재하며 Logical Deleted State가 아니고 대상 Clip이 존재하며 Usable하고 같은 Media Identity를 참조하는지 확인한다.

Thumbnail Result 적용 전에는 대상 Clip이 여전히 current Representative Source이고 generation 시작 시점에 사용한 applicable Edit Revision / State가 유효한지도 확인한다.

Logical Deleted Project 또는 Clip은 유효한 결과 적용 Target이 아니며 Stale Result는 폐기해야 한다.

Late Thumbnail Result는 deleted Project / Clip을 다시 생성하거나 이전 Representative Thumbnail을 current Representative 위에 덮어쓰지 않는다.

Thumbnail 생성이 Source Media를 Release하기 전에는 해당 File을 Physical Delete하지 않는다.

### Phase 5 STEP 8 Implementation — Editor Clip Thumbnails

`Core/Thumbnails/ClipThumbnailService.swift`가 위 계약의 첫 Production 구현이며 Project Editor Ordered Strip과 Projects 화면의 Representative Visual이 소비한다.

- **Source:** Project-owned Committed Media만 사용한다. `VlogClip.mediaRelativePath`를 `ProjectMediaStore`의 Read-only `ProjectMediaURLResolving.committedMediaURL(for:)`로 해석하며, 이 Resolver는 Standardized URL이 Mellow Root 안에 있는지와 File 존재를 확인할 뿐 Directory 생성·이동·삭제를 하지 않는다. Photos / PHAsset, Camera Staging, `lastRecordingThumbnail`, Picker 임시 URL은 Editor Thumbnail Source가 아니다.
- **Identity:** `ClipThumbnailRequest` = Project ID + Clip ID + `mediaRelativePath` + effective `trimStart` / `trimDuration` + Pixel Budget(`ClipThumbnailPixelSize`, Point 크기 × Display Scale). Array Index는 Identity가 아니다.
- **Representative Frame:** 현재 Effective Clip Range의 중간(`trimStart + trimDuration / 2`, `ClipThumbnailFrameRule`). Trim UI가 생겨도 Source Time 0을 고정 요청하지 않는다.
- **Generation:** `AVAssetImageGenerator` + `appliesPreferredTrackTransform`(Portrait Upright), `maximumSize` = Pixel Budget(Aspect 유지 Downscale, Crop / Framing Bake 없음). Main Actor 밖에서 실행된다.
- **Cache / Coalescing:** Actor 내부의 Bounded MRU Memory Cache(기본 64 Entry)와 In-flight Task Map. 동일 Request의 동시 요청은 하나의 Generation을 공유하며, 한 Awaiter의 Cancellation은 다른 Awaiter나 공유 Task에 영향을 주지 않는다. Disk Thumbnail Cache, Persisted Thumbnail Path / Blob, Availability Field는 없다(Schema 변경 없음).
- **Stale-result Protection:** `ProjectEditorModel.applyThumbnailResult(_:for:)`는 결과의 Request가 해당 Clip의 현재 Request(같은 Project, 같은 Clip Identity, 같은 Media / Trim / Pixel Identity)와 정확히 일치하고 Load가 아직 Active일 때만 발행한다. Late / Foreign Result는 폐기되며 다른 Clip의 State를 덮어쓰지 않는다. View가 사라지면 `.task` Cancellation으로 Load가 종료된다.
- **Failure:** Missing / Unreadable / No Frame / Generation 실패는 Typed `ClipThumbnailError`이며 Presentation `.unavailable`(중립 Placeholder)로만 표현된다. Clip Metadata, 순서, 선택, Persistence는 변경하지 않는다.
- **STEP 13 Derived Availability (ADR-040):** `Core/Projects/ClipAvailability.swift` — `ClipAvailability`(`.available` / `.unavailable(.mediaMissing | .unresolvablePath)`), `ClipAvailabilityChecking`, Production `CommittedMediaAvailabilityChecker`(같은 Read-only Resolver Wrapper; Resolver의 문서화된 `mediaMissing` / `pathEscapesRoot`만 Unavailable, 그 밖의 오류는 Available로 보존). `ProjectEditorModel`이 `availabilityByClipID`를 소유하고 `loadThumbnails` 앞에서 `refreshAvailability()`로 Active Clip 전부를 재파생한다(Generation + Identity / Path Guard). Presentation은 파생 우선: Unavailable이면 `.mediaUnavailable`, 아니면 기존 Thumbnail 상태. 알려진 Unavailable Clip은 Thumbnail 요청 대상에서 빠지고 늦은 결과는 `applyThumbnailResult`에서 버려진다. 영속 Field / Schema 변경 없음.
- **Ownership:** Service = Resolution / Generation / Cache, `ProjectEditorModel` = Per-clip Presentation State + Request Identity + Selection(Canonical), View = Loading / Image / Placeholder Rendering.
- **STEP 14 Representative Thumbnail Infrastructure + Projects-surface Presentation (ADR-034 §7, ADR-041, 2026-09-17):** `Features/Home/ProjectRepresentativeModel.swift`가 저장 Project의 파생 Representative State(`ProjectRepresentativeState`: `.noProject` / `.project(id, thumbnail?)`)를 소유한다. 선택 규칙은 기존 Domain Policy `RepresentativeThumbnailSource.clipID(in:isUsable:)`(현재 논리 순서의 첫 Active Clip)이고 Usability는 STEP 13 `ClipAvailabilityChecking`(논리 순서로 묻고 첫 Available에서 중단)이다 — Pending / Deleted Clip은 후보가 아니고 Unavailable Clip은 이 선택에서만 건너뛰며 Project는 절대 변형하지 않는다. Thumbnail은 같은 `ClipThumbnailProviding`(Project-owned Committed Media, Midpoint Frame, Cache / Coalescing)을 Projects Visual Pixel Budget(80 × 80pt × 3)으로 요청한다. **Stale-result Protection:** 결과는 도착 시점의 `currentRequest`(Project + Clip Identity + Media Path + Trim Range + Pixel Budget)와 정확히 일치할 때만 발행되고, 매 Refresh가 Repository에서 그 Request를 다시 파생하므로 Reorder / Delete / Undo / Redo / Replace / Availability 변화 / Safe Atomic Replacement / Project 삭제 뒤의 늦은 결과는 Identity로 거부된다(Index 아님). Request Identity는 현재 모델링된 Effective Edit State(Trim Range)를 포함하며 Phase 7이 Framing / Edit Revision을 실제로 도입할 때 같은 Request 경계를 확장한다(Index Key 없음). Refresh Generation은 선택 발행만 보호한다. Refresh Trigger는 App 시작, Scene Active, Editor Route가 없는 Navigation 변경(Projects / Recent / Root 복귀)이며 Timer / Polling은 없고 Project Read는 `ProjectLifecycleOperationGate` 뒤에서 일어난다. 소비자는 Projects 화면 Visual(`ProjectsEntryView(representativeImage:)`)뿐이며 Camera Content Slot은 ADR-041에 따라 소비하지 않는다. 영속 Field / Schema 변경 없음; Thumbnail 실패는 Placeholder일 뿐 Availability / Project를 바꾸지 않는다. DEBUG Seam: `-uiTestRepresentativeDiagnostics`.
- **Physical Evidence (2026-09-15, iPhone 12 테스트 기기):** 실제 저장 Project(2 Clip)에서 Project-owned Media Thumbnail이 즉시 표시되었고 Before / After Data-container Audit에서 SwiftData History(`ATRANSACTION` 9 → 9, `ACHANGE` 23 → 23)와 Project-owned Media가 변하지 않았다 — Thumbnail 생성과 Selection은 Read-only다.

---

## 57. Draft Autosave

Project 편집 과정에서 별도의 Save Button을 요구하지 않는다.

다음 변경사항은 자동 저장한다.

- Clip 추가
- Clip 삭제
- Clip Reorder
- Trim 변경 확정
- Framing 변경 확정
- Project 생성

Trim Handle 또는 Framing Drag처럼 매우 자주 발생하는 변경을 매 Frame SwiftData에 기록하지 않는다.

Interaction 동안 Temporary State를 사용하고 Interaction 종료 시 Persistence에 반영한다.

Phase 5 STEP 9 Reorder 구현 Note: `ProjectEditorModel`이 Committed Order(`project`, Repository가 마지막으로 확인한 값), Drag 중 Temporary Preview Order(`previewOrder`, Clip ID 배열)와 Lifted Clip Identity(`draggingClipID`)를 소유한다. View는 Repository / Domain을 직접 만지지 않고 `beginReorder` / `previewReorder` / `commitReorder` / `cancelReorder`와 `moveClipEarlier` / `moveClipLater`만 호출하며, 두 경로 모두 하나의 `reorder(clipID:toIndex:)`로 수렴한다 — `VlogProject.reorderClip`(sortOrder 0…n-1 정규화) → 동일 순서면 무기록 → `repository.update` → `repository.project(id:)` Read-back 비교 → 실패 / 불일치 시 이전 Committed Project 복귀 + Recoverable Message. `update`의 Clip Reconciliation은 Incoming 집합에 없는 Clip만 삭제하므로 같은 Clip 집합인 Reorder에서는 어떤 Row도 삭제 / 재생성되지 않는다(Test로 고정). Commit은 Main Actor 동기 실행이라 겹치지 않으며 `isCommittingReorder`가 재진입 Commit을 추가로 거부한다. (2026-11-23 문서 대조: 끝의 두 문장은 Superseded다 — `update`는 Clip을 삭제하지 않으며(STEP 10 Contract) 모든 Editor Commit은 Lifecycle Gate 안의 비동기 Commit을 쓰고 재진입은 `isCommittingMutation`이 막는다(ADR-050 D8.5c, `8e06ece`).)

---

## 58. Draft Retention

Draft는 사용자가 직접 삭제하기 전까지 자동 만료하지 않는다.

Project Metadata와 Project Media는 앱 재실행 이후에도 유지되어야 한다.

Export를 완료했다고 Draft를 자동 삭제하지 않는다.

사용자는 Export 이후에도 Project를 다시 열어 수정하고 재Export할 수 있다.

---

## 59. Draft Recovery

App Launch 또는 필요한 Recovery 시점에 Project Metadata, Media File과 Durable Operation 정보의 일관성을 Reconciliation할 수 있어야 한다.

### Project and Clip Availability Contract

0 Clip Project는 정상적인 Persisted Draft이며 자동 삭제, Project-level Corruption 처리 또는 Preview / Export 실패로 취급하지 않는다.

Full Preview와 Export Eligibility는 하나 이상의 Usable Committed Clip, Unresolved Unavailable Clip 부재와 Valid Composition Source를 기준으로 별도로 판단한다.

Committed Clip Metadata와 Durable Media Reference를 검증한 결과 Media가 Missing, Unreadable, Corrupt, Invalid 또는 Expected Reference와 불일치하면 Logical Clip은 유지한 채 Unavailable / Problem State로 표현할 수 있어야 한다.

단일 UI Load Failure만으로 Unavailable 상태에 대한 Destructive Metadata Delete, Physical Cleanup 또는 Project-level Corruption 전환을 수행하지 않는다.

Unavailable Clip은 Timeline Position을 유지하며 다른 Healthy Clip의 개별 Preview, Trim, Reorder, 새 Media Acquisition과 Delete를 차단하지 않는다.

Unresolved Unavailable Clip은 Full Preview와 Export Eligibility를 차단하며 Composition Builder나 Exporter가 해당 Clip을 자동 생략하거나 다른 File로 대체하지 않는다.

Project Metadata Read, Decode 또는 Persistence Failure는 가능한 범위에서 해당 Project에 격리하여 Home / Recent 전체 Load, 다른 Draft Metadata 또는 다른 Project Media Cleanup에 영향을 주지 않게 한다.

Project-level Recovery Algorithm과 Exact User-facing Failure UI는 별도 Pending으로 유지하며 Database 전체 Reset을 기본 Recovery 전략으로 사용하지 않는다.

### Recovery Classification

다음 상태는 개념적으로 구분하며 정확한 Enum 이름이나 구현 Type을 강제하지 않는다.

| 분류 | 의미 |
| --- | --- |
| Active / In-progress Operation | 현재 진행 중인 Operation이 소유하거나 필요로 하는 Media다. |
| Recoverable Media | Durable Operation과 연결되어 Validation, 후속 처리 또는 Metadata Commit을 재개할 수 있는 Media다. |
| Committed Media | 25절의 Committed Clip 조건을 충족한 Clip이 참조하는 Media다. |
| Successful Local Export Artifact | Validation을 통과하고 Durable Export Operation / Result Identity와 연결되어 Photos Save, Share, Retry 또는 Result Recovery에 사용할 수 있는 Mellow-owned Result다. |
| Discardable Temporary Media | Ownership과 Operation State 확인 결과 복구 또는 현재 작업에 필요하지 않아 폐기 가능하다고 확정된 Temporary / Intermediate Artifact다. |
| Confirmed Orphan | 아래 Orphan Contract의 모든 조건을 확인하여 정상 사용자 Media로 복구할 근거가 없다고 판정한 Media다. |

Metadata가 존재하지 않는다는 사실만으로 File을 Confirmed Orphan으로 판단해서는 안 된다.

Recovery Candidate 여부를 먼저 확인한다.

Project-owned Media Directory에 있지만 Metadata가 없는 File도 저장 중단의 결과일 수 있으므로 즉시 삭제하지 않는다.

### Confirmed Orphan Contract

Confirmed Orphan은 최소한 다음 조건을 모두 만족해야 한다.

- Committed Clip Metadata에서 참조되지 않는다.
- Active Operation이 소유하지 않는다.
- Recoverable Operation과 연결되지 않는다.
- 현재 사용 중인 작업이 필요로 하지 않는다.
- Recovery / Reconciliation 결과 정상 사용자 Media로 복구할 근거가 없다.

이 조건을 확인하기 전에 Orphan으로 간주한 Destructive Cleanup을 수행하지 않는다.

Known Disposable Temporary Namespace의 명백한 Incomplete Artifact와 Project-owned Unknown Media를 동일하게 취급하지 않는다.

소유권이나 복구 가능성이 불명확한 Media는 자동으로 폐기 가능한 것으로 분류하지 않는다.

### Reconciliation Contract

| 확인된 상태 | 기대 결과 |
| --- | --- |
| Committed Metadata + Valid Media | 정상 상태를 유지한다. |
| Committed Metadata + Missing / Corrupt / Unreadable / Invalid Media | Logical Clip을 기존 Position의 Unavailable 상태로 유지하고 다른 Clip과 Draft를 보호하며 Full Preview와 Export Eligibility에서 제외한다. |
| Valid Materialized Media + Missing Metadata + Recoverable Operation | Project 유효성을 확인한 뒤 동일 Operation / Clip Identity로 Metadata Commit을 재개할 수 있어야 한다. |
| Media + Missing Committed Metadata + No Recoverable Operation | 자동으로 User-visible Clip으로 노출하지 않고 Confirmed Orphan Contract와 Durable Identity, Validation 및 Ownership Evidence를 적용한다. |
| Valid Staging Media + Recoverable Completed Operation | Staging Write가 완료된 Operation의 가능한 Validation 또는 후속 처리를 재개한다. |
| Valid Source + Incomplete Normalization Output | 폐기 가능하다고 확인된 Incomplete Derived Output을 정리하고 Valid Source를 보존한다. |
| Partial Export Output + Incomplete / Cancelled Operation | Successful Local Export Artifact로 노출하지 않고 Ownership, Active Consumer와 Recovery Classification을 확인한 뒤 안전하게 정리한다. |
| Valid Local Export Artifact + Missing Result State + Recoverable Export Operation | Artifact를 metadata 부재만으로 Orphan으로 삭제하지 않고 Durable Export Operation / Result Identity로 Reconciliation하며 Duplicate Result 또는 자동 Duplicate Photos Save를 만들지 않는다. |
| Successful Local Export Artifact + Photos Save Failure 또는 Unresolved Save / Share State | Artifact와 Result State를 유지하여 Save Retry, Share 또는 Recovery Classification을 가능하게 하며 Active Consumer와 Recovery Requirement가 해제되기 전에는 Cleanup하지 않는다. |
| Photos Save Success + Local Artifact Cleanup Incomplete | External Photos Result는 유지하고 Local Artifact Cleanup만 Active Consumer와 Recovery Requirement를 확인하여 Idempotent하게 재시도한다. |
| Deleted / Nonexistent Project에 속한 Late Result | Project를 재생성하거나 Clip Metadata를 Commit하지 않으며 Artifact는 Ownership과 Recovery Classification에 따라 처리한다. |
| Confirmed Disposable Artifacts | 정상 Committed Media와 Recovery Candidate에 영향을 주지 않고 안전하게 Cleanup한다. |

Persisted Metadata가 존재하면 이미 완료된 Commit을 다시 신규 Commit으로 수행하지 않는다.

파일과 Metadata 사이의 불일치를 발견한 경우 정상 Clip으로 노출하기 전에 위 계약에 따라 상태를 판정한다.

하나의 손상된 Clip 때문에 앱 전체가 Crash하거나 모든 Draft를 열 수 없게 되어서는 안 된다.

### Unavailable Clip Replacement Contract

Replacement는 기존 Unavailable Logical Slot을 파괴적으로 덮어쓰는 대신 기존 Media Acquisition, Staging, Validation, 필요한 Normalization, Final Media Materialization과 Transactional Metadata / Reference Commit을 따르는 Operation이다.

Photos Video Import를 Replacement Source로 사용하는 경우에도 Photos 원본은 수정하거나 삭제하지 않는다.

Replacement Commit이 성공하기 전에는 기존 Unavailable Placeholder와 다른 Project Metadata를 유지한다.

Cancellation, Validation Failure, Storage Failure, Import Failure 또는 Interruption은 Placeholder, Healthy Clip과 Project를 손상시키지 않으며 Partial Replacement Media는 ADR-020의 Recovery Classification을 따른다.

Successful Replacement는 User-visible Timeline Position을 복구하고 Unrelated Clip Reorder를 되돌리지 않는다.

Replacement 중 Project Delete가 발생하면 ADR-021의 Invalid Commit Target, Late Result 차단, Active Usage Release 전 Physical Cleanup Defer와 Safe Operation-owned Media Cleanup을 적용한다.

Replacement가 Same Clip Identity를 유지할지 또는 새 Clip Identity와 Slot Reference를 사용할지, 기존 Trim, Framing, Transform, Thumbnail Metadata의 Preserve / Reset과 사용자 Reset 안내는 구현 전에 명시적인 Technical / UX Gate에서 결정한다.

이 Gate가 해결되기 전에는 Replacement Metadata Migration을 구현하지 않는다. — Resolved by ADR-040 (2026-09-16, Phase 5 STEP 13): 새 Clip Identity(Model B)가 같은 Logical Slot을 차지하고 Trim Reset / Framing nil / 새 Thumbnail; 구현 계약은 60절 "Phase 5 STEP 13 Implementation — Replace Transaction".

### Phase 5 STEP 12B Implementation — Startup Orphan Media + Workspace Recovery (ADR-039 Implementation Note)

**OD-12 최소 빈 Store 보호(2026-10-06):** 첫 Gate Section이 Project Row와 Canonical Project Directory를 함께 읽고, Row 0개(읽기 성공) + Directory ≥ 1이면 그 Pass의 Orphan Directory 제거와 참조 없는 Media 제거를 둘 다 건너뛴다; Row 읽기 실패도 모름으로 같은 처리다. Workspace Sweep은 바뀌지 않는다. Store Identity · 부분 손실 보호가 아니다. 이것은 D7a 미해결 후보의 Process 수명 한정 보존(Process 종료 뒤 기존 Cleanup이 회수 가능)과 다른 장치다.

`Core/Projects/ProjectStartupRecoveryCoordinator.swift`가 위 Reconciliation Contract 중 "Media + Missing Committed Metadata + No Recoverable Operation → Confirmed Orphan"과 "Confirmed Disposable Artifacts(버려진 Workspace)"의 첫 Production 구현이다. Phase-5 Composition / Add는 Durable Operation Identity를 갖지 않으므로(Repository Row 자체가 Commit) Recoverable Operation은 정의상 존재하지 않고, 남은 판정은 Committed Metadata 참조 여부와 Confirmed Ownership뿐이다.

- **Trigger:** App 시작 Maintenance Task 하나(`AppEnvironment.scheduleStartupMaintenance`): Workspace Sweep → STEP 12A `reconcileAll()` → Orphan Recovery. Camera Prewarm / Staging Recovery와 독립이며 어떤 Editor 이벤트도 Scan을 촉발하지 않는다.
- **Enumeration:** `Projects/`, `Projects/<P>/Media/`, `ProjectWorkspace/`의 직속 자식만(`contentsOfDirectory` + `attributesOfItem`으로 Type / Symlink 판정, Recursive Enumerator 없음). `CaptureStaging`, `tmp`, Documents, Photos, Container의 나머지는 열거하지 않는다. 예외(ADR-050 050-E 좁은 회수 정책, 2026-11-23): 시작 시 `tmp/ProjectMediaTransfer`의 직속 자식 가운데 이전 Process가 남긴 Mellow 소유 Transfer File(일반 File, `<Canonical UUID>.<확장자>`, 이 Process가 등록하지 않은 이름)만 회수하며 그 밖의 항목과 `tmp`의 나머지는 건드리지 않는다.
- **Classification(`ProjectMediaLayout`):** Canonical UUID Round-trip, 정확한 Component, 소문자 `mov`, 기대 Type, Non-symlink, Root Containment. 그 외는 `noncanonical(reason:)`로 보존 + Log.
- **Orphan Media(존재하는 Project):** Gate 안에서 Live Session이면 Skip → Project 재로드 → `Media/` 직속 Canonical `<UUID>.mov` 각각에 대해 삭제 직전 재로드 후 `durableClips`의 ID 집합 / Path 집합 둘 다에 없을 때만 `removeCommittedMedia`(12A와 같은 Primitive, Metadata Finalize 없음). Pending Clip Media는 참조로 보존된다(12A 소유).
- **Orphan Project Directory(Row 없음):** Canonical Directory + Non-symlink + Gate + 삭제 직전 `project(id:) == nil` 재확인 + Live Session 없음 → `removeOrphanProjectDirectory`로 **Directory 전체** 제거(ADR-039 Note 결정 A; Future Ledger Caveat 기록).
- **Workspace:** `liveWorkspaceIDs`(Actor 내부, `beginWorkspace` 등록 / `discard` `defer` 해제)에 없는 Canonical `ProjectWorkspace/<UUID>/`만 `removeAbandonedWorkspace`로 제거, Age Threshold 없음. Live ID는 `noncanonical(reason: "live")`로 보고되어 어떤 Caller도 고려하지 않는다.
- **Serialization:** 모든 Section이 `ProjectLifecycleOperationGate`를 잡는다(Editor Load / Composition과 FIFO). Editor Add는 Gate를 잡지 않지만 Live Session Skip이 보호한다. (2026-10-02 갱신: Editor Add / Replace의 Target 재확인 · Materialize · Commit과 Home Project 삭제도 이제 같은 Gate를 잡는다 — 아래 "Lifecycle Gate 적용 범위".)
- **Failure / Idempotency / Crash:** 후보별 격리, Metadata 무변경, Missing = 성공, 두 번째 실행 무작업; Crash의 어떤 부분 상태도 다음 실행의 같은 Predicate로 수렴한다.
- **Report / Log:** `ProjectStartupRecoveryReport`(Test / DEBUG), `MellowLog.app` `Recovery …` 이벤트(8-char Prefix, 절대 경로 없음).

### Idempotency and Uniqueness

Recovery와 Reconciliation은 앱 재실행마다 반복되어도 안전하고 Idempotent해야 한다.

동일 Recovery Operation을 여러 번 수행해도 다음을 보장한다.

- 같은 Clip이 중복 등록되지 않는다.
- 동일 Media가 여러 Clip으로 중복 등록되지 않는다.
- 동일 Export Operation / Result가 Duplicate Export Result 또는 자동 Duplicate Photos Save를 만들지 않는다.
- 정상 Committed Media가 삭제되지 않는다.
- Valid Unresolved Local Export Artifact가 metadata 부재만으로 삭제되지 않는다.
- 이미 Cleanup된 Temporary Artifact 때문에 오류가 반복되지 않는다.
- 완료된 Operation을 다시 신규 Operation처럼 처리하지 않는다.

Media Operation Identity와 Clip Identity를 사용해 Duplicate Commit을 방지하며 구체적인 Database Uniqueness 구현 방법은 코드 단계에서 선택할 수 있다.

Cleanup 실패는 Committed Clip을 실패 상태로 되돌리지 않으며 재시도 시에도 위 보존 조건을 유지한다.

### Scope Boundary

이 계약은 Recording / Import의 저장 완료와 Export Result Artifact의 복구 후보 분류 및 Cleanup 경계를 정의한다.

Delete / Undo와 Active-consumer Lifetime은 ADR-021 및 46절, 48절, 56절, 60절과 61절을 함께 적용한다.

Logical Deletion은 ADR-020의 Recovery Classification을 생략할 근거가 아니며 삭제된 Target의 Late Result는 복구 과정에서도 Project나 Clip을 다시 생성하지 않는다.

Process Termination 중 Pending Deletion과 Deferred Physical Cleanup의 Reconciliation은 60절과 61절에 정의한다.

Export Rendering 중 Crash, Rendering 완료 후 Result State Persistence 전 Crash, Photos Save Failure 후 Crash과 Photos Save Success 후 Cleanup 전 Crash은 ADR-025와 53절의 Export Result Recovery Contract를 함께 적용한다.

정상 Commit 복구를 적용하기 전에 영속적인 Logical Deletion 여부를 확인하여 남아 있는 Metadata나 Valid File만으로 Pending Deletion Clip 또는 삭제된 Project를 정상 상태로 다시 노출하지 않는다.

---

## 60. Clip Deletion and Undo

### Logical Deletion and Physical Deletion

Clip 또는 Project가 사용자 관점에서 삭제되는 Logical Deletion과 실제 Media File을 제거하는 Physical Deletion은 별도의 Lifecycle이다.

Logical Deletion does not imply immediate Physical Deletion.

Clip Delete Action 직후 UI에서는 즉시 제거하며 Undo 가능한 Pending Deletion 상태로 관리한다.

Pending Deletion은 정상 Project Clip 표시와 구별하고 재실행 시 삭제 의도를 Reconciliation할 수 있도록 영속적으로 추적한다.

Undo Window가 종료되었다는 사실만으로 Media File을 즉시 삭제하지 않는다.

Phase 5 STEP 10 Implementation — Durable Logical Delete + Editor Session Undo / Redo (ADR-038): Domain은 Active Timeline과 Durable Set을 명시적으로 분리한다 — `VlogProject.clips`(Active, `sortOrder` 0…n-1, Pending-deleted 없음)와 `VlogProject.deletedClips`(Pending-deleted, `VlogClip.deletion: ClipDeletionRecord?` = `deletedAt` / `originalIndex` / `previousClipID` / `nextClipID`), `durableClips` = 둘의 합. `deleteClip(id:)`는 Anchor를 기록하고 Active를 재정규화하며, `restoreDeletedClip(id:)`는 `restorationIndex(for:in:)`(이전 Anchor가 Active면 그 뒤 → 다음 Anchor가 Active면 그 앞 → Original Index를 0…count로 Clamp)로 같은 Clip을 되돌린다; Deleted Clip의 `sortOrder`는 역사값이며 Canonical하지 않다. 영속화는 `PersistedVlogClip`의 Additive Optional Attribute 4개(`deletedAt`, `deletionOriginalIndex`, `deletionPreviousClipID`, `deletionNextClipID`; nil = Active)로 SwiftData Lightweight Migration을 그대로 통과한다(STEP 9 Store를 Simulator에서 재오픈 검증). `ProjectEditorModel`은 모든 Mutation(Reorder / Delete / Undo / Redo)을 하나의 동기 `commit` 경로(적용 → `update` → Read-back 비교 → 실패 시 이전 State / Selection 복귀 + Message)로 직렬화하고 **Session History**를 소유한다 — `undoStack` / `redoStack: [EditorHistoryEntry]`, Entry = `kind`(.reorder / .delete) + `before` / `after: EditorEditState`(Active Clip 집합, Pending-deleted Clip 집합, Selection — Thumbnail / Drag Preview / Message / Commit Flag / History 자체는 제외). 성공한 편집만 `commitEdit`로 Entry를 Push하고 Redo Stack을 비우며, `undo()` / `redo()`는 Entry의 before / after State를 현재 Project Identity(id / orientation / createdAt)에 새 `updatedAt`으로 재적용해 한 번 Autosave한다(실패 시 State / Stack 불변). History는 In-memory Session-local이며 저장하거나 Deletion Record에서 재구성하지 않는다; 재진입 Model은 빈 History로 시작한다. `VlogProject.restoreDeletedClip`의 Anchor 복원은 Editor 사용자 모델이 아니라 Domain-level Durable Recovery Primitive로 남는다. STEP 11: `commitHistory`는 현재 Project가 소유하지만 대상 Snapshot이 모르는 Durable Clip(되돌리는 Add가 만든 Clip)을 `deleteClip` 규칙으로 Pending-deleted에 유지해 Repository Omission Guard를 지키고 Media를 보존한다. Process 종료 후 Pending Deletion은 확정 Logical Deletion으로 남는다(재표시 없음, 파괴 없음). Timer / Undo Window / Expiry Cleanup은 없다(ADR-038); Final Physical Cleanup은 별도 Slice다.

### Physical Media Delete Safety

Physical Media Delete를 허용하기 전에 최소한 다음 조건을 모두 확인한다.

- Committed Clip Metadata의 Logical Ownership / Reference에서 더 이상 필요하지 않는다.
- Undo Eligibility가 종료되어 Undo Candidate가 아니다.
- Recovery Candidate가 아니며 Recovery에 필요하지 않는다.
- Preview가 참조 중이지 않다.
- Export가 참조 중이지 않다.
- Thumbnail 또는 기타 Active Consumer가 참조 중이지 않다.
- Recording / Import / Finalization Operation이 해당 Media 또는 관련 Project State에 의존하지 않는다.
- Late Commit 가능성이 차단되어 있다.
- ADR-020에 따른 Safe Cleanup Classification이 완료되었다.
- 다른 안전한 Cleanup을 방해하지 않는다.

Active Media Usage를 추적하여 Physical Delete를 Defer할 수 있어야 하며 Usage 확인과 실제 삭제 사이에 새로운 사용이 끼어들어 안전 조건을 깨지 않도록 조정한다.

Cancellation 요청이나 UI에서 사라진 사실은 실제 Reference Release를 대신하지 않는다.

삭제에 필요한 정보는 안전한 Cleanup과 재시도가 가능하도록 유지하며 동일 Artifact의 반복 Cleanup은 오류나 중복 상태를 만들지 않는다.

### Phase 5 STEP 12A Implementation — Deferred Physical Cleanup of Known Pending Clips (ADR-039)

`Core/Projects/ProjectMediaCleanupCoordinator.swift`가 위 안전 조건의 첫 Production 구현이며 `Project.deletedClips`(Durable Pending)만 다룬다. Row 없는 파일 / Project 없는 Directory / 버려진 Workspace의 Scan(ADR-020 Confirmed Orphan Contract)은 **STEP 12B로 명시적으로 유보**되어 아직 구현하지 않았다.

- **Boundaries:** Live Editor Session(= `AppRouter.path`에 `.projectEditor(P)` 존재) 동안 P의 Pending Clip은 절대 물리 정리하지 않는다. Trigger는 두 개뿐이다 — (A) `AppRouter.path`의 `didSet`이 Editor Route 제거를 감지하면 `onProjectEditorRouteRemoved(P)` → `scheduleReconcile(projectID:)`(Fire-and-forget Task, Back은 Disk IO를 기다리지 않음; Sheet / PhotosPicker는 Path를 바꾸지 않으므로 발화하지 않음); (B) `AppEnvironment.init` 마지막의 `scheduleReconcileAll()`(Persistence 준비 뒤, Camera Prewarm과 무관). `ProjectEditorModel`과 View `onDisappear`는 Cleanup을 전혀 모른다.
- **Serialization:** `ProjectLifecycleOperationGate`(Main-Actor FIFO Hand-off Async Lock, Suspension을 가로질러 유지, Boolean Flag 아님)를 Cleanup Pass, `ProjectCompositionCoordinator.compose`(Validate → Materialize → Persist → Promote → A 제거 전체 구간; 2026-10-05 갱신: Validate는 Gate 밖, Gate 안은 Prior 읽기 → Materialize → 단일 Save → 관측 · 분류 → 확인된 A Media 제거 — D8.5b), `ProjectEditorDestination`의 Project Load가 공유한다. Editor Load는 Gate를 기다린 뒤에만 `repository.project(id:)`를 읽으므로 "파일은 지웠고 Row는 아직 Pending"인 중간 Snapshot을 읽어 Autosave로 되살리는 Resurrection Race가 없다(결정적 Race Test로 증명). Route가 이미 Stack에 있으므로 대기 중 새 Pass는 시작되지 않는다. Camera Recording과 Editor Add는 Gate를 잡지 않는다. (2026-10-02 갱신: Editor Add / Replace와 Home Project 삭제는 이제 Gate를 잡는다 — "Lifecycle Gate 적용 범위".)
- **Per-Clip Pipeline(Gate 안):** Live Session 확인 → Project 재로드 → Pending 각각에 대해 (1) Canonical Path 완전 일치(`ProjectMediaStore.committedMediaPath(projectID:clipID:)` = `Projects/<pid>/Media/<cid>.mov`; 불일치는 `nonCanonicalPath`로 Preserve + Log, Store를 호출조차 하지 않음) → (2) `ProjectMediaConsumerGating.awaitIdle(for:timeout:)`(Bounded, 기본 3초; Timeout은 `consumerBusy` Defer) → (3) `ProjectMediaStore.removeCommittedMedia(_:projectID:clipID:)`(Canonical 완전 일치만, Root 밖 / Workspace / Staging / Photos 도달 불가, Missing = Success, 잔존 시 Throw) → (4) Coordinator가 다시 `fileExists == false` 검증 → (5) Repository 재조회 후 여전히 Pending인 경우에만 `finalizeDeletedClip`. 이미 없는 Row는 Idempotent 성공, Active Row(파일 유무 무관)는 절대 Finalize하지 않는다. File 없음은 Crash Recovery(`alreadyAbsent`)로 Finalize 진행, Finalize 실패는 Row Pending + File 없음으로 남아 다음 Pass가 Finalize한다. 한 Clip의 실패는 다른 Clip을 막거나 되돌리지 않는다.
- **Consumer Gate:** `ClipThumbnailService.awaitIdle(for:timeout:)`는 기존 In-flight Map만 관찰(20ms Poll)하며 Request Ordering / Task Group / Cache를 바꾸지 않는다. Ready Cached Thumbnail은 Consumer가 아니다. DEBUG Fake Provider는 Media를 읽지 않으므로 Idle Fallback을 쓴다. 이후 Playback / Export Reader는 같은 Protocol로 참여해야 한다.
- **Maintenance Semantics:** `VlogProject.finalizeDeletedClip(id:)`와 두 Repository 구현 모두 `updatedAt`을 바꾸지 않는다(InMemory / SwiftData Test). `recentProjects()`가 Predicate / Limit 없는 전체 Durable Project 열거이므로 `reconcileAll()`은 이를 재사용한다.
- **Diagnostics:** `MellowLog.app`에 Pass 시작(Pending 수) / Skip(Live Session) / Preserve·Defer 이유 / File 제거·이미 없음 / Finalize / Clip별 실패 / 완료를 짧은 ID Prefix로 남긴다(전체 경로 없음). 사용자 표시는 없다. DEBUG Seam: `-uiTestCleanupDiagnostics`(누적 Counter Overlay), `-uiTestCleanupDelay=<ms>`(Pass Hold), `-uiTestReopenProjectsEntry`(재시드 없는 시작 Reconcile 검증).

### Most-recent Undo Opportunity

**Superseded by ADR-038:** 사용자-visible Undo는 Editor Session Undo / Redo History(시간순 LIFO)이며 "가장 최근 Delete 한 건" 제한과 Undo Window는 폐기되었다. Physical Cleanup 안전 조건과 Process Termination 계약은 유지된다. 아래 원문은 당시 기록이다.

MVP에서는 한 시점에 사용자에게 노출되는 Undo Action은 가장 최근 Clip Delete 한 건이다.

새로운 Clip Delete가 발생하면 이전 Delete의 사용자-visible Undo Opportunity는 종료되지만 이전 Media의 Physical Cleanup은 위 안전 조건을 계속 따른다.

Undo는 짧은 Opportunity로 제공하며 정확한 Window Duration과 표시 시간은 DESIGN Tuning으로 남긴다.

Undo 성공 시 동일 Clip Identity와 기존 Media 및 해당 Clip의 Metadata를 복원하고 새로운 Clip이나 Media를 중복 생성하지 않는다.

Undo Eligibility가 남아 있는 동안 해당 Media를 Physical Delete하지 않으며 Physical Media 삭제 이후에 Undo가 성공하는 구조를 허용하지 않는다.

Project가 Logical Deleted 상태가 되면 그 Project의 Clip Undo도 유효하지 않으며 Undo로 Project를 재생성하지 않는다.

### Undo and Process Termination

Undo / Redo History는 Editor Session-local이며(ADR-038) Editor를 떠나거나 App Process가 종료되면 사용자-visible Undo를 다음 실행까지 유지하지 않는다.

재실행 시 남아 있는 Pending Deletion은 Logical Deletion이 확정된 것으로 Reconciliation하며 Pending 상태를 이유로 Clip을 임의로 다시 표시하지 않는다.

Physical Cleanup은 Undo Opportunity 종료와 별도로 Active Usage, Recovery와 Media Safety 조건을 모두 확인한 뒤 수행한다.

동일 Deletion을 반복 Reconciliation해도 오류나 Duplicate State를 만들지 않아야 한다.

### Undo after Reorder

삭제 시 Original Index와 삭제 당시 이전 / 다음 인접 Clip의 Stable Identity를 보존할 수 있어야 한다.

Undo 복원 위치는 다음 순서로 결정한다.

1. 삭제 당시 이전 인접 Clip이 현재 Project의 유효한 Clip으로 남아 있으면 그 Clip 바로 뒤에 복원한다.
2. 이전 Anchor를 사용할 수 없고 다음 인접 Clip이 유효하게 남아 있으면 그 Clip 바로 앞에 복원한다.
3. 두 Anchor 모두 사용할 수 없으면 Original Index를 현재 Clip 배열의 유효한 삽입 범위로 Clamp하여 복원한다.

두 Anchor가 모두 존재하더라도 Reorder 이후 모호해지지 않도록 이전 Anchor를 우선한다.

복원은 현재 존재하는 다른 Clip의 상대 순서를 유지하며 Undo를 이유로 Unrelated Reorder를 되돌리지 않는다.

구체적인 Undo 데이터 구조, Reference Counter 또는 Lease 구현은 고정하지 않는다.

---

## 61. Project Deletion

Project 삭제는 사용자 Confirmation 이후 실행한다.

### Project Delete Ordering

Project 전체 삭제는 다음 순서를 만족해야 한다.

1. 사용자 Confirmation
2. Project를 Logical Deleted / Invalid Target 상태로 영속적으로 전환
3. 신규 Project-scoped Commit 차단
4. 가능한 Active Producer / Consumer에 Cancellation 요청
5. Clip / Project Metadata 정리
6. Active Usage와 Recovery Requirement가 해제되고 60절의 안전 조건을 충족한 Media부터 Physical Cleanup
7. Cleanup 실패는 재시도 가능하게 유지

Confirmation으로 Delete가 확정되면 해당 Project는 즉시 신규 Commit의 유효한 Target이 아니며 Invalid Target 전환과 Commit 차단 사이에 신규 결과가 적용되는 틈을 허용하지 않는다.

영속적인 Logical Deletion을 확립하기 전에 Metadata 제거 또는 파괴적 Media Cleanup으로 진행하지 않는다.

V1 Projects 화면 삭제의 적용(ADR-036 Revision 1, 2026-11-23): 삭제는 화면이 Idle일 때만 시작되므로 그 Project의 Active Producer / Consumer가 없고, 전체가 공유 `ProjectLifecycleOperationGate` 한 구간 안에서 실행되어 신규 Commit과 겹치지 않는다.

순서는 확인 → Gate 안 Target 재확인(현재 저장 Project가 확인한 ID인지) → 그 ID에 한정된 영속 삭제 표식 기록 → Repository `deleteProject` → Row 부재의 Fresh-read 확인 → `Projects/<ID>/` 제거 → 표식 제거다.

Row 부재를 확인하지 못하면 Media를 지우지 않으며, Media 제거가 끝나지 못하면 표식이 남아 다음 실행의 Startup Maintenance가 Row 부재를 다시 확인한 뒤 그 Directory만 회수한다(Row가 0개여도 동작; 표식이 없는 Directory에 대한 OD-12 보호는 그대로).

ADR-021과의 대응(2026-11-24 정리): ADR-021이 "영속적인 Logical Deleted / Invalid Commit Target을 먼저 확립"하도록 한 목적은 삭제와 겹치는 Producer / Consumer의 늦은 Commit을 막고, Media 정리가 실패해도 삭제된 Project가 다시 나타나지 않게 하며, 재실행 뒤에도 삭제 상태와 남은 정리를 판정할 수 있게 하는 것이다.

V1 Projects 화면 삭제에서는 Idle 조건과 Lifecycle Gate가 겹치는 작업을 없애므로 별도의 중간 상태가 필요 없고, **Project Row 삭제의 Commit 자체가 영속적인 삭제 확립 시점**이다: 그 뒤에는 Project가 다시 나타나지 않으며(Startup Recovery는 Row를 만들지 않는다) Media는 그 뒤에만 지워지고, 남은 정리는 삭제 표식으로 재실행 뒤에 판정 · 재시도된다.

삭제 표식은 남은 정리를 판정하기 위한 기록이지 삭제 확립이 아니다 — Row가 남아 있으면 버려진다.

따라서 확인 뒤 Row 삭제가 Commit되기 전에 App이 종료되면 삭제는 확립되지 않은 것이며 다음 실행에서 Project가 그대로 남는다; 이는 ADR-021에서 Logical Deleted가 영속되기 전에 종료된 경우와 같은 결과이고, 확립된 삭제가 되돌아가는 경우는 없다.

Project Metadata 삭제와 Media File 삭제를 하나의 Filesystem / Database Atomic Transaction으로 가정하지 않는다.

Metadata를 정리하더라도 삭제 상태와 Deferred Cleanup을 재실행 후 판정하는 데 필요한 정보는 유지할 수 있어야 한다.

Media Cleanup이 실패해도 삭제된 Project가 UI에 다시 나타나거나 복구 과정에서 Resurrect되어서는 안 된다.

Logical Project Deletion과 Cleanup은 Idempotent하며 이미 삭제된 Project에 같은 작업을 반복해도 안전해야 한다.

모든 참조와 Recovery 필요가 해제되면 삭제 대상 Project-owned Media의 Cleanup을 재시도할 수 있어야 한다.

Photos Library의 원본 Video와 이미 Photos에 저장 완료된 외부 Export 결과에는 영향을 주지 않는다.

Export Rendering 중 Project Delete가 발생하면 Project는 즉시 Invalid Commit Target이 되고 Export에 Cancellation을 요청하며 Source Media는 Export Consumer가 실제 Release할 때까지 Physical Delete하지 않는다.

Export Rendering 이후 Successful Local Export Artifact가 존재하는 경우에도 Project Delete만으로 Active Photos Save 또는 Share Consumer의 Artifact를 즉시 삭제하지 않는다.

Active Consumer 종료 후에도 Retry 또는 Recovery Requirement가 남아 있으면 Artifact를 보존하고 안전 조건이 모두 해제된 뒤에만 Cleanup한다.

### Project-scoped Operation Validity

Recording, Import, Thumbnail Generation, Preview Preparation, Export 등 Project-scoped Async Operation은 결과 Commit 또는 적용 직전에 Project Liveness / Operation Validity를 검증해야 한다.

유효성 검사와 결과 적용 사이에 Project Delete가 끼어들어 Late Commit이 허용되지 않도록 Repository / Operation Lifecycle / Media Storage 사이에서 조정한다.

삭제된 Project의 Late Result는 Metadata를 등록하거나 Project를 자동 재생성하지 않는다.

Clip을 대상으로 하는 Derived Result는 Project뿐 아니라 Clip의 유효성과 Media Identity도 확인하며 삭제된 Clip을 되살리지 않는다.

Stale Result는 폐기하고 Operation-owned Temporary Media는 Recovery Classification과 Active Usage 해제 여부를 확인한 뒤 안전하게 정리한다.

이 처리는 이미 Committed된 다른 Project나 Draft에 영향을 주지 않는다.

구체적인 Coordinator Type, Generation Counter 또는 Persistence Schema는 강제하지 않는다.

### Recording / Import Finalization and Project Delete

Recording이 종료되어도 Media Commit Lifecycle이 완료되지 않았다면 Finalization Commit 직전에 Project Validity를 다시 확인한다.

Project Delete가 확정된 뒤에는 Logical Invalid Target 상태를 우선 적용하여 Clip Metadata Commit과 Project 재생성을 금지한다. 단, V1 Phase 6 Media Import는 이 Invalid Target 우선 전환을 따로 수행하지 않고 아래 문단의 Gate 순서(ADR-050 050-D D6 "OD-7 Option A")를 따르며, Import가 Commit Section을 이미 잡은 뒤 확정된 삭제는 그 Save가 끝난 뒤에 적용된다.

Import / Normalization / Materialization 도중 Project Delete나 Replacement가 발생하면 V1 Phase 6 Media Import(Select Clips · Editor Add · Editor Replace)는 별도의 Invalid Target 전환이나 능동 Cancellation을 요청하지 않고 공유 `ProjectLifecycleOperationGate` 직렬화와 Gate 안 Target 재확인으로 Late Result의 Metadata Commit과 Project 재생성을 차단한다(ADR-050 050-D D6 "OD-7 Option A", 2026-11-19; 원래 Project Row의 부재가 Target 무효의 증거다).

Commit 전에는 Import가 다음 Target 확인에서 원래 Project 부재를 확인하면 Materialize 전에 멈추고, Import가 Commit Section을 잡은 뒤 확정된 삭제는 그 Save가 끝난 뒤에 적용되며, 대체 Project는 이전 Import의 Clip을 받지 않는다.

지원되는 UI 흐름이 Import 도중 삭제나 대체를 가능하게 하면 능동 Cancellation을 다시 검토하며, Import가 아닌 작업의 일반 Late Result 정책은 이 문단으로 정해지지 않는다.

Operation-owned Staging / Final / Working Media는 ADR-020 Recovery Classification 이후 60절의 Deletion Safety 조건을 만족할 때만 정리한다.

Project Delete 또는 Cancellation만으로 Valid Media를 즉시 폐기하지 않으며 아직 필요한 Recovery Information과 Active Usage를 보호한다.

Import 취소와 Cleanup은 Mellow의 Operation-owned Media에만 적용하며 Photos 원본을 수정하거나 삭제하지 않는다.

### Deletion Reconciliation

App Relaunch 시 영속적인 Logical Deletion을 확인하고 삭제된 Target을 정상 Draft 또는 Clip으로 복구하지 않는다.

Process가 종료되었다는 사실만으로 모든 Media가 Discardable이라고 가정하지 않으며 ADR-020의 Recovery Classification과 현재 Active Usage를 함께 확인한다.

Deferred Cleanup과 실패한 Project Cleanup을 반복해도 다른 Draft를 손상시키거나 이미 삭제된 Artifact의 오류를 반복하지 않는다.

이 계약은 구체적인 Tombstone Format이나 Active Usage 추적 Type을 강제하지 않는다.

---

## 62. Storage Monitoring

`StorageMonitor`는 ADR-024에 따라 Recording, Photos Import / Normalization과 Export 각각의 Operation-aware Storage Preflight를 지원한다. (2026-11-23 문서 대조: `StorageMonitor`라는 Type은 없다 — Recording은 `RecordingPolicy`의 200 MiB 최소 Usable Capacity 검사를, Import는 `ImportCopyAdmission` / `ImportAttemptBoundaryChecker`(ADR-050)를 쓰며 Export는 미구현이다.)

Phase 5 Select-Clips Project Bootstrap Materialization은 `VolumeProjectStorageGate`(Project Media Volume의 Usable Capacity 기준)를 사용하며 승인된 Safety Reserve는 100 MiB(104,857,600 bytes, `ProjectCompositionPolicy.materializationSafetyReserveBytes`)다. Primary Preflight는 첫 Mellow 소유 복사 직전 파일마다 `실제 incoming bytes + Reserve`를 현재 Capacity와 비교하고(System Provider 임시 표현은 계산하지 않음), 이후 Adopt / 승격이 같은 Volume Rename이므로 Commit 직전의 최종 Guard는 추가 Allocation 0 + Reserve만 검사한다(ROADMAP Phase 5 "Project Materialization Storage Technical Gate" 참조). 이 값은 Recording / Import / Export Reserve와 별개다. (2026-10-06 갱신: 이 Phase 5 Admission은 ADR-050 050-C C0 / C0a로 개정이 Accepted되었다 — Transfer · Mellow Root Volume별로 Source Logical Byte + 256 MiB Import Reserve, 크기 · 용량 불명 = Fail-closed; C1 / C2 / C3 / CR이 Import 경로의 이후 검사다(내부 경계 검사기 `ImportAttemptBoundaryChecker`만 구현). 연결은 미구현이며(2026-10-06: C0 / C0a는 아래 추가 갱신대로 구현) 현재 코드는 위 계약을 쓴다; Commit 직전 최종 Guard의 퇴역 시점은 명시되지 않았다.) (2026-10-06 추가 갱신: Primary Pre-copy 검사는 이제 ADR-050 050-C C0(Transfer Volume, Source + 256 MiB Import Reserve, Fail-closed)이고 Adopt의 Copy Fallback에는 C0a(Mellow Root Volume)가 더해졌다; Commit 직전 최종 Guard는 위 100 MiB 그대로다.) (2026-10-06 갱신: Production Select Clips와 Editor Add / Replace는 Phase 6 경로로 전환되어 Commit 직전 100 MiB 최종 Guard를 더 이상 쓰지 않으며 C1 / C2 / C3 / CR이 이후 검사다; 이 Guard는 Phase 6 서비스가 없는 Test 전용 구성과 STEP 12B 충돌 UI Test Seam에만 남는다.)

### Core Requirement

개념적인 Required Free Space는 다음과 같다.

`Required Free Space = Estimated Peak Additional Storage + Safety Reserve`

Estimated Peak Additional Storage는 Final File Size만이 아니라 Operation Lifetime 동안 동시에 존재할 수 있는 Staging, 선택된 Source Materialization, Normalization Intermediate / Output, Temporary Output, Final Output과 Operation-owned Recovery Material을 고려한다.

기존 Committed Media의 크기를 해당 Operation이 새로 요구하는 Additional Storage로 다시 계산하지 않는다.

Safety Reserve는 Estimate 오차, Filesystem Overhead, Metadata Persistence, 예상 밖의 작은 Temporary Growth와 OS / App Headroom을 위한 필수 여유이며 기본값을 0으로 두지 않는다.

정확한 Safety Reserve Bytes, Estimate Formula, Bitrate Constant, Temporary Multiplier와 Warning Threshold는 이 계약에서 숫자로 고정하지 않고 관련 Pipeline Profile과 iPhone 12 측정을 바탕으로 각 Owning Phase Gate에서 결정한다.

Estimate는 안전을 위해 보수적일 수 있지만 모든 Operation에 실제 필요량과 무관한 하나의 과도한 고정값을 적용하지 않고 각 Pipeline의 Peak Additional Storage 특성을 근거로 산정한다.

Estimate 조정을 이유로 승인된 Media Quality 변경, User Media 자동 Cleanup 또는 새로운 Project Limit이 필요해지면 별도 Product Decision과 Replanning을 거친다.

### Operation-specific Estimates

Recording Estimate는 승인된 최대 5초 Capture Profile이 생성할 Media, Staging / Finalization Overhead, Transactional Commit과 Safety Reserve를 고려한다. — V1 Capture는 이 Estimate 대신 고정 규칙을 쓴다(ADR-024 Clarification 2026-11-24): Recording File 생성 전 Staging Volume의 Available Capacity가 200 MiB 이상이어야 하며 정확히 200 MiB는 통과하고 미만이거나 읽을 수 없으면 차단한다(`RecordingPolicy`); Import의 256 MiB Reserve는 별개 정책이다.

Import Estimate는 5초 이하 전체 Source 또는 고른 구간(ADR-058)의 Operation-owned Storage, System PhotosPicker가 Photos Read 권한 없이 전송하는 전체 File의 Transient 복사본, Staging, Normalization Intermediate / Output, Project-owned Working Media, Recovery-safe Overlap과 Safety Reserve를 고려한다(ADR-042).

Picker Transient 복사본은 Operation Lifetime의 Peak에만 포함되고 Commit 이후 보관하지 않으며 Import Estimate는 ADR-022의 Source / Working Media 계약을 따른다. 여기의 "Picker Transient 복사본"의 정의는 ADR-050 050-C "OC-5 Option A"(2026-11-23)를 따른다(Mellow 소유 Transfer 복사본).

Export Estimate는 현재 Immutable Export Snapshot의 Project Duration과 State, 승인된 Export Profile, Temporary Export Output, Final Local Export Artifact, Photos Save / Share Handoff까지 보존할 Local Artifact와 Safety Reserve를 고려한다.

Export Preflight가 성공해도 Photos Library Save가 성공한다고 보장하지 않는다.

Photos Save Failure 후 유지되는 Successful Local Export Artifact도 실제 Storage를 소비하며 Storage Pressure는 unresolved Valid Artifact, Save Retry 또는 Share Artifact를 자동 삭제할 근거가 아니다.

### Available Capacity and Recheck

Storage Preflight는 Operation이 실제로 쓰는 Application Container / Filesystem Volume의 Usable Capacity를 기준으로 판단하고 장시간 유지된 Cached Value만 신뢰하지 않는다.

Preflight는 다른 App과 System의 동시 Storage 사용 때문에 Runtime Disk Full이 발생하지 않는다는 보장이 아니다.

Operation 특성상 필요한 경우 시작 직전, 큰 Derived Output 생성 직전 또는 Required Estimate가 크게 바뀌는 경계에서 Storage를 다시 확인할 수 있어야 하지만 모든 Write마다 Storage API를 호출하도록 강제하지 않는다.

### Operation-scoped Failure

Storage가 부족하면 기본적으로 해당 Operation만 시작하지 않고 Typed Error를 Feature Layer로 전달한다.

Recording Storage가 부족하면 Recording, Progress, 선택한 최대 Duration Timer와 부분 Media Operation을 시작하지 않는다.

Import Storage가 부족하면 Materialization / Normalization을 시작하지 않는다.

Export Storage가 부족하면 해당 Export를 시작하지 않는다.

다른 Operation은 자체 Requirement로 독립적으로 판단하며 Mellow 전체를 Low-storage Fatal State로 전환하거나 기존 Draft 열기, Clip 확인, Metadata-only Editing과 다른 사용 가능한 기능을 자동 차단하지 않는다.

Feature Layer는 사용자가 현재 시작할 수 없는 Operation, 기존 Media가 유지된다는 점과 공간 확보 후 재시도할 수 있음을 이해할 수 있게 전달한다.

정확한 Copy, Alert / Banner / Sheet, Icon과 Button Placement는 이 Architecture에서 확정하지 않고 각 Owning Phase의 Structural UX Gate에 남긴다. Phase 6 Import의 Storage 부족 Presentation은 ADR-042 Revision 4로 확정되었다(`저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`, Media 생성 전 Preflight, Settings Deep Link 없음).

Storage 부족을 이유로 1080p를 720p로 낮추거나 Frame Rate, Audio, Recording Duration, Import Working Media 또는 Export Quality를 자동으로 변경하지 않는다.

Storage-based Quality Mode나 새로운 Project Size Cap은 별도 Product Decision 없이는 도입하지 않는다.

전체 Vlog Duration이나 Clip Count의 임의 Product Limit을 Storage 관리 수단으로 사용하지 않는다.

### Runtime Disk Full and Cleanup Safety

Preflight 이후 Runtime Disk Full 또는 Write Failure가 발생하면 실패 Operation을 성공으로 표시하지 않고 Partial / Incomplete Output을 정상 Clip 또는 Export로 Commit하지 않는다.

기존 Committed Media, 다른 Draft와 Photos 원본은 변경하거나 삭제하지 않는다.

Recording / Import Media는 ADR-020의 Recovery Classification을 적용하고 Project Delete 또는 Late Result Race에는 ADR-021의 Project Validity와 Deletion Safety를 적용한다.

Export Partial Output과 Successful Local Export Artifact는 ADR-025에 따라 구분하고 Valid Unresolved Artifact는 Result Metadata 부재만으로 Orphan 또는 Disposable로 분류하지 않는다.

Final Media가 존재하지만 Metadata Persistence가 Storage 부족으로 실패한 경우 Recovery Candidate로 보존한다.

Cleanup 실패는 재시도 가능해야 하며 Storage Pressure 때문에 Committed Clip, Draft, Project-owned Valid Media, Recovery Candidate, Undo Candidate, Active Usage Media 또는 다른 Project Media를 자동 삭제하지 않는다.

자동 Cleanup은 ADR-020 / ADR-021에 따라 Recovery가 필요하지 않고 Undo / Active Usage / 다른 Reference가 없다고 안전하게 확인된 Disposable Temporary Artifact 또는 Confirmed Orphan에만 적용한다.

Recovery Classification을 생략하거나 불명확한 Media를 공간 확보 목적으로 삭제하지 않는다.

---

### Editor Add Clip Append Contract (ADR-037)

Project Editor의 Add Clip(`+`)은 Project Composition(Select Clips)과 같은 Boundary를 재사용한다: `ProjectMediaSelecting`(System PhotosPicker, Broad Photos Read Permission 없음, Session-isolated Cancel), `Phase5ReadyMediaValidator`, `ProjectStorageGating`(Pre-copy Admission + 승인된 100 MiB Reserve), `ProjectMediaStore` Workspace / Materialization, ADR-020 Transactional Commit.

Operation Semantics만 다르다: CREATE / REPLACE-project가 아니라 **APPEND-to-current-project**다. 새 Clip은 현재 Persisted Project의 논리적 마지막 Clip 뒤에 Picker 선택 순서로 `sortOrder`를 부여받으며 기존 Clip Identity / 순서 / Trim / Framing / Orientation은 변하지 않는다. 대체 Project, Safe Atomic Replacement, 두 번째 Current Project를 만들지 않는다.

All-or-nothing: 선택 항목 중 하나라도 `invalid` 또는 `requiresImportPreparation`이면 Materialize / Persist 없이 현재 Project를 그대로 두고 Workspace를 폐기한다. (**ADR-042 Revision 3, 2026-09-17 — Phase 6 구현 요구:** Duration-ineligible 항목(1.0초 미만 / 5.0초 초과)은 Transaction 전에 Per-item으로 제외되고 통합 안내로 알리며, 남은 Accepted Set(Phase-5-ready + Normalization-required 혼재 가능)에 이 Atomicity가 적용된다 — Accepted Set 안의 실패는 여전히 부분 Append를 남기지 않는다. 현재 Phase 5 코드는 첫 Non-ready 항목에서 전체를 거부한다.) Commit 순서는 Workspace → Validate All → Admission → Materialize → Appended Project State → Persist → Read-back Verify → Cleanup이며, Persist 실패 시 부분 Append된 논리 Project를 노출하지 않고 Materialize된 새 Copy만 정리한다. Photos 원본은 어떤 경로에서도 수정 / 삭제하지 않는다.

Phase 6 소유 준비(4K → 1080p, HDR → SDR, Frame-rate Normalization, Portrait Source의 Transform Bake; Long-source Segment는 ADR-042 당시 제외되었다가 ADR-058로 Phase 6 Import Pipeline에 추가되었고, Non-portrait(Landscape / Square) Source는 ADR-043 Revision 1로 제외)는 이 계약에 포함되지 않으며 Camera Recording은 계속 Photos에만 저장되고 어떤 Project에도 자동으로 붙지 않는다.

Phase 5 STEP 13 Implementation — Replace Transaction (ADR-040): `ProjectEditorModel.replaceSelectedClip()`은 Add와 같은 Acquisition 경로(`acquireClips` — Workspace → Selector Session `selectionLimit: 1` → `prepareClips` Validate / Materialize)를 공유하고 `acquisitionMode = .replace(clipID)`로 Add와 하나의 Transaction State를 쓴다(진행 중 Add / Delete / Reorder / Undo / Redo / 두 번째 Replace 거부, Picker 1개). 반환 Source가 정확히 1개가 아니면 실패다. `VlogProject.replaceClip(id:with:)`(B → `deleteClip` 규칙으로 Pending, D를 B의 Index에 삽입, `sortOrder` 정규화)를 적용해 `commitEdit(.replace)`(Persist 1회 + Read-back, Selection D)로 커밋하며, 실패 시 D 파일만 `discard`한다. (2026-10-02 갱신: Save 시도 뒤의 실패에서는 새 파일을 지우지 않고 보존한다 — ADR-050 050-D D8.0 "Save 뒤 Media 보존 수리"; Save 시도 전 실패만 기존대로 정리한다.) Undo / Redo는 일반 `commitHistory` 경로(D는 Pending 유지, B / D Identity 교대)이고, Media Lifetime은 Pending Retention + STEP 12A(Final: B Metadata Finalize / Undone: D 파일 삭제 + Finalize) + STEP 12B(Commit 전 Crash로 남은 D 파일 회수)로 완결된다 — 새 Cleanup 경로 없음. 하나의 `EditorPhotosPickerHost`가 `PhotosVideoSelector.maxSelectionCount`(Session별, Resolve 시 nil)로 Add / Replace를 구분한다. DEBUG Seam: `-uiTestUnavailableClips=<positions>`(Fake Checker), `-uiTestRemoveActiveClipMedia=<clipUUID>`(Active Clip 하나의 Canonical 파일만 제거하는 실기기 Fixture Primitive, Metadata 불변).

Phase 5 STEP 11 Implementation: Add Transaction은 `ProjectEditorModel.addClips()`가 소유하는 하나의 직렬화된 Editor Mutation이다(`isAddingClips` 동안 Reorder / Delete / Undo / Redo / 두 번째 Picker 거부). 순서: Workspace → Editor 전용 `PhotosVideoSelector`(Session-isolated Cancel, Per-file Pre-copy Admission) → `ProjectClipAppendCoordinator.prepareClips(for:sources:)`(Reserve Guard → Validate ALL → Materialize ALL into `Projects/<현재 pid>/Media/<cid>.mov`, 실패 시 이 Operation의 파일만 `removeMedia`) → `VlogProject.appendClips` → `commitEdit(.add)`(Persist 1회 + Read-back) → Workspace 폐기. Persist 실패는 이전 State / Selection 복귀 + 새 파일 제거(기존 Media 불변, Pending Deletion 생성 없음). (2026-10-02 갱신: Save 시도 뒤의 실패에서는 새 파일을 지우지 않고 보존한다 — ADR-050 050-D D8.0 "Save 뒤 Media 보존 수리"; Save 시도 전 실패만 기존대로 정리한다.) **History-retained Media Lifetime:** Undo Add는 새 Clip을 Pending-deleted(Inactive, Durable, 위치 Anchor 기록)로 유지하고 파일을 지우지 않으며 Redo Add는 같은 Row / 파일을 Active로 되돌린다; Session 종료 후 남은 Undone-Add Clip은 재표시되지 않고 Durable Pending으로 남아 STEP 12 Physical Cleanup의 대상이다(`finalizeDeletedClip` 미호출).

Phase 6 Editor Add / Replace Implementation(2026-10-06, Needs Device Test): 위 Validate-All / 첫 Non-ready 전체 거부 · `prepareClips` · 최종 Guard 경로는 Production에서 더 이상 쓰이지 않는다. `ProjectEditorModel`은 Route Identity와 `ImportOperationActivity` 등록을 Picker 전에 잡고, Workspace → 같은 Selector Session(C0 / C0a) → `ImportSelectionPreflight`(Add 여러 항목은 Per-item 제외, Replace와 한 항목은 Single-candidate) → 제외 복사본 제거 → `ImportRetryController`(공유 `ImportOperationPresenter`의 Sheet · Retry · 취소)로 진행하며, 선택부터 종결 처리까지(Retry 대기 포함) 변경 · 선택 · Drag · Back을 막고 `completed` 전까지 마지막으로 확인된 Timeline을 보인다. Add는 Accepted Set 순서, Replace는 ADR-040 Identity · 같은 Index · Pending-deleted 규칙을 따르며 Undo / Redo · Pending Retention · STEP 12A / 12B Media Lifetime은 위와 같다. Editor Route 제거는 Picker에서 아직 전송되지 않은 Session을 취소로 끝내고, 제거된 Route에서는 늦은 Picker 결과로 Attempt를 시작하지 않으며, 진행 중 Attempt는 취소하지 않는다; 기존 Editor 종료 정리는 해당 Import가 끝난 뒤 Gate를 잡지 않은 대기 후에 예약된다(ADR-050 050-D D7b Editor 결정 3).

---

## 63. Permissions Architecture

Permission Logic을 SwiftUI View마다 반복 구현하지 않는다.

`PermissionService`가 다음 권한 상태를 관리한다. (2026-11-23 문서 대조: `PermissionService`라는 Type은 없다 — 권한 상태는 Camera(`CameraCaptureService`), Microphone(`MicrophoneAuthorizationProviding`), Photos Add(`PhotosLibrarySaving`) 경계가 각각 제공한다.)

- Camera(필수)
- Microphone(선택, ADR-033)
- Photos Add(Direct Camera Save용, 가장 좁은 Add-to-library 권한)
- Photos Save / Import 관련 권한은 각 Owning Phase의 계약을 따른다

`OnboardingStateStore`(또는 동등한 영속 저장 단위)가 앱 수준에서 First-Run Onboarding 완료 상태를 관리한다. (2026-11-23 문서 대조: 구현은 App-level UserDefaults Flag와 Version이다.)

Onboarding은 실제 권한 자체를 시작하는 단계가 아니라 사용자 동의/예상 동작 설명 단계이다. ADR-033에 따라 첫 실행은 `Camera → Microphone → Photos Add` 순서로 각 Capability를 설명한 뒤 한 번에 하나씩 시스템 요청하며 iOS 권한 Sheet를 동시에 띄우지 않고 Location은 요청하지 않는다.

Photos Video Import는 가능한 한 System Photos Picker를 사용하여 광범위한 Photos Read Permission 의존성을 최소화한다.

Direct Recording Ready 상태는 ADR-033에 따라 Camera Authorization 허용, Photos Add Authorization 허용, Required Capture Device 사용 가능, Capture Session 구성 성공과 upright Portrait 자세를 요구하며 유효한 Project를 요구하지 않는다.

Camera 또는 Photos Add Permission이 Denied / Restricted이면 Capture Pipeline이나 Recording Timer를 시작하지 않고 Typed Permission Failure와 Settings Recovery를 Feature Layer에 전달하며 반복 요청 Loop를 만들지 않는다.

Microphone은 선택 권한이다. Denied / Restricted이면 무음 Video Recording을 허용하고 `mic.slash` 상태를 표시하며 Control Tap은 `.notDetermined` → 요청, `.denied` → Settings, `.restricted` → 설명, `.authorized` → 일반 상태로 동작한다. 이전의 "Video-only Fallback 없음" 규칙은 ADR-033으로 대체되었다.

Onboarding은 완료 기록이 없고 Camera, Microphone, Photos Add 가운데 하나라도 아직 결정되지 않은 경우에 표시하며 세 권한이 모두 결정되어 있으면 사용자 동의 상태 저장만 완료하고 ADR-032의 Portrait Camera로 즉시 진행한다(ADR-033).

Camera 권한이 허용된 상태에서는 Splash / Onboarding 단계에서 Camera Capture Service 준비를 사전 구성할 수 있으나 실제 미리보기 및 캡처는 Camera 화면 진입 시점에서만 시작해야 한다.

ADR-032에 따라 V1의 Application Root는 Portrait Camera이며, App Launch나 Camera 표시 자체가 비어 있는 Vlog Project를 저장하는 사유가 되지 않는다.

Photos Video Import는 Camera / Microphone Authorization과 결합하지 않고 자체 Photos Picker / Permission 계약을 따르며 Camera 또는 Microphone Permission 문제로 차단하지 않고 Audio Track이 없는 Source도 허용한다.

---

## 64. Error Architecture

Low-level Apple Framework Error를 사용자 UI에 직접 노출하지 않는다.

Typed Application Error를 사용한다.

### Candidate Error Types

- `cameraUnavailable`
- `cameraPermissionDenied`
- `microphonePermissionDenied`
- `recordingInterrupted`
- `recordingFailed`
- `mediaImportFailed`
- `unsupportedMedia`
- `insufficientStorage`
- `previewFailed`
- `exportFailed`
- `photosSaveFailed`
- `projectCorrupted`

Technical Error 정보는 Logging에 기록할 수 있다.

사용자에게는 `DESIGN.md`에서 정의한 Error UX에 맞는 메시지를 제공한다.

---

## 65. Swift Concurrency

Mellow는 Swift Concurrency를 기본 비동기 모델로 사용한다.

UI State 변경은 Main Actor에서 수행한다.

File System과 Media Processing은 Main Actor 밖에서 수행한다.

Camera Session Operation은 안전한 Serial Execution Context에서 관리한다.

Thumbnail 생성, Media Import, Composition 생성, Export 준비가 Main Thread를 Block하지 않아야 한다.

---

## 66. Cancellation

사용자가 Import, Preview 준비 또는 Export Flow를 종료한 경우 취소 가능한 작업은 중단할 수 있어야 한다.

Task Cancellation을 무시하고 불필요한 Media Processing을 계속 수행하지 않는다.

취소된 Temporary Media는 안전하게 정리한다.

Recording / Import의 Temporary Media는 취소 또는 실패 사실만으로 폐기하지 않으며 25절과 59절에 따라 Recovery Candidate 여부와 Source Ownership을 먼저 확인하고 Discardable Artifact만 정리한다.

Cancellation은 Cooperative하므로 요청 사실만으로 Active Producer / Consumer가 종료되거나 Media를 Release했다고 간주하지 않는다.

Project Delete로 취소된 작업도 60절과 61절의 Validity 및 Deletion Safety 조건을 따르며 Source Media를 사용하는 동안 Physical Cleanup을 지연한다.

Recording Stop은 일반 Task Cancellation과 별개의 Camera Operation으로 관리한다.

---

## 67. App Lifecycle

Camera Session은 App Lifecycle에 맞게 시작하고 중지한다.

앱이 Background로 이동한 상태에서 Camera Recording을 계속한다고 가정하지 않는다.

Recording 중 App Lifecycle / Capture Session / System Interruption, Camera Resource Unavailable 또는 Unexpected Termination이 발생하면 Capture Operation을 안전하게 Stop / Cancel / Finalize 가능한 경로로 이동한다.

Interruption을 Successful Manual Stop 또는 Successful selected-maximum Auto-stop으로 표시하지 않고 H04의 Completion Haptic을 자동 적용하지 않는다.

Interruption으로 생성된 Media는 ADR-020의 Transactional Commit / Validation / Recovery를 따르며 Invalid / Incomplete Media는 정상 Clip으로 Commit하지 않는다.

Interrupted Result의 Late Commit은 ADR-021의 Project Validity / Late Result / Deletion Safety 계약을 따라야 하며 현재 Project나 다른 Draft를 되살리거나 변경하지 않는다.

Valid Partial Media의 최종 보존 / Commit / 폐기와 Direct Capture Minimum Valid Clip Duration은 ADR-033으로 확정되었다(1.0초 이상 + Finalization 성공 시 Photos 저장, 미만 폐기). Imported Photos Source의 최소 길이는 ADR-042로 1.0초로 확정되었다.

Interruption 상태는 Feature Layer에 전달한다.

---

## 68. Export and Background

전체 Vlog 길이에는 제한이 없으므로 Export가 길어질 수 있다.

iOS가 Background Processing을 무제한 허용한다고 가정하지 않는다.

MVP의 Background Export 지원과 Export 중 앱이 Background로 이동했을 때의 Result Workflow 정책은 Pending이며 실제 Device Test 결과를 바탕으로 별도로 결정한다.

---

## 69. Logging

System Logging은 `OSLog` 기반으로 구성한다.

### Logging Categories

- App
- Camera
- Recording
- Import
- Persistence
- Preview
- Export
- Storage

사용자의 실제 Video Frame 또는 Audio Content를 Logging하지 않는다.

Production Log에 불필요한 Personal Media 정보나 전체 Local Path를 기록하지 않는다.

---

## 70. Privacy

Mellow의 MVP Media Processing은 Local-first 원칙을 따른다.

다음 작업은 Server Upload 없이 iPhone에서 수행한다.

- Camera Recording
- Video Import
- Trim
- Framing
- Preview
- Export

사용자의 Video 또는 Audio를 Mellow Server로 자동 Upload하지 않는다.

---

## 71. Analytics

Third-party Analytics SDK는 MVP의 기본 Dependency로 추가하지 않는다.

Analytics 사용 여부가 제품적으로 결정되기 전까지 Tracking System을 Architecture 필수 요소로 만들지 않는다.

향후 Analytics가 필요하면 별도의 Analytics Boundary를 추가한다.

---

## 72. Dependency Injection

Service Instance를 SwiftUI View 내부에서 반복 생성하지 않는다.

App Startup에서 `AppEnvironment` 또는 유사한 Dependency Container를 구성한다.

### Primary Dependencies

- ProjectRepository
- MediaStore
- CameraCaptureService
- VideoImportService
- ThumbnailService
- PreviewService
- ExportService
- PhotoLibraryService
- PermissionService
- OnboardingStateStore
- StorageMonitor

Production과 Test에서 서로 다른 구현을 주입할 수 있어야 한다.

---

## 73. Navigation

Navigation은 SwiftUI Native Navigation을 사용한다.

MVP에서 Third-party Navigation Framework를 추가하지 않는다.

전역 Navigation State가 필요한 경우 얇은 `AppRouter`를 사용할 수 있다.

Feature State가 다른 Feature의 Concrete SwiftUI View를 직접 생성하는 구조를 피한다.

---

## 74. Physical Device Testing

Camera와 실제 Video Processing이 핵심인 Mellow에서는 Simulator만으로 기능 완료를 판단하지 않는다.

Primary Physical Test Device는 iPhone 12다.

### iPhone 12에서 반드시 검증할 항목

- App Launch
- SwiftUI Navigation
- Rear Camera Preview
- Front Camera Preview
- Rear 1× Wide Device Selection
- Rear Preview / Active Recording Continuous Zoom과 1× Minimum / 승인된 Maximum Clamp
- Zoom 중 동일 Clip / Timer / Operation 유지와 Mid-record Rotation 시 Zoom 유지
- Rear Camera Recording
- Front Camera Recording
- Front Preview / Direct-recorded Result Mirroring Parity
- Camera Switching
- Camera / Microphone Permission Denied 상태에서 Direct Recording 차단과 Photos Import 독립성
- 1080p 30 fps Recording
- 선택한 최대 Duration 자동 종료
- Microphone Audio
- Portrait 9:16 Recording
- Landscape 16:9 Recording
- Portrait / Landscape Orientation Start Gate, Landscape Left / Right와 Face Up / Down / Unknown 처리
- Mid-record Rotation 중 Recording / Project Orientation 유지와 다음 Recording Eligibility 재확인
- Recording Interruption의 Successful Completion 분리와 ADR-020 / ADR-021 Media Safety
- Photos Video Import
- 4K Source Import
- 4K SDR / HDR / Dolby Vision Source의 1080p-class / 30 fps / SDR Working Media Processing
- Normalization 이후 Source Orientation과 Framing 가능 영역 보존
- Trim
- Framing
- Multi-clip Preview
- 1080p Export
- Photos Save
- Share Sheet
- Draft Recovery
- Large Project Behavior
- Recording / Import / Export Operation-aware Storage Preflight와 Estimate 대비 실제 Peak Additional Storage
- Runtime Disk Full, Retry와 Recovery Candidate / Existing Media 보호
- Storage Pressure에서 안전하게 분류된 Disposable Artifact만 Cleanup되는지 확인
- Storage Error Handling
- Haptic Feedback

iPhone 12에서 반복적으로 Frame Drop, UI Freeze, Memory Pressure 또는 비정상적인 발열이 발생하는 구현은 최적화 대상이다.

---

## 75. Unit Tests

다음 Logic은 AVFoundation Hardware 없이 Unit Test할 수 있어야 한다.

- Clip 최대 5초 Validation
- Project Duration 계산
- Clip Reorder
- Clip Delete / Undo State
- Draft Metadata
- 자동 Project Display Name
- Project Orientation Policy
- Trim Range Validation
- Normalized Framing
- Export Canvas Size
- Export Profile
- Recording / Import / Export Storage Requirement Policy
- Estimated Peak Additional Storage와 Safety Reserve 계산 경계
- Operation-scoped Insufficient Storage State
- Error Mapping

---

## 76. Media Integration Tests

작은 Video Fixture를 이용해 실제 AVFoundation Media Pipeline을 검증한다.

### Test Areas

- Clip Trim
- Multiple Clip Composition
- Clip Order
- Portrait Composition
- Landscape Composition(Landscape Project 복원 이후; ADR-043 Revision 1: V1 Photos Import는 Landscape / Square Source를 받지 않음)
- Non-portrait Presentation Source(Landscape / Square)의 Preflight 제외 및 Portrait 항목 계속 진행(ADR-043 Revision 1; `presentationHeight > presentationWidth` Presentation Geometry 기반 결정적 Test)
- Unsupported Codec Source(ProRes / ProRes RAW / MJPEG / 기타 / Unknown)의 Preflight 제외와 H.264 / HEVC Family 계속 진행, Codec Family의 Normalization 미유발, Orientation / Normalization 사유보다 앞선 순서(ADR-046)
- Direct-camera H.264 명시 요청 · Default 비의존 · 불가 시 안전 실패 · Fallback 없음 · QuickTime `.mov` 출력 · 기존 Capture 동작 보존(ADR-046)
- Unsupported Container Source(MP4 / ISO BMFF / Unknown)의 Preflight 제외 및 QuickTime 항목 계속 진행, 확장자 비권위, Remux 경로 없음(ADR-044; 실제 Brand 기반 결정적 Test); 단일 항목 / Replace 후보 거부 시 `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.` + 기존 Clip · Media · Metadata · 순서 · Slot 보존(ADR-044 Revision 1)
- Audio Track 유지
- Normalization Audio(ADR-048): Audio 없음 → 출력 Audio 없음; AAC Passthrough; LPCM / ALAC / APAC / 기타 알려진 non-AAC → `audioTranscode`와 AAC-LC 48 kHz(Mono 96 kbps, 2채널 Stereo 128 kbps, 2채널 초과 명시적 Stereo Downmix); 알 수 없거나 모순된 Audio Facts의 Preflight 거부
- Working-raster Feasibility(ADR-048): 1080×1081의 Preflight 거부와 정렬 후 Portrait을 유지하는 인접 Raster(예: 1080×1082, 2160×2164)의 허용, Crop / Pad / 늘리기 / Upscale 우회 없음
- 출력 Frame Duration 유도(ADR-048): 유효한 `minFrameDuration` 우선, 부재 시 Nominal Frame Rate(24 / 29.97 / 60 fps), 둘 다 부재 시 30 fps, 30 fps 초과 출력 없음
- 순수 Cadence Scheduler(ADR-048 Revision 1): 완전히 정렬된 Source Cadence; Jitter로 빠진 Target 하나; 빠진 Target 여러 개; Target 사이의 여러 입력 Frame(가장 늦은 Frame 선택, 대체된 Frame 생략); 0의 첫 Frame; 0 이하에 Frame이 없으면 Typed 실패; 정확한 Rational Timescale; 24 / 25 / 29.97 / 30 fps Plan; 마지막 부분 Frame Duration; 정확한 Session 종료 시각 이상에는 Target 없음; 미래 Frame 선택 없음; Scheduling과 무관한 결정적 결과
- 정확한 Cadence Validation(ADR-048 Revision 2): 짧은 마지막 Sample로 평균 / Metadata Rate가 30.5를 넘지만 Grid가 정확한 출력의 통과; `2d` 간격 · 중복 · Grid 밖 Timestamp의 거부; 평균 Rate가 거부 조건이 아님
- Aperture / Tone-map 경로(ADR-049): Full / 중앙 소수 원점 홀수 / 정수 Offset / 형식 오류 Aperture Facts; 사유 없는 Non-full → Fast Path; 사유 있는 Full-aperture HDR · SDR → 내장 경로; 사유 있는 Non-full SDR Rec.709(10-bit 포함) → Geometry 전용 경로; 사유 있는 Non-full HLG / PQ / Rec.2020 / Dolby Vision / 미증명 색 → 기존 Invalid / Unsupported 거부와 Media Operation 없음; 성공한 두 정규화 경로의 출력 계약 동일
- 여러 Description / Normalization Transform(ADR-049 Revision 1): Description 하나와 일치하는 여러 Description; 뒤 Description의 Full ↔ Non-full 또는 SDR ↔ HLG / PQ / Rec.2020 / Dolby Vision 변경; 없거나 신뢰할 수 없는 뒤 Description; 축 정렬이 아닌 Transform의 Case A Fast-path 유지; Identity / 1/4 회전 / Mirror / Translation / 유한한 축 정렬 Scale 정규화; 허용 오차 경계 양쪽; Shear · 회전 · 비유한 · 비가역 거부와 Media Operation 없음; Runtime Source / Plan 불일치
- Fill + Crop
- 4K Input to 1080p Output
- SDR / HDR / Dolby Vision 및 High-resolution Source의 SDR Working Media Normalization
- 30 fps 초과 Source의 30 fps Working Media Validation
- Source Presentation Transform 및 Aspect Mismatch에서 Framing 영역 보존과 Project Crop bake-in 방지
- SDR 변환 실패의 Final Validation 거부와 Valid Source / Recovery Candidate 보존
- 동일한 Project State의 Preview / Export SDR Color 및 Framing Parity
- 30 fps Output
- Export File 생성
- Recording / Import Media Commit의 Failure Boundary A–H
- Materialization 이후 Metadata Persistence 실패와 Relaunch Recovery
- Normalization 실패 시 Valid Source 보존
- Normalization 출력의 SDR Working Media Contract(QuickTime · avc1 8-bit · 709 / 709 / 709 · HDR 신호 없음 · Identity · Portrait · ≤ 30 fps · Duration `source..source + 1/30 s`) 수락 / 거부와 Fast-path Copy 비적용(ADR-045) — ADR-048 Revision 2: `≤ 30 fps`는 계획 Frame Duration과 정확한 Presentation-time Grid로 검증하며 평균 / Metadata Rate 상한이 아니다
- Cancellation Token Idempotency, `finishWriting` 이후 취소의 미Publish, Partial Output Cleanup Idempotency(ADR-045)
- `PhotosPicker` `preferredItemEncoding == .current` 불변조건(ADR-045)
- Reconciliation 반복 시 Duplicate Commit 방지
- Recovery Classification 이후 Cleanup과 Cleanup Idempotency
- Missing / Corrupt Media와 Multiple Draft Isolation
- Project Delete와 Recording / Import Finalization의 Late Commit Race
- Undo Eligibility 및 Active Usage에 따른 Deferred Physical Delete
- Pending Deletion의 Process Termination / Relaunch Reconciliation
- Export Snapshot 불변성과 Source Media Release 전 Cleanup 차단
- Preview Mutation Invalidation 및 Stale Derived Result 폐기
- Project Delete Cleanup 실패와 Idempotent Retry
- Recording / Import / Export Storage Preflight 실패와 Operation 미시작
- Preflight 이후 Runtime Disk Full에서 Partial Output 비Commit과 Existing Media 보호
- Metadata Persistence Storage Failure에서 Final Media의 Recovery Candidate 보존
- Storage Pressure Cleanup의 Safe Classification, Multiple Draft Isolation과 Idempotent Retry
- Cadence Grid와 Frame Hold(ADR-048 Revision 1): 실제 또는 그와 같은 Jitter를 가진 Source의 내장 HDR 경로와 SDR Geometry 경로; 유지된 Frame이 같은 Image 내용과 인접한 정확한 Grid Presentation Time을 가진 서로 다른 두 Sample이 됨; 모든 Target을 Writer가 받아들임; Audio 불변; 엄격한 Cadence Validator 통과; 실패 / 취소 Cleanup 유지; H.264 SDR Rec.709 출력 계약 유지
- Exact Cadence Validation과 앞쪽 빈 구간(ADR-048 Revision 2): Grid 지점 바로 뒤에서 끝나는 짧은 출력이 평균 / Metadata Rate 30.5 초과에도 통과; 첫 실제 Frame이 0 이후인 Source가 Publish 전에 Typed Error로 실패(검은 Lead-in 없음); 마지막 Target 생략 · Session 종료 단축 우회 없음

Media Commit의 기본 Failure Boundary 검증은 Recording을 구현하는 Phase 4부터 수행하고 Phase 6에서 Import에 적용하며 Phase 10에서 반복 Relaunch와 복합 실패 조건을 강화한다.

Repository에 지나치게 큰 Test Video File을 포함하지 않는다.

---

## 77. UI Tests

UI Test에서는 실제 Camera Hardware 대신 Test Double을 주입할 수 있는 구조를 만든다.

다음 Flow를 자동 검증할 수 있는 방향을 목표로 한다.

- Splash / First-Run Permission Onboarding
- Portrait Camera Root
- Camera Chrome Projects Access → 전용 Pushed Projects 화면 `.projectsEntry`(ADR-035 Destination / ADR-036 Content: 항상 `Start New Project` + `Load Existing Project`(저장 Project 있을 때만 Enabled, ProjectEditor 직접 열기) + 대체 확인, `Camera → 프로젝트 → ProjectEditor` Back Semantics)
- Mock Recorded Clip 추가
- Mock Imported Clip 추가
- Clip Reorder
- Clip Delete + Undo
- Trim
- Preview 진입
- Export Success
- Recent Project Recovery

---

## 78. Build Quality

새 기능 구현 후 최소한 다음 검증을 수행한다.

- Xcode Build
- Unit Tests
- 관련 Integration Tests
- Compiler Warning 확인
- `git diff --check`

Camera, Orientation, Media Import 또는 Export 변경사항은 Physical iPhone Test를 추가한다.

---

## 79. Swift Concurrency Safety

Swift의 Concurrency Warning을 초기부터 무시하지 않는다.

Actor Isolation과 MainActor 경계를 명확하게 관리한다.

단순히 Compiler Warning을 제거하기 위해 `@unchecked Sendable`을 남용하지 않는다.

AVFoundation 객체가 임의의 Thread에서 안전하다고 가정하지 않는다.

---

## 80. Third-party Dependencies

MVP에서는 Third-party Dependency를 기본적으로 사용하지 않는다.

새 Dependency를 추가할 경우 다음 기준을 검토한다.

- Apple Native API만으로 해결하기 지나치게 어려운가
- 장기 유지보수가 가능한가
- Privacy Risk가 없는가
- App Size에 미치는 영향이 적절한가
- License가 적절한가
- Library가 사라져도 교체 가능한 구조인가

Third-party Dependency 도입 전 이유를 `DECISIONS.md`에 기록한다.

---

## 81. Architecture Decision Records

중요한 Architecture Decision은 `DECISIONS.md`에 기록한다.

### ADR 대상 예시

- iOS 18 Minimum Deployment Target
- iPhone 12 Quality Baseline
- SwiftData 사용
- 1080p 30 fps Working Profile
- Camera Recording Pipeline
- Imported Media Storage Strategy
- Re-trim Policy — Resolved by ADR-042(Project-owned Clip Media 범위 안)
- Export Codec
- HDR Policy
- Background Export Policy
- Third-party Dependency 도입

---

## 82. Confirmed Technical Decisions

현재 확정된 기술 방향은 다음과 같다.

- Mellow는 iPhone-first Native Application이다.
- Swift를 사용한다.
- UI는 SwiftUI를 사용한다.
- Minimum Deployment Target은 iOS 18.0이다.
- Mellow의 공식 Device Quality Baseline은 iPhone 12 이상이다.
- Primary Physical Test Device는 iPhone 12다.
- Camera와 Media 핵심 기능은 Physical iPhone Test를 필수로 한다.
- Mellow MVP의 표준 Video Resolution은 1080p다.
- Portrait Project Output은 1080 × 1920을 사용한다.
- Landscape Project Output은 1920 × 1080을 사용한다.
- 기본 Frame Rate는 30 fps다.
- Mellow Camera는 MVP에서 1080p 30 fps를 기본으로 촬영한다. Capture 출력은 QuickTime `.mov` · H.264 · SDR로 고정되며 Session 구성 시 H.264를 명시 요청하고 불가 시 안전 실패한다(HEVC / ProRes Fallback 없음, ADR-046; Phase 6 Task 29b로 구현 — `bfc4451`).
- MVP에서 720p Export를 제공하지 않는다.
- MVP에서 4K Export를 제공하지 않는다.
- MVP에서 60 fps Export를 제공하지 않는다.
- 4K를 포함한 고해상도 Photos Video를 Import할 수 있다.
- SDR, HDR / Dolby Vision 및 30 fps 초과 Source Import를 허용한다.
- V1 Photos Import는 `presentationHeight > presentationWidth`인 Portrait Presentation Source만 받아들이며 Landscape / Square(Non-portrait Presentation) Source는 Preflight에서 제외한다(ADR-043 Revision 1).
- V1 Photos Import는 실제 Container가 QuickTime Movie인 Source만 받아들이며(H.264 / HEVC) MP4 / ISO BMFF / 기타 / Unknown Container는 신뢰성 있는 Container Inspection으로 Preflight에서 제외하고 Remux / Container 변환을 제공하지 않는다(ADR-044).
- V1 Photos Import는 Video Codec이 H.264(`avc1` / `avc3`) 또는 HEVC(`hvc1` / `hev1`) Family인 Source만 받아들이며 ProRes / ProRes RAW / MJPEG / 기타 / Unknown Codec은 Preflight에서 제외한다(ADR-046; Codec Family는 Normalization 사유가 아님).
- Photos Video는 1.0초 미만이면 Import하지 않고(ADR-042) `1.0s <= duration <= 5.0s`이면 Source 전체를, 5.0초 초과이면 사용자가 고른 1.0–5.0초 구간만(ADR-058) 1080p-class / 30 fps / SDR Working Media로 정규화한다. Source Reference는 없다.
- Working Media는 Source Presentation Aspect Ratio와 Framing 가능 영역을 보존하며 Project Fill + Crop을 bake-in하지 않는다.
- MVP Preview와 Export는 SDR이며 HDR Export는 MVP에서 제공하지 않는다.
- Individual Clip Preview, Full Vlog Preview와 Export는 Canonical Composition Semantics를 사용하여 Clip Order, effective Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, SDR Interpretation과 Audio Inclusion을 같은 의미로 적용한다.
- Photos 원본 Media는 변경하지 않는다.
- Metadata는 SwiftData를 사용한다.
- 실제 Video File은 File System에서 관리한다.
- Draft Media는 Application Support에 저장한다.
- Absolute File Path를 SwiftData에 저장하지 않는다.
- Camera Session은 SwiftUI View에서 분리한다.
- MVP Recording은 `AVCaptureMovieFileOutput`을 우선 사용한다.
- Clip 최대 5초 Rule은 Domain과 Capture Pipeline 모두에서 강제한다.
- Front Camera와 Rear Camera를 지원한다.
- Recording 중 Camera Switching은 허용하지 않는다.
- Rear Camera는 기본 1× Wide를 사용하고 Preview와 Active Recording에서 1× 이상 Continuous Zoom을 지원한다.
- Rear Zoom은 Phase 3에서 승인한 Maximum Product Quality Limit으로 Clamp하며 0.5× Ultra Wide / Telephoto / Lens Selector와 Front Camera Zoom은 MVP에서 제공하지 않는다.
- Rear Zoom은 동일 Recording / Clip / Operation Identity와 선택한 최대 Duration Timer를 유지하며 Phase 7 Editing Framing과 별개의 Capture-time Behavior다.
- Front Camera Preview와 Direct-recorded Front Clip의 Preview / Editing / Export는 동일한 Mirrored Appearance를 유지하고 Photos Import Source에는 이 정책을 적용하지 않는다.
- Direct Recording은 Camera와 Photos Add Authorization을 요구하고 Microphone은 선택이며 거부 시 무음 Recording을 허용한다(ADR-033이 ADR-023의 "둘 다 필요"를 대체). Photos Import와 독립적으로 동작한다.
- Project Orientation과 Device Orientation을 분리한다.
- V1은 Portrait-only(ADR-032 / ADR-033)이며 새 Recording은 upright Portrait에서만 시작하고 Landscape / Face Up / Down / Unknown / Unstable 상태에서는 시작하지 않는다. (ADR-033 Amendment 3, 2026-12-21: Face Up / Face Down은 이번 Camera 방문에서 확정된 방향이 없는 거의 수평 자세(θ > 80°에서 진입, 75° 이하에서 해제)만 뜻한다. 앞뒤 기울기 자체는 새 Recording 시작을 막지 않으며, 확정된 Portrait는 거의 수평까지 숙이거나 올려도 유지된다.)
- Mid-record Rotation은 현재 Recording을 Stop / Restart하거나 Project Orientation / Clip Aspect Ratio / Rear Zoom을 변경하지 않으며 다음 Recording 전에 Eligibility를 다시 확인한다.
- Recording Interruption은 Successful Completion과 구분하고 ADR-020 / ADR-021 / ADR-033을 따르며 Partial Clip 처리(1.0초 이상 + Finalization 성공 시 저장, 미만 폐기)와 Direct Capture Minimum Valid Clip Duration(1.0초)은 확정되었다.
- Trim은 Non-destructive 방식으로 구현한다.
- Imported Video의 기본 Layout은 Fill + Crop이다.
- Individual Clip Preview, Full Vlog Preview와 Export는 Shared Composition Definition을 사용한다.
- Preview는 Composition 기반 Virtual Timeline을 우선 사용한다.
- MVP Export는 `AVAssetExportSession`을 우선 사용한다.
- Media File Operation은 Actor 기반으로 관리한다.
- Core Media Processing은 Local-first로 구현한다.
- Recording과 Import는 공통 Media Commit Lifecycle을 따른다(ADR-039 / ADR-047: V1 Project Media는 Repository Row가 Commit이며 별도의 Durable Resumable Operation ID 없이 Ephemeral Workspace + 시작 시 Sweep으로 Process 종료를 처리한다).
- Clip Commit 완료는 Valid Project-owned Final Media와 성공한 Clip Metadata Persistence 및 유효한 Project를 모두 요구한다.
- Recording / Import Media Cleanup은 Recovery Classification 이후 수행하며 Metadata 부재만으로 Confirmed Orphan을 판정하지 않는다.
- Recovery와 Reconciliation은 Idempotent하며 Operation / Clip Identity로 Duplicate Commit을 방지한다.
- Logical Deletion과 Physical Deletion을 분리하고 Undo / Recovery / Active Usage가 남아 있으면 Physical Cleanup을 지연한다.
- Project Delete는 먼저 영속적인 Invalid Commit Target을 확립하며 Late Async Result로 Project나 Clip을 되살리지 않는다.
- 사용자-visible Undo는 Editor Session Undo / Redo History(ADR-038, 시간순 LIFO, Reorder + Delete + 이후 편집)이며 Process Termination 이후에는 유지하지 않는다.
- Undo는 기존 Clip Identity와 Media를 재사용한다; Anchor / Original Index 복원(`restoreDeletedClip`)은 Domain-level Durable Recovery Primitive로 남는다.
- Export는 Immutable Project Snapshot을 사용하며 이후 일반 Clip Mutation이 진행 중인 Export 결과를 소급 변경하지 않는다.
- Preview는 현재 Project State를 반영하며 Stale Composition을 Invalidate / Rebuild한다.
- Third-party Dependency를 최소화한다.

---

## 83. Architecture Invariants

구현 과정에서 다음 원칙은 항상 유지한다.

### Media Safety

정상적으로 촬영 또는 Import가 완료된 Clip이 단순한 UI Navigation 때문에 유실되어서는 안 된다.

### Original Preservation

Photos Library의 원본 Video를 수정하거나 삭제하지 않는다.

### Media Commit Completion

25절의 Committed Clip 조건을 모두 만족하기 전에는 정상 Project Clip으로 노출하지 않는다.

### Recovery Before Cleanup

Metadata가 없는 Media도 Recovery Candidate 여부를 먼저 확인하며 59절의 분류와 Orphan 조건을 충족하기 전에 파괴적으로 정리하지 않는다.

Recovery와 Cleanup을 반복해도 정상 Media 유실이나 Duplicate Clip 등록이 발생해서는 안 된다.

### Logical Deletion and Active Media Usage

Logical Deletion does not imply immediate Physical Deletion.

Physical Delete는 Logical Ownership / Reference 해제, Undo Eligibility 종료, Recovery 필요 없음, Active Media Usage 없음, Late Commit 차단과 Safe Cleanup Classification을 모두 요구한다.

MediaStore Actor만으로 Cross-service Lifecycle이 해결된다고 가정하지 않으며 Repository / Operation Lifecycle / Media Storage 사이에서 이 조건을 조정해야 한다.

### No Deleted Target Resurrection

삭제된 Project나 Clip에 Late Async Result를 적용하여 Metadata 또는 사용자-visible 상태를 다시 생성하지 않는다.

### In-flight Export Stability

일반 Clip Mutation은 이미 시작된 Immutable Export Snapshot을 변경하지 않으며 Snapshot Media는 실제 Reference Release 전까지 Physical Delete하지 않는다.

### Clip Duration

Project에서 사용하는 하나의 Clip은 5초를 초과하지 않는다.

Photos에서 가져오는 Source Video는 1.0초 미만이면 거부하고(ADR-042) `1.0s <= duration <= 5.0s`(양 끝 포함)이면 전체를, 5.0초 초과이면 사용자가 고른 1.0–5.0초 구간만 가져온다(ADR-058).

### Project Orientation

Project Aspect Ratio는 Device Rotation으로 자동 변경되지 않는다.

Recording Start Eligibility는 일시적인 Device Orientation과 고정된 Project Orientation을 비교하며 Mid-record Rotation은 현재 Clip의 Project Presentation Orientation을 변경하지 않는다.

### Rear Camera and Continuous Zoom

MVP Rear Capture는 1× Wide를 기본으로 하며 1× 이상 Continuous Zoom은 Preview와 Active Recording에서 같은 Camera, Clip, Operation Identity와 Timer를 유지한다.

Zoom Factor는 승인된 Product Range로 Clamp하고 Rotation만으로 Reset하지 않으며 0.5× / Telephoto / Lens Selector와 Front Zoom은 MVP에 포함하지 않는다.

### Capture Zoom and Editing Framing Separation

Rear Capture Zoom은 촬영 결과에 반영되는 Camera Behavior이고 Editing Framing은 Working Media 범위 안의 비파괴 Metadata Transform이며 두 책임을 하나의 복원 가능한 Zoom 개념으로 합치지 않는다.

### Front Camera Appearance Parity

Front Camera Preview와 Committed Direct-recorded Front Clip의 Preview / Editing / Export는 동일한 Mirrored Appearance를 유지하며 명확한 Transform Ownership으로 Double-mirroring과 Accidental Un-mirroring을 방지한다.

### Recording Readiness and Interruption

Camera / Photos Add Permission, Required Device, Session Configuration, 저장 공간과 Orientation Eligibility를 모두 확인하기 전에는 Direct Recording을 시작하지 않으며 Microphone은 Audio 포함 여부만 결정한다(ADR-033).

Interruption은 Successful Completion이 아니며 Media 결과는 ADR-020 / ADR-021의 Validation, Recovery, Project Validity와 Late Result 계약을 따른다.

### 1080p Project Standard

Imported Working Media는 1080p-class / 30 fps / SDR을 기준으로 하며 Project Output / Export는 Orientation에 맞는 1080p Canvas / 30 fps / SDR을 사용한다.

### Framing Preservation During Normalization

Normalization standardizes media characteristics, but does not commit the user's project framing.

Source Presentation Aspect Ratio와 이후 Framing 가능한 유효 영역을 보존하며 Project Fill + Crop은 Working File에 bake-in하지 않고 Metadata를 통해 Preview / Export Composition에서 적용한다.

### Preview and Export Parity

Individual Clip Preview, Full Vlog Preview와 Export는 SDR을 기준으로 가능한 한 동일한 Canonical Composition Definition / Color Handling을 사용한다.

동일한 Project State의 Full Vlog Preview와 Export는 Clip Order, effective Trim, Framing / Scale / Position, Transform, Project Orientation, Direct-recorded Front Clip의 Mirrored Appearance, SDR Interpretation과 Audio Inclusion을 일치시킨다.

Individual Clip Preview는 같은 Rule을 대상 Clip에 적용하며 Raw Asset Preview를 기본 경로로 사용하지 않는다.

MVP Composition은 자동 Video Transition, Audio Fade 또는 Audio Crossfade를 삽입하지 않고 Full Project Sequence는 현재 Clip Order를 직접 연결한다.
(2026-12-21, ADR-057 Revision 3: 예외는 원본 소리의 Project 전체 끝 Fade-out 한 번뿐이며 Clip 경계에는 Audio Fade가 없다.)
(2026-12-21 문서 정리, G-0 A25 소유자 승인: 이 문장은 Clip 경계의 자동 전환에만 해당한다 — 배경음악 Fade-in · Fade-out과 반복 Crossfade(ADR-057), Project 끝 300 ms 원본 소리 Fade(ADR-057 개정, 2026-12-21 소유자 승인, 구현 · 검증 중)는 Preview와 Export에 포함된다.)

### Local-first

MVP의 핵심 Media Workflow는 Server Connection 없이 동작해야 한다.

### No Arbitrary Vlog Limit

전체 Vlog Duration이나 Clip Count에 기술적 편의를 위한 임의의 제품 제한을 추가하지 않는다.

### Operation-aware Storage Safety

Recording, Import와 Export는 각각 Estimated Peak Additional Storage와 Safety Reserve를 사용하는 독립적인 Preflight를 적용하고 하나의 고정 Global Threshold를 기본 전략으로 사용하지 않는다.

Storage 부족은 해당 Operation을 차단하며 승인된 Media Quality를 자동 하향하거나 User Media와 Recovery Candidate를 자동 삭제하지 않는다.

Runtime Disk Full의 Partial Output을 성공으로 Commit하지 않고 ADR-020 / ADR-021의 Recovery와 Cleanup Safety를 유지한다.

### UI and Infrastructure Separation

SwiftUI View는 Camera Session, File System 또는 SwiftData를 직접 조작하지 않는다.

### iPhone 12 Performance Baseline

핵심 사용자 Flow는 iPhone 12에서 실사용 가능한 수준으로 동작해야 한다.

Official Performance Acceptance Evidence는 Physical iPhone 12에서 재현 가능한 Scenario로 수집하며 Simulator 결과는 개발 보조나 일부 자동화 검증에 사용할 수 있지만 공식 PASS / FAIL Evidence를 대체하지 않는다.

각 기능 Phase는 구현 후 Baseline Measurement를 수행하여 실제 구현의 병목과 측정 가능한 동작 경계를 확인하며 이 단계는 Numeric Performance Threshold 없이도 재현 가능한 Evidence를 남겨야 한다.

Measurement는 Scenario에 의미 있는 Latency, Throughput 또는 Elapsed Operation Duration, Memory, Storage, Thermal, Playback Stability, Responsiveness, Reliability와 Recovery Behavior를 관찰한다.

Recording, Import, Preview와 Export의 Measurement Boundary는 Media Commit, Normalization, Canonical Composition, Immutable Export Snapshot과 Result Validation의 기존 Correctness / Safety Contract를 변경하지 않는다.

Performance Optimization은 Raw Preview Fallback, Editing Semantics 생략, Media Validation 생략, Storage Preflight 제거, User Media 자동 삭제 또는 Quality Silent Downgrade의 근거가 될 수 없다.

Apple Native Instrumentation, OSLog 또는 Signpost, Instruments, Xcode Device Metric, Application Instrumentation, AVFoundation Observable Timing과 Filesystem 또는 Storage Observation 중 Scenario에 맞는 재현 가능한 방법을 사용할 수 있으며 한 번의 Stopwatch 관찰이나 주관적 인상만으로 Official Performance PASS를 선언하지 않는다.

Formal Performance Acceptance는 `ROADMAP.md` 3.14절의 Approved Performance Acceptance Profile에 따라 수행하며 Profile에 필요한 Numeric Threshold, Non-numeric Acceptance Rule, Repetition과 Cold / Warm Policy가 승인되기 전에는 Formal PASS / FAIL을 판정하지 않는다.

Threshold와 Project Shape는 실제 iPhone 12 Baseline Measurement, 승인된 Media Profile과 Codec / Container, 관측된 Memory / Thermal Behavior 및 UX Expectation을 근거로 승인하며 현재 문서는 근거 없는 Numeric Threshold를 만들지 않는다.

---

## 84. Open Architecture Decisions

### Audio Volume and Background Music (ADR-057 Revision 1 — Implemented, Needs Device Test)

2026-12-17 Revision 1로 아래가 구현되었다; 이전 판의 "Clip 음량은 Clip Edit Mode에 합류, BGM은 별도 Project 편집" 안은 통합 `소리` Session으로 대체되었다.

- Domain: `AudioVolume`(0–100 정수, `gain` = (v ÷ 100)²), `ProjectMusic`(Catalog 식별자 + 음량); `VlogClip.audioVolume`(기본 100), `VlogProject.music`(Optional), `VlogProject.setAudio(clipVolumes:music:changedAt:)`.
- Persistence: `PersistedVlogClip.audioVolume`(Optional; 100은 `nil`로 저장), `PersistedVlogProject.musicTrackID` + `musicVolume`(Optional 쌍; 반쪽 쌍 · 범위 밖은 Invalid Metadata). Lightweight Migration이며 값이 바뀔 때만 대입하므로 열기만으로 Row를 다시 쓰지 않는다. 새 값이 저장된 저장소를 이전 Build로 여는 Downgrade는 지원하지 않는다(기존 Schema 추가와 같음).
- 순수 계획: `MusicTimeline`(Fade · 반복 배치 · Crossfade · 두 Layer의 Gain Ramp, 변하는 구간은 50 ms 이하 조각)과 `ProjectAudioMixPlan`(Clip 상수 구간 Gain, Headroom 배율)은 Project 길이 · Clip 구간 · 음량 · Peak만으로 계산하고 아무것도 저장하지 않는다 — Preview와 Phase 9 Export가 같은 정의를 쓴다.
- (2026-12-21, ADR-057 Revision 3) `SourceEndFade`가 원본 소리의 Project 끝 Fade(`min(0.3초, Project 길이 ÷ 3)`, 선형, Clip 경계와 50 ms 이하로 나눈 조각)를 정의하고 `ProjectAudioMixPlan.clipRamps`가 Clip 상수 구간과 곱한 원본 소리 곡선을 갖는다; `PreviewLiveAudio`는 같은 분할의 단위 Gain 곡선을 원본 소리 Track에 고정으로 넣고 Clip 음량은 Tap이 맡는다. Trim Preview와 선택 Clip만 재생하는 Preview는 `PreviewCompositionRequest.fadesAtProjectEnd = false`로 Fade를 적용하지 않는다. AVFoundation에 넘길 때 다른 값으로 바로 이어지는 Ramp는 48 kHz 한 Tick 뒤에서 시작한다(`PreviewAudioLayout.setRamps`, ADR-057 Revision 3의 측정).
- Composition: `VideoCompositionBuilder`가 Clip 원본 소리 Track과 음악 두 Layer Track을 만들고(`BundledMusicResolving`으로 App Bundle의 `BundledMusic/<id>.m4a`를 읽기 전용으로 사용, Project Media로 복사하지 않음), `ProjectAudioComposition`이 음량에서 `AVAudioMix`를 만든다. 음악이 없거나 읽을 수 없으면 음악 Track 없이 만든다.
- Clip Peak: `ClipAudioPeakCache`(actor)가 Committed Clip 파일의 표본 Peak를 Main Actor 밖에서 한 번 읽어 경로별로 Cache한다; 음악 Peak는 Catalog 값.
- Preview: Composition을 불러올 때 `PreviewLiveAudio`가 Mix 하나(고정 곡선 + Track마다 유지되는 Tap)를 설치하고, `EditorPreviewController.setAudioLevels`는 절대 Gain을 `LiveGainProcessor`로 보낸다(Mix 교체 · Composition 재구성 없음; Tap이 없을 때만 40 ms 병합 Mix 교체). `LiveGainProcessor`는 Clip 경계를 시간으로 미리 갖고 구간 단위로 vDSP 곱셈과 15 ms 선형 Glide를 하며, 실시간 Thread에서 할당 · 대기하는 Lock · Log가 없다(목표값은 Try-lock으로 받음). `setLoopClip`이 한 Clip 구간 반복을 맡는다. Trim Preview는 그 Clip의 음량을 Build 때 한 번 적용한다.
- Editor: `ProjectEditorModel`의 `SoundEditSession`이 모든 Clip 음량과 음악을 한 초안으로 들고, `applySound`가 변경이 있을 때만 한 번 저장 · History 항목 `.sound` 하나를 기록한다(Undo / Redo는 모든 Clip 음량과 음악을 함께 되돌림); 저장 실패 시 Session과 초안을 유지한다.
- 미리 듣기: `MusicAuditionPlayer`(AVAudioPlayer, Main Actor)는 Preview Player와 별개이며 목록이 열린 동안 Preview를 멈춘다.
- Asset: 원본 WAV는 Repository 밖; `Tools/prepare-bundled-music.sh`가 Git 제외 `LocalAssets/BundledMusic/`에 변환하고 Build Phase `Embed Local Bundled Music`(`Tools/embed-bundled-music.sh`)가 SHA-256 목록 `Tools/bundled-music.sha256`과 모두 일치할 때만 App에 복사한다 — Release Build는 누락 · 추가 · 불일치에서 실패하고, Debug Build는 경고와 함께 음악 없이 Build한다.
- 검증: Offline Render(`AVAssetReaderAudioMixOutput`)로 Clip 구간 음량, 무음, Fade · Crossfade · Seek 수준, Peak ≤ 0 dBFS를 수치 확인한다(`ProjectAudioTests`). Preview와 Export의 PCM 비교는 Phase 9에서 한다.

### Three-Stage Editor Workflow (ADR-059 — Implemented, Needs Device Test)

- 같은 `ProjectEditorView` / `ProjectEditorModel` / `EditorPreviewController` 안의 단계 상태다 — 새 Navigation Destination, 새 Player, 새 Persistence 경계를 만들지 않는다.
- `ProjectEditorModel.stage`(`video` · `sound` · `review`)는 화면 상태일 뿐 저장되지 않는다. `video`가 아닌 단계에서는 모든 Project 변경(추가, 삭제, Reorder, Edit Mode, Undo / Redo)이 막힌다.
- `advanceToSound()`는 기존 `SoundEditSession`을 연다; `leaveSound(to:)`는 기존 `applySound()`를 호출해(변경이 있을 때만 저장 한 번 · History `.sound` 하나) 성공했을 때만 단계를 바꾸며, 실패하면 단계와 초안을 유지한다; `returnFromReview()`는 새 Session을 연다. View의 onDisappear 같은 Lifecycle에서는 저장하지 않는다.
- `ClipOrderDraft`(`beginOrdering` / `setOrderDestination` / `moveOrderDraft` / `commitOrdering` / `cancelOrdering`)는 기존 Reorder 경로(`runEdit` + History `.reorder`)로 한 번 저장한다; 변경 없는 초안은 쓰지 않는다.
- `최종 확인`은 기존 공유 Preview Composition(순서, Trim, 구도, 자막, Clip 음량, 음악 Mix)을 그대로 재생하며 0초로 Seek하고 Edit 전용 Overlay를 그리지 않는다. Export는 Phase 9이며 이 단계는 Export 경로를 호출하지 않는다.

### Capture

- Camera Session Preset의 세부 설정
- Rear Camera Lens 정책 — Resolved by ADR-023: MVP 기본 1× Wide이며 0.5× Ultra Wide / Telephoto / Lens Selector는 제외.
- Rear Continuous Zoom — Resolved by ADR-023: Preview와 Active Recording에서 1× 이상 지원.
- Rear Maximum Zoom Product Quality Limit — Resolved: 2.0×, Minimum 1.0×.
- Rear Zoom Interaction / Indicator — Resolved: Pinch, Gesture 중 Transient Numeric Indicator 허용, Persistent Button / Slider 없음.
- Front Camera Zoom — Out of MVP by ADR-023.
- Front Camera 저장 영상의 Mirror Policy — Resolved by ADR-023: Preview와 Direct-recorded Result 모두 Mirrored Appearance 유지.
- Camera / Microphone Permission의 Direct Recording 동작 — ADR-023의 "둘 다 필요"는 ADR-033으로 대체: Camera + Photos Add 필요, Microphone 선택(거부 시 무음 Recording).
- 정확한 Orientation Detection API / Threshold / Debounce — Pending. (구현됨: UIDevice Orientation과 150 ms 안정화 — 구현 세부사항.)
- Minimum Valid Clip Duration — Direct Capture는 Resolved by ADR-033(1.0초); Imported Photos Source는 Resolved by ADR-042(1.0초).
- Recording Interruption에서 Valid Partial Clip의 최종 처리 — Resolved by ADR-033.
- Recording Error / Interruption Haptic — Pending.

### SDR Color Technical Details

HDR / Dolby Vision Source 허용, SDR Working Media / Preview / Export 방향은 ADR-022로 확정되어 있으며 다음 세부사항만 Pending이다.

- 정확한 SDR Color Profile / Tagging
- HDR / Dolby Vision Source의 Tone-mapping 구현 방법

### Imported Media

- Materialized Segment 외 원본 Source Reference를 유지할지 여부 — Resolved by ADR-042: 유지하지 않는다.
- Imported Clip의 Re-trim 범위 — Resolved by ADR-042: Project-owned Clip Media 범위 안.
- Imported Clip의 최소 길이 — Resolved by ADR-042: 1.0초(Phase 6 구현 요구).
- 정확한 1.0초 / 5.0초 경계의 AVFoundation Duration 비교 정책 — ~~Pending 구현 세부사항, Phase 6 Technical Gate.~~ Resolved by ADR-042 + ADR-045 §1 / §11: Source Eligibility는 정확히 `1.0 s ≤ source duration ≤ 5.0 s`(양 끝 포함)이며 정확한 Rational(`MediaTime`) 비교로 판정하고 Frame 기반 허용치를 적용하지 않는다(ADR-045 §7의 출력 Duration 허용 범위 `source <= output <= source + 1/30 s`는 Normalization 출력 Validation 규칙이며 Source Eligibility와 별개다).
- Import Durable Operation Identity / Recovery 깊이와 STEP 12B Orphan Predicate 확장 — Resolved by ADR-047(2026-09-18): No Resume, Ephemeral Workspace UUID, 기존 Sweep 재사용, Predicate 확장 없음.
- Source Video Transcoding 세부 정책
- 매우 낮은 Resolution Source의 Upscaling 정책 — Resolved by ADR-047(2026-09-18): 절대 Upscale하지 않음.
- Working Media Codec — Resolved by ADR-045: H.264 High 8-bit.
- Working Media Container — Resolved by ADR-045: QuickTime `.mov`.
- 1080p-class Working Media의 정확한 Raster Dimension Rule — Resolved by ADR-045 + ADR-047: `scale = min(1.0, 1080 / width, 1920 / height)`, 짝수 내림; Render Geometry는 ADR-047 Revision 1(2026-10-01): 전체 Frame, Crop · Padding 없음, 짝수 정렬 나머지는 변당 최대 1 출력 Pixel의 축별 Parity Resample.
- non-AAC Source Audio와 Working Media Audio 설정 — Resolved by ADR-048(2026-09-30): AAC Passthrough, 알려진 non-AAC → `audioTranscode` / AAC-LC 48 kHz Mono 96 kbps · Stereo 128 kbps, 알 수 없거나 모순된 Audio Facts → Preflight 거부.
- 짝수 정렬 후 Portrait이 아닌 Working Raster — Resolved by ADR-048(2026-09-30): Preflight Working-raster Feasibility 단계에서 기존 Invalid / Unsupported 범주로 거부.
- `minFrameDuration` 부재 시 출력 Cadence — Resolved by ADR-048(2026-09-30): Nominal Frame Rate Fallback, 둘 다 없으면 30 fps.
- Source Frame Timing이 출력 Grid와 맞지 않을 때의 정규화 Video Sample Timing — Resolved by ADR-048 Revision 1(2026-10-01): 결정적 Cadence Grid(`t_k = k × outputFrameDuration`, `t_k < E`)와 가장 최근 Rendering Frame의 Hold, 엄격한 Cadence Validator 유지. ~~Production 구현은 미완.~~ 구성요소 구현 · 검증(`da1f337`, 2026-10-02), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현. (2026-11-23 문서 대조: 2026-10-06부터 Production의 Select Clips · Editor Add · Editor Replace에 연결되어 동작한다(`f61e66b` · `a38817d`); iPhone 12 확인은 Phase 6 Gate에 남아 있다.)
- 정규화 출력 Cadence의 검증 기준과 앞쪽 빈 Video 구간 — Resolved by ADR-048 Revision 2(2026-10-02): 정확한 Presentation-time Grid가 권위 있는 증거, 평균 / Metadata Rate는 진단용; 0 이하 실제 Frame 부재는 Typed Runtime 실패. ~~Production 구현은 미완.~~ 구성요소 구현 · 검증(`da1f337`, 2026-10-02), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현. (2026-11-23 문서 대조: 2026-10-06부터 Production의 Select Clips · Editor Add · Editor Replace에 연결되어 동작한다(`f61e66b` · `a38817d`); iPhone 12 확인은 Phase 6 Gate에 남아 있다.)
- Non-full Clean Aperture Source의 정규화 / Tone-mapping 경로 — Resolved by ADR-049(2026-10-01): 사유 없음 → Fast Path; Full Aperture → 내장 Compositor; Non-full SDR Rec.709 → Geometry 전용; Non-full HDR / Wide-color / SDR 미증명 → Preflight 거부(기존 범주, 새 안내 없음). ~~Production 구현은 미완.~~ 구성요소 구현 · 검증(`da1f337`, 2026-10-02), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현. (2026-11-23 문서 대조: 2026-10-06부터 Production의 Select Clips · Editor Add · Editor Replace에 연결되어 동작한다(`f61e66b` · `a38817d`); iPhone 12 확인은 Phase 6 Gate에 남아 있다.)
- 여러 Video Format Description의 합의와 Normalization Transform Eligibility — Resolved by ADR-049 Revision 1(2026-10-01): 사유가 있는 항목만 모든 관련 Description의 합의와 축 정렬 Transform(Translation · 1/4 회전 · Mirroring · 유한하고 0이 아닌 축 정렬 Scale)을 요구, 실패 시 기존 Invalid / Unsupported 범주로 거부; Fast Path 불변. ~~Production 구현은 미완.~~ 구성요소 구현 · 검증(`da1f337`, 2026-10-02), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현. (2026-11-23 문서 대조: 2026-10-06부터 Production의 Select Clips · Editor Add · Editor Replace에 연결되어 동작한다(`f61e66b` · `a38817d`); iPhone 12 확인은 Phase 6 Gate에 남아 있다.)

Working Media Codec / Container, SDR Profile / Tagging, Upscaling과 Raster Dimension Rule은 ADR-045 / ADR-047로 확정되었으며 Export Codec / Container와 별개로 결정한다.

### Preview

- Composition Rebuild Cache 정책과 Cache Key / Revision / Generation / Hash 선택
- 매우 많은 Clip이 존재할 때 Preview Optimization
- Exact Playback Retry UI와 Player Rebuilding Strategy

Preview Optimization은 Full Vlog의 Mandatory Pre-render를 의미하지 않으며 iPhone 12에서의 Formal Performance PASS / FAIL은 `ROADMAP.md` 3.14절의 Approved Performance Acceptance Profile을 따른다.

### Export

- Export Rendering Success와 Photos Save Success의 경계 — Resolved by ADR-025.
- Photos Save Failure에서 Successful Local Export Artifact 유지, Save Retry와 Share 재사용 — Resolved by ADR-025.
- Share Cancel과 unsaved Result Done / Discard의 High-level Lifecycle — Resolved by ADR-025.
- H.264 또는 HEVC
- File Container
- Audio Format
- Audio Bitrate
- Video Bitrate
- Background Export 정책
- 재Export가 필요한 경우의 Export Retry 세부 정책
- Exact Result Screen Layout, Retry Button Placement와 Photos Save Error-specific Copy

### Storage

- Operation-aware Storage Preflight와 Fixed Global Threshold 미사용 — Resolved by ADR-024.
- Recording / Import / Export별 Estimated Peak Additional Storage + Safety Reserve — High-level Policy Resolved by ADR-024.
- 정확한 Safety Reserve Bytes — Pending, 관련 Owning Phase Gate.
- Recording Estimate Formula, Capture Codec / Bitrate 상수와 Finalization Overhead — Pending, Before Phase 4. — Resolved for V1 by ADR-024 Clarification(2026-11-24): 최소 200 MiB Available Capacity 규칙.
- Import Estimate Formula와 Temporary / Recovery-safe Overlap Multiplier — Pending, Before Phase 6.
- Export Snapshot 기반 Estimate Formula와 Temporary Multiplier — Pending, Before Phase 9.
- Storage Warning Threshold와 Low-storage UI Presentation — Pending, Owning UX Gate.

### Testing

- iPhone 12 외 추가 Device Test Matrix
- CI 환경
- Test Fixture Format

이 항목들은 관련 기능 구현 전에 제품 가치, 호환성, 성능, 구현 비용을 검토하여 결정한다.

---

## 85. Architecture Completion Criteria

Architecture는 최소한 다음 질문에 명확한 답을 제공해야 한다.

- Mellow가 지원하는 Minimum iOS Version은 무엇인가?
- 어떤 iPhone을 성능 기준으로 사용하는가?
- Mellow Camera는 어떤 Resolution과 Frame Rate로 촬영하는가?
- 4K Imported Video는 어떻게 1080p Project에 들어오는가?
- Project Metadata는 어디에 저장하는가?
- 실제 Video File은 어디에 저장하는가?
- 촬영된 Clip은 어떻게 안전하게 Project에 추가하는가?
- Photos 원본은 어떻게 보호하는가?
- 1.0–5.0초 Photos Video만 받아들이고 범위 밖 Video를 어떻게 안전하게 거부하는가?
- Trim은 어떻게 비파괴적으로 관리하는가?
- 9:16과 16:9 Project를 어떻게 일관되게 유지하는가?
- Preview와 Export 결과를 어떻게 동일하게 유지하는가?
- 많은 Clip을 가진 Project에서 Memory 사용량을 어떻게 제어하는가?
- Draft는 앱 재실행 이후 어떻게 복구하는가?
- Clip 삭제 Undo와 실제 Media File 삭제를 어떻게 일치시키는가?
- Camera Session과 SwiftUI를 어떻게 분리하는가?
- iPhone 12에서 어떤 기능을 반드시 테스트하는가?

이 질문에 대한 Architecture Decision이 변경될 경우 해당 문서와 `DECISIONS.md`를 함께 업데이트한다.
