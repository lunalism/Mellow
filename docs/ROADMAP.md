# Mellow — Development Roadmap

## 1. Document Purpose

이 문서는 Mellow MVP를 처음부터 TestFlight 준비 상태까지 구현하기 위한 실행 계획을 정의한다.

`PRODUCT.md`, `FEATURES.md`, `DESIGN.md`, `ARCHITECTURE.md`, `DECISIONS.md`를 실제 개발 순서로 연결하며, Codex가 중간에 범위를 임의로 확장하거나 다른 방향으로 분기하지 않도록 단계별 목표와 완료 조건을 고정한다.

이 문서는 구현 순서, 검증 방법, Phase 진입 조건, Phase 종료 조건, Git 운영 방식의 기준으로 사용한다.

현재 Phase가 완료되지 않은 상태에서는 다음 Phase의 구현을 시작하지 않는다.

새로운 아이디어가 발생하더라도 현재 Phase에 즉시 추가하지 않고 Backlog 또는 별도 Decision 대상으로 이동한다.

---

## 2. Source of Truth Order

구현 중 요구사항 충돌이 발생하면 다음 순서로 기준을 해석한다.

1. `PRODUCT.md`
2. `FEATURES.md`
3. `DESIGN.md`
4. `ARCHITECTURE.md`
5. `DECISIONS.md`
6. `ROADMAP.md`
7. `RULES.md`
8. 실제 코드

코드가 문서와 충돌하는 경우 코드가 기준이 아니라 문서가 기준이다.

문서 간 실제 충돌이 발견되면 Codex는 임의로 해석하지 않고 작업을 중단한 뒤 충돌 내용을 보고해야 한다.

---

## 3. Global Development Rules

### 3.1 Phase Gate

현재 Phase의 Exit Criteria를 모두 충족하기 전에는 다음 Phase를 시작하지 않는다.

### 3.2 No Scope Expansion

현재 Phase에서 요구하지 않은 기능을 발견하거나 아이디어가 생겨도 즉시 구현하지 않는다.

새 기능은 Backlog로 기록하거나 사용자의 승인을 받아 이후 Phase로 배치한다.

### 3.3 No Silent Product Decisions

Open Decision을 구현 중 발견하면 Codex가 임의로 결정하지 않는다.

Codex는 다음 내용을 보고한다.

- 결정이 필요한 항목
- 현재 작업에 미치는 영향
- 가능한 선택지
- 각 선택지의 장단점
- 추천안

사용자 승인 전에는 해당 결정에 의존하는 구현을 진행하지 않는다.

현재 Phase / Change Set에 Blocking인지는 `RULES.md` 3절의 기준으로 판단하며 필요한 구현 구조, Correctness, Media / Data / User Safety, Acceptance Criteria, 이미 도달했어야 하는 Gate, 현재 변경 관련 문서 모순과 현재 범위의 필수 후속 작업 Dependency를 포함한다.

진행 중 새로운 Evidence로 Blocking Decision이 발생하면 해당 구현을 중단하고 4절의 Exception and Replanning Protocol을 따르며 Blocking 여부가 불명확해도 추측으로 진행하지 않고 보고한다.

Future Phase-only Pending은 현재 Blocking 조건에 해당하지 않을 때 현재 작업을 차단하지 않지만 적절한 Source of Truth에 기록하고 Owning Phase / Gate와 연결하여 Required Gate에 도달하기 전에 해결한다.

Merge를 위해 Pending을 임의 확정·삭제·숨김·무시하거나 조용히 연기하지 않으며 Future라는 표시만으로 현재 Blocking Dependency를 회피하지 않는다.

### 3.4 Architecture Change Gate

`ARCHITECTURE.md`의 Confirmed Technical Decisions 또는 Architecture Invariants를 변경해야 한다면 구현을 중단한다.

변경 이유를 설명하고 필요한 경우 `DECISIONS.md`에 새로운 ADR을 추가한 뒤 승인 후 진행한다.

### 3.5 Physical Device Gate

Camera, Recording, Orientation, Import, Preview, Export, Storage, Haptic과 관련된 Phase는 iPhone 12 실기기 검증을 완료하기 전까지 완료 처리하지 않는다.

### 3.6 Build Quality Gate

각 Phase 종료 전 최소한 다음을 수행한다.

- Xcode Build
- Unit Tests
- 해당 Phase 관련 Integration Tests
- Compiler Warning 확인
- `git diff --check`
- Git Working Tree 상태 확인

### 3.7 Small Reviewable Changes

한 번에 여러 Phase를 구현하지 않는다.

한 Commit은 가능한 한 하나의 명확한 목적을 가져야 한다.

### 3.8 No Premature Optimization

실제 측정 없이 복잡한 최적화를 먼저 도입하지 않는다.

다만 Media 전체를 Memory에 올리는 것처럼 Architecture 문서에서 금지한 명백한 위험 구조는 처음부터 피한다.

### 3.9 Native First

MVP에서는 승인 없이 Third-party Dependency를 추가하지 않는다.

### 3.10 Documentation Sync

구현 과정에서 확정된 중요 Decision이 기존 문서에 영향을 주면 관련 문서를 같은 작업 범위에서 업데이트한다.


### 3.11 Definition of Ready

각 Phase는 구현을 시작하기 전에 최소한 다음 조건을 만족해야 한다.

- 이전 Phase의 Exit Criteria가 완료되었다.
- 현재 Phase에 필요한 Product, Feature, Design, Architecture Decision이 확정되어 있다.
- 해당 Phase의 Decision Gate가 있다면 모두 해결되었다.
- 필요한 Test Strategy가 정의되어 있다.
- Physical Device Test가 필요한 경우 테스트 방법과 대상 기기가 준비되어 있다.
- 해당 Phase의 Scope와 Explicitly Excluded 항목이 명확하다.
- 현재 Branch와 `main`의 상태가 깨끗하다.

이 조건을 만족하지 못하면 Codex는 Phase 구현을 시작하지 않는다.

Phase 진입에 필요한 Structural / Product / Technical Decision Gate는 모두 해결되어야 하며 이미 Required Gate에 도달한 Pending은 해당 Phase의 구현 시작과 완료를 막는다.

#### Structural UX Readiness

UI를 포함하는 Phase는 해당 구현 구조에 영향을 주는 UX Decision이 unresolved 상태이면 구현을 시작할 수 없다.

화면의 핵심 Layout, 주요 Control Placement / Hierarchy, List / Grid, 주요 Interaction / Gesture, Navigation과 Progress / Completion 구조는 해당 UI를 필요로 하는 가장 이른 Phase 이전에 사용자 승인으로 결정한다.

Pending UX Decision 자체는 허용하지만 현재 Phase의 구조적 선행조건을 UI 구현 뒤나 Phase 12로 미루지 않는다.

Future Phase에만 영향을 주는 Pending UX Decision은 그 미래 Phase의 Gate로 유지하며 현재 Phase의 Definition of Ready를 불필요하게 차단하지 않는다.

현재 Blocking Decision과 미도래 Future Pending의 범위 구분은 Phase Entry뿐 아니라 Exit / Merge에도 동일하게 적용하며 현재 Phase에 필요한 UX Gate를 구현 뒤나 Phase 12로 미루는 근거가 되지 않는다.

이미 Accepted된 동작은 다시 Open으로 만들지 않고 미정인 표현과 구조만 결정하며 `DESIGN.md` 37절의 Structural / Polish 분류를 따른다.

Spacing, Visual Balance, 비구조적인 Typography / Corner Radius / Motion 조정은 Phase 12까지 가능하지만 구현 구조나 기존 Accessibility 기준에 영향을 주면 해당 UI Phase 이전 Gate에서 해결한다.

#### Accessibility in Every UI Phase

Accessibility는 Phase 12에서 처음 도입하지 않으며 `DESIGN.md` 33절의 기존 요구사항을 각 관련 UI Phase에서 구현하고 검증한다.

- 충분한 Touch Target을 확인한다.
- 주요 Control의 VoiceOver Label과 식별 가능 여부를 확인한다.
- Dynamic Type을 고려하고 해당 화면의 핵심 Flow와 Layout을 검증한다.
- Color만으로 상태를 전달하지 않는지와 충분한 Contrast를 확인한다.
- 해당 Motion이 있으면 Reduce Motion 대응을 검토·검증한다.

각 UI Phase의 Implementation Tasks, Acceptance Criteria와 Exit Criteria에 이 검증을 연결하고 적용 범위, 실행한 결과 및 미해결 사항을 보고한다.

UI 자동 검증과 수동 확인을 해당 화면에 맞게 사용하며 기존 Physical Device Gate가 필요한 영역은 실제 iPhone 12 결과 없이 완료로 처리하지 않는다.

2026-12-16 소유자 결정(ADR-054): 소유자가 조작하는 기기 검증에서 수동 VoiceOver 테스트는 Mellow 전체에서 Excluded이며(Passed · Deferred 아님) VoiceOver 확인은 자동 Accessibility Test와 Source 검토로 수행한다; VoiceOver 지원과 자동 Test는 유지한다.

이 규칙은 새로운 수치 Threshold나 접근성 기능을 추가하지 않으며 Phase 12는 이미 적용된 접근성의 종합 Regression / Hardening과 화면 간 일관성 검증을 담당한다.

### 3.12 Traceability Rule

각 구현 작업은 가능한 한 `FEATURES.md`의 Feature ID와 연결한다.

예를 들어 `F-MVP-015`에 대한 구현, Test, Bug Fix는 Commit 또는 Review 설명에서 해당 Feature ID를 참조할 수 있다.

기능이 어느 Phase에서 구현되는지 불명확하면 Roadmap을 먼저 수정하고 구현한다.

### 3.13 Evidence-based Completion

Phase 완료 판단은 설명이 아니라 증거를 기준으로 한다.

가능한 증거는 다음과 같다.

- Build 성공 결과
- Unit Test 결과
- Integration Test 결과
- UI Test 결과
- iPhone 12 Physical Device Test 결과
- 실제 Export File Metadata
- Screenshot 또는 Screen Recording
- Instruments Measurement
- Git Diff 및 Commit History

Codex가 실행하지 못한 검증을 실행한 것처럼 보고하지 않는다.

### 3.14 Performance Acceptance Protocol

Performance Acceptance는 Functional Correctness와 Media / Data Safety Acceptance 위에 추가되는 Gate이며 Performance Metric을 만족해도 잘못된 Framing, User Media Loss, Photos Original 손상, Invalid Output Success 표시, Project / Draft Corruption 또는 Preview / Export Semantic Corruption이 있으면 PASS가 아니다.

Official Performance Acceptance Evidence는 Physical iPhone 12에서 수집하며 Simulator는 개발 보조와 일부 자동화 검증에 사용할 수 있지만 Official Performance PASS / FAIL을 대체하지 않는다.

#### Two-stage Policy

각 기능 Phase에서 실제 구현 뒤 Reproducible Baseline Measurement를 수행하여 Scenario별 실제 동작, Bottleneck, Memory / Thermal Behavior와 Quality Risk를 기록한다.

Baseline Measurement는 Phase 13에서 필요한 Threshold와 Acceptance Rule을 승인하기 위한 Input이며 이 단계에서 근거 없는 Numeric Threshold를 요구하지 않는다.

Phase 13의 Formal Performance Acceptance 전에 Performance Acceptance Profile을 명시적으로 승인한다.

Threshold가 필요한 Metric의 Performance Acceptance Profile이 승인되지 않았다면 Phase 13의 Formal PASS / FAIL 판정을 시작하지 않는다.

#### Performance Acceptance Profile

Performance Acceptance Profile은 Scenario별로 Metric Name, Owning Scenario, Device, OS Version, App Build / Commit, Test Asset 또는 Project Shape, Measurement Method, 필요한 Cold / Warm Condition, Repetition Policy, 필요한 Aggregation 또는 Observation Method, Approved PASS Threshold 또는 Non-numeric Acceptance Rule, Failure Rule, Evidence Location 또는 Artifact와 Approval Status를 식별해야 한다.

Profile의 정확한 YAML, JSON 또는 Table Format은 강제하지 않으며 Required Information이 Evidence와 함께 추적 가능해야 한다.

Numeric Threshold와 Representative Project Shape는 실제 iPhone 12 Baseline Measurement, 승인된 Media Profile과 Codec / Container, 관측된 Memory / Thermal Behavior와 UX Expectation을 근거로 승인하며 Codex가 근거 없는 Round Number를 만들지 않는다.

#### Measurement Evidence Contract

Official Performance Evidence는 최소한 Git Commit Hash, App Build 또는 Configuration, Physical Device Model, 개인정보가 아닌 필요한 Test Identity 수준의 Device Identifier, iOS Version, Relevant Available Storage Context, Battery 또는 Power Condition이 의미 있는 경우의 상태, Test Start Thermal State, Test Asset Identity, Project Shape, Scenario, Run Date / Time, Measurement Result, Approved Threshold 또는 Rule, PASS / FAIL과 Anomaly 또는 Note를 식별할 수 있어야 한다.

Device Serial이나 불필요한 개인정보를 Evidence에 기록하지 않는다.

Apple Native Tooling을 우선하며 OSLog 또는 Signpost, Instruments, Xcode Device Metrics, Application Instrumentation, AVFoundation Observable Timing과 Filesystem 또는 Storage Observation 중 Scenario에 맞는 재현 가능한 방법을 사용한다.

사람이 Stopwatch로 한 번 재고 빠르다고 판단하거나 한 번 성공한 Run만으로 Official Performance PASS를 선언하지 않는다.

#### Standard Scenario Families

| Scenario Family | 최소 Scenario Meaning | 의미 있는 Measurement Category |
| --- | --- | --- |
| Direct Recording | Rear Camera, Front Camera, 최대 5초 Clip, Rear Zoom, Repeated Capture, Commit / Thumbnail / Draft Persistence를 포함한다. | Capture Stability, Completion Reliability, Post-record Commit Latency, Memory, Thermal, Repeated Capture Stability와 Unexpected Dropped 또는 Failed Capture를 관찰한다. |
| Photos Import / Normalization | 1080p SDR, 4K SDR, HDR / Dolby Vision, Portrait Aspect Mismatch의 5초 이하 전체 Portrait Source를 포함한다(Landscape / Square는 ADR-043 Revision 1 Preflight 제외). | Import / Normalization Duration, Peak Memory, Peak Additional Storage, Thermal, Operation Success와 필요한 Cancellation Responsiveness를 관찰한다. |
| Individual Clip Preview | Trim, Framing, Front Mirrored Clip과 Imported Silent Clip을 포함한다. | Preparation Latency, First Usable Playback Readiness, Playback Stability, 필요한 Seek Responsiveness와 Memory를 관찰한다. |
| Full Vlog Preview | Small, Representative, Larger MVP Project, Mixed Recorded / Imported Clip, Edited Clip과 Repeated Preview Open / Close를 포함한다. | Composition Preparation, First Usable Playback, Seek / Playback Responsiveness, Playback Stall 또는 Dropped Presentation, Memory, Thermal과 Repeated-preview Stability를 관찰한다. |
| Export | Short, Representative, Larger Project와 Mixed Source, Trim / Framing / Mirror를 포함한다. | Elapsed Export, Throughput 또는 Duration Relationship, Peak Memory, Peak Storage, Thermal, Output Validation, Preview / Export Parity와 Repeated Export Stability를 관찰한다. |

Medium 또는 Larger Project의 Exact Clip Count와 Duration은 Baseline Measurement 뒤 Approved Performance Acceptance Profile에서 결정하며 현재 Roadmap은 임의의 숫자를 고정하지 않는다.

#### Repeatability and Environment

Scenario는 동일 Input과 Environment를 기록하여 반복 가능해야 하며 Anomalous Run을 무단으로 제외하지 않고 제외가 필요하면 Reason을 Evidence에 남긴다.

Repetition Count, Aggregation 또는 Worst-case Treatment와 Cold / Warm 또는 Both Policy는 Scenario별 Approved Performance Acceptance Profile에서 결정한다.

Thermal Evidence는 Test Start Thermal State, Operation 중 Meaningful Thermal Transition과 Operation Failure의 관계를 기록하며 반복적인 Thermal 또는 Resource Failure는 Investigation 없이 PASS 처리하지 않는다.

Memory Evidence는 특히 4K / HDR Import, Full Preview, Larger Project, Export와 Repeated Operation에서 관찰하며 Memory-pressure Termination, Repeated Runaway Growth 또는 Unreleased Large Temporary State로 인한 Operation Degradation은 Investigation 없이 PASS 처리하지 않는다.

#### Hard Fail and Failure Classification

Official Performance / Quality Scenario에서 App Crash, Scenario에 attributable한 OS Memory-pressure Termination 또는 Jetsam, Watchdog Termination, User Committed Media Corruption 또는 Loss, Wrong Project Media Mutation, Invalid Output의 Successful Result 표시, Project / Draft Corruption, 종료 / Cancel / Recover할 수 없는 Permanent Hang, Unrelated Draft Damage, Photos Original Mutation 또는 Damage, Preview / Export Semantic Corruption 또는 Required Operation이 재현 가능하게 Session Failure로 완료되지 못하는 경우는 Numeric Threshold와 별개로 Hard Fail이다.

External System Event나 일시적인 외부 Interruption은 자동으로 Mellow Failure로 분류하지 않으며 Evidence가 System Event와 Mellow Behavior를 구분할 수 있어야 한다.

#### Formal Acceptance and Threshold Change

Phase 13은 Approved Performance Acceptance Profile의 Scenario, Method, Repetition Policy와 PASS / FAIL Rule로 Official iPhone 12 Evidence를 수집하고 모든 Required Scenario에 Hard Fail이 없으며 승인된 Threshold 또는 Acceptance Rule을 충족할 때만 PASS한다.

Fail한 Metric을 문서에서 삭제하거나 Threshold를 조용히 완화하여 PASS 처리하지 않으며 Defect, Optimization, Architecture Change 또는 Exception and Replanning Protocol 중 적절한 경로를 사용한다.

승인된 Threshold 또는 Acceptance Rule 변경은 Measured Evidence, Reason, Tradeoff, User Impact, Affected Scenario와 사용자 승인을 갖춘 Controlled Change를 요구하며 Performance 개선을 위해 Product Quality나 Media Safety를 Silent Downgrade하지 않는다.

### 3.15 iPhone-Only Platform Constraint

Mellow V1은 **iPhone-only native application**이며 Native iPad 지원은 명시적인 Product / Architecture Decision으로 별도 승인되기 전까지 금지한다.

모든 Phase와 Release 준비는 다음 Platform Invariant를 유지한다.

- App Target은 iPhone-only Device Family를 유지한다.
- Native iPad Destination / Layout / Navigation / Editing UX를 추가하지 않는다.
- iPad-specific Asset, Multitasking Adaptation 또는 App Store Screenshot / Presentation을 추가하지 않는다.
- Debug와 Release Configuration의 iPhone-only Target Policy가 일치해야 한다.
- Apple 플랫폼이 iPhone-only Build를 iPad Compatibility Mode로 실행할 수 있더라도 이를 Mellow의 지원 플랫폼 또는 Native iPad 기능으로 간주하지 않는다.

#### Release Gate — iPhone-Only Distribution Audit

Phase 5 Final Audit 및 Release / TestFlight 준비 전에 최소한 다음을 검증한다.

- `TARGETED_DEVICE_FAMILY`가 iPhone-only로 해석된다.
- Generated / effective `UIDeviceFamily`가 Native iPad 지원을 선언하지 않는다.
- Supported Destinations가 Native iPad Target을 우발적으로 활성화하지 않는다.
- iPad-specific Orientation / Scene / Layout Configuration이 추가되지 않았다.
- iPad-specific Asset / Launch / Layout Code가 존재하지 않는다.
- App Store Metadata / Screenshot 계획이 Mellow를 Native iPad App으로 표시하지 않는다.
- Mac Designed for iPhone/iPad 및 Apple Vision 호환 배포 옵션의 노출 여부를 명시적으로 검토한다.
- Debug와 Release Build Setting이 동일한 iPhone-only 정책을 유지한다.

위 항목 중 Xcode가 결정하는 부분(Debug / Release의 effective `TARGETED_DEVICE_FAMILY`, 빌드된 제품의 `UIDeviceFamily`)은 읽기 전용 Guard `Tools/check-iphone-only.sh`(`--app <built .app>`로 제품 검증, `--self-test`로 판정 확인)로 검증한다. Build Phase가 아니며 Release Gate에서 수동 / CI로 실행한다.

Native iPad 지원이 우발적으로 활성화된 상태는 Release Blocker다.


---

## 4. Exception and Replanning Protocol

Roadmap은 기본 실행 경로를 고정하지만 새로운 기술적 증거, 실제 Device Test 결과, Apple Framework 제약, Data Loss Risk 또는 명확한 Product 문제로 인해 기존 계획을 변경해야 할 수 있다.

이 경우 Roadmap을 억지로 유지하거나 Codex가 임의로 새로운 방향으로 분기하지 않고 다음 절차를 사용한다.

### 4.1 Replanning Trigger

다음 상황은 Replanning을 검토할 수 있는 합리적인 Trigger다.

- 현재 Architecture로 핵심 Requirement를 안정적으로 구현할 수 없다는 증거가 확인된 경우
- iPhone 12에서 반복적인 Crash, Memory Pressure, 과도한 Thermal Issue 또는 심각한 성능 문제가 발생한 경우
- Preview와 Export Parity를 현재 설계로 유지하기 어렵다는 사실이 확인된 경우
- Media Loss 또는 Draft Corruption Risk가 발견된 경우
- Apple Framework의 실제 제약으로 Confirmed Decision을 그대로 구현할 수 없는 경우
- TestFlight 또는 실제 Device 환경에서 Simulator와 다른 핵심 문제가 확인된 경우
- 사용자가 Product 또는 UX 방향 변경을 명시적으로 승인한 경우

단순히 다른 구현 방식이 더 흥미롭거나 새로운 Library가 편해 보인다는 이유만으로 Replanning하지 않는다.

### 4.2 Stop and Stabilize

분기가 필요하다고 판단되면 현재 작업을 즉시 다음 안전한 상태로 만든다.

1. 현재 변경사항을 확인한다.
2. 실행 가능한 범위에서 Build와 Test를 수행한다.
3. 작업 중인 미완성 코드와 정상 코드의 상태를 구분한다.
4. 필요하면 현재 상태를 WIP 또는 Checkpoint Commit으로 남긴다.
5. `main`에는 검증되지 않은 변경을 Merge하지 않는다.

### 4.3 Replanning Report

Codex는 방향 변경 전에 다음 내용을 보고한다.

- 현재 Phase
- 문제가 발견된 정확한 지점
- 기존 Decision 또는 Architecture
- 발견된 증거
- 사용자에게 미치는 영향
- 기술적 영향
- 가능한 선택지
- 각 선택지의 장점
- 각 선택지의 단점
- 예상 변경 범위
- Roadmap에 미치는 영향
- 추천안

사용자 승인 전에는 기존 Decision을 변경하지 않는다.

### 4.4 Change Classification

변경은 영향 범위에 따라 다음 수준으로 분류한다.

#### Level 1 — Implementation Adjustment

제품, 기능, UX, Architecture 계약을 변경하지 않는 내부 구현 조정이다.

예:

- 동일한 Protocol 아래 내부 Class 분리
- Performance 개선
- Bug Fix
- Test Helper 변경

Level 1은 새로운 ADR 없이 현재 Phase에서 처리할 수 있다.

#### Level 2 — Architecture Adjustment

제품 기능은 유지하지만 `ARCHITECTURE.md`의 구현 기준 또는 Technical Decision이 변경되는 경우다.

예:

- Recording Pipeline 교체
- Persistence Strategy 변경
- Export Engine 변경

Level 2는 사용자 승인과 `ARCHITECTURE.md` 업데이트가 필요하며 중요 변경은 새로운 ADR로 기록한다.

#### Level 3 — Product or UX Change

`PRODUCT.md`, `FEATURES.md`, `DESIGN.md`의 확정 요구사항을 변경하는 경우다.

예:

- Clip 최대 길이 변경
- 9:16 / 16:9 정책 변경
- MVP 기능 추가 또는 제거
- Export Workflow 변경

Level 3은 사용자 승인 후 관련 Source of Truth 문서와 `DECISIONS.md`, `ROADMAP.md`를 함께 업데이트한다.

### 4.5 Experiment and Spike Branch

기술적으로 어느 선택이 맞는지 문서만으로 판단할 수 없는 경우 짧은 Experiment 또는 Spike를 수행할 수 있다.

권장 Branch Naming은 다음과 같다.

- `spike/<topic>`
- `experiment/<topic>`

Spike는 다음 규칙을 따른다.

- 질문 하나를 검증하는 데 집중한다.
- Product Feature를 완성하려고 하지 않는다.
- 가능한 한 작은 코드로 검증한다.
- Test 결과와 측정값을 남긴다.
- 성공했다고 자동으로 Production Code에 채택하지 않는다.
- 실험 결과를 사용자에게 보고한 후 Decision을 확정한다.
- 실험 Branch의 코드를 그대로 `main`에 Merge하는 것을 기본으로 하지 않는다.
- 채택된 아이디어는 정식 Phase Branch에서 Architecture 기준에 맞게 구현한다.

### 4.6 ADR Superseding Rule

기존 Accepted Decision이 변경되면 과거 기록을 삭제하지 않는다.

새로운 ADR을 추가하고 이전 ADR의 Status를 `Superseded`로 변경한다.

새 ADR은 최소한 다음을 기록한다.

- 어떤 ADR을 대체하는가
- 왜 변경했는가
- 어떤 증거가 있었는가
- 어떤 Trade-off를 수용했는가
- 어떤 문서와 Phase가 영향을 받는가

### 4.7 Documentation Update Order

Level 2 또는 Level 3 변경이 승인되면 다음 순서로 문서를 갱신한다.

1. `PRODUCT.md` — 제품 목적이 변경된 경우
2. `FEATURES.md` — 기능 Scope가 변경된 경우
3. `DESIGN.md` — UX가 변경된 경우
4. `ARCHITECTURE.md` — 기술 구조가 변경된 경우
5. `DECISIONS.md` — ADR 추가 또는 상태 변경
6. `ROADMAP.md` — Phase 또는 Gate 재계획

문서를 갱신한 뒤 새로운 Baseline Commit을 생성하고 구현을 재개한다.

### 4.8 Roadmap Re-entry

Replanning이 끝나면 현재 Roadmap에서 다시 시작할 지점을 명시한다.

가능한 결과는 다음과 같다.

- 현재 Phase 계속 진행
- 현재 Phase 일부 재작업
- 이전 Phase로 돌아가 수정
- 새로운 Intermediate Phase 삽입
- 이후 Phase 순서 변경

Phase 번호 변경이 필요한 경우 기존 History를 이해할 수 있도록 이유를 기록한다.

### 4.9 Emergency Fix Exception

Data Loss, Repeated Crash, Security 또는 Build Blocker처럼 즉시 수정이 필요한 문제는 현재 Phase 밖이라도 Emergency Fix를 허용할 수 있다.

Emergency Fix는 최소 범위로 수행하고 이후 관련 문서와 Test를 보완한다.

새로운 Feature를 Emergency Fix로 위장하여 Scope에 추가하지 않는다.

---

## 5. Git Strategy

### Main Branch

`main`은 항상 Build 가능한 기준 Branch로 유지한다.

### Feature Branch

각 Phase는 별도의 Branch에서 작업하는 것을 기본으로 한다.

권장 Branch Naming은 다음과 같다.

- `phase/00-bootstrap`
- `phase/01-domain-persistence`
- `phase/02-home-vlog-creation`
- `phase/03-camera-foundation`
- `phase/04-video-recording`
- `phase/05-clip-management`
- `phase/06-video-import`
- `phase/07-trim-framing`
- `phase/08-vlog-preview`
- `phase/09-export-share`
- `phase/10-draft-storage-recovery`
- `phase/11-permissions-errors`
- `phase/12-ui-polish-accessibility`
- `phase/13-performance-hardening`
- `phase/14-mvp-qa`
- `phase/15-testflight-readiness`

### Merge Rule

각 Phase의 Exit Criteria를 충족한 후 Review를 거쳐 `main`에 Merge한다.

현재 Phase의 Acceptance Criteria와 필수 Test / Device Evidence를 충족하고 진입·종료 및 현재 Change Set에 필요한 Decision Gate를 해결해야 하며 `RULES.md` 3절의 Unresolved Blocking Decision이나 현재 변경 관련 Source of Truth 모순이 남아 있으면 완료·Merge할 수 없다.

현재 범위에 영향을 주지 않는 Future Phase-only Pending은 Source of Truth에 기록하고 Owning Phase / Gate와 연결한 상태로 유지할 수 있으며 그 존재만으로 현재 Merge를 차단하지 않는다.

예를 들어 Phase 2의 구현·안전성·Acceptance에 영향을 주지 않는 Phase 9 Export Codec Pending은 Phase 2 Merge를 막지 않지만 Phase 6 Working Media Codec이나 Phase 7 Trim / Framing Structural UX가 해당 Required Gate에서 미해결이면 각 Phase의 구현을 시작할 수 없다.

이 범위 구분은 기존 Gate 시점, 사용자 승인, Scope 및 `RULES.md` 28절의 나머지 Merge 검증 요건을 변경하지 않는다.

### Commit Rule

작업 Commit Message는 목적이 명확해야 한다.

예시는 다음과 같다.

- `feat: add vlog project domain models`
- `feat: implement camera preview`
- `feat: enforce selected recording duration limit`
- `test: cover clip duration policy`
- `fix: preserve recording after interruption`
- `docs: record import media decision`

---

## 6. Phase Status Model

각 Phase는 다음 상태 중 하나로 관리한다.

- `Not Started`
- `Ready`
- `In Progress`
- `Blocked`
- `Needs Decision`
- `Needs Device Test`
- `In Review`
- `Completed`

Codex는 Exit Criteria가 충족되지 않았는데 `Completed` 상태로 보고하지 않는다.

`Blocked` 또는 `Needs Decision` 상태에서는 다음 Phase로 넘어가지 않는다.

Decision으로 인한 현재 Phase의 `Needs Decision` / `Blocked` 판단은 현재 Blocking 범위를 기준으로 하며 미도래 Future Phase-only Pending의 존재만으로 현재 Phase를 이 상태로 처리하지 않는다.

---

## 7. Phase Review Checklist

각 Phase 종료 시 다음 Checklist를 사용한다.

### Scope

- 계획된 기능만 구현했는가?
- Explicitly Excluded 기능을 추가하지 않았는가?
- 새로운 Product Decision을 임의로 만들지 않았는가?

### Architecture

- Architecture Invariant를 유지했는가?
- 새로운 Dependency가 추가되었다면 승인되었는가?
- Media Safety와 Original Preservation이 유지되는가?

### Quality

- Build가 성공하는가?
- Unit Tests가 통과하는가?
- Integration Tests가 통과하는가?
- UI Tests가 필요한 경우 통과하는가?
- Compiler Warning이 없는가?
- `git diff --check`가 통과하는가?

### Device

- Physical Device Test가 필요한가?
- 필요한 경우 iPhone 12에서 검증했는가?
- Simulator 결과만으로 완료 처리하지 않았는가?

### Documentation

- 관련 문서와 코드가 일치하는가?
- 새로운 Decision이 있다면 ADR이 기록되었는가?
- 현재 Phase 진입·종료 및 현재 변경에 필요한 Decision Gate가 해결되고 Blocking Decision과 관련 Source of Truth 모순이 없는가?
- Future Pending이 Source of Truth에 기록되고 Owning Phase / Required Gate와 연결되어 있는가?

다음 Phase의 Gate 확인은 필요한 Decision과 해결 시점을 식별하는 것이며 현재 범위와 무관한 Future Decision을 현재 Merge 전에 모두 확정하라는 의미가 아니다.

다음 Phase 진입 시에는 해당 Required Gate가 실제로 해결되어 있어야 한다.

---

## 8. Issue and Bug Handling

구현 중 발견된 Issue는 다음 중 하나로 분류한다.

### Current Phase Bug

현재 Phase의 Acceptance Criteria 또는 기존 완료 기능을 깨뜨리는 문제다.

현재 Phase에서 해결한다.

### Regression

이전 Phase에서 정상 동작하던 기능이 깨진 문제다.

새로운 Feature보다 우선하여 수정한다.

### Future Enhancement

MVP Requirement가 아니며 있으면 좋은 개선 사항이다.

현재 Phase에 넣지 않고 Post-MVP Backlog로 이동한다.

### Architecture Risk

향후 Data Loss, Crash, Export Mismatch, Storage 문제로 이어질 수 있는 구조적 위험이다.

필요하면 Replanning Protocol을 사용한다.

Issue를 분류하지 않은 채 구현 Scope를 확대하지 않는다.

---

## 9. Rollback and Recovery Policy

Phase 구현이 실패하거나 변경이 잘못된 방향으로 진행된 경우 Git History를 파괴하지 않는다.

다음 원칙을 사용한다.

- `main`에 대한 Force Push를 사용하지 않는다.
- 이미 공유된 Commit History를 임의로 Rewrite하지 않는다.
- 실패한 Feature Branch는 보존하거나 폐기할 수 있다.
- 필요하면 마지막 검증된 Baseline에서 새로운 Branch를 만든다.
- Revert가 필요한 경우 이유가 명확한 Revert Commit을 사용한다.
- 사용자 Media 또는 Test Fixture를 Git Reset으로 복구 가능한 데이터처럼 취급하지 않는다.

---

## 10. Feature-to-Phase Traceability

MVP Feature 구현은 대략 다음 Phase에 연결한다.

| Feature Area | Primary Phase |
| --- | --- |
| Vlog Project / Orientation | Phase 1–2 |
| Multiple Drafts / Autosave | Phase 1–2, Phase 10 |
| Camera Preview / Switching | Phase 3 |
| 1–5-second Maximum Presets / Recording / Audio | Phase 4 |
| Clip List / Reorder / Delete / Undo | Phase 5 |
| Photos Video Import | Phase 6 |
| Imported Video Whole-source 1.0–5.0 s Eligibility (ADR-042; 상한은 2026-12-18 ADR-058 Long Video Range Selection으로 대체) | Phase 5(5.0초 초과 거부 구현 완료, ADR-058 이후 기록) / Phase 6(1.0초 미만 거부 + 다중 선택 Per-item Filtering + Normalization + Preparation Sheet / 취소 / Retry / Storage 부족 / Invalid Filtering Presentation) |
| Portrait-only Photos Import (ADR-043 + Revision 1) | Phase 5(Non-portrait = Non-ready, 선택 전체 거부 구현) / Phase 6(Per-item Non-portrait 제외 + Canonical 안내, 미구현) — 구현 상태(2026-10-02): 판정 구성요소 구현(`efbcff9` Classifier, `c570d5b` Selection Preflight), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현 |
| Phase 6 Working Media Technical Gate (ADR-045) | Resolved / PASS(Spike Evidence `04d83612`) — ~~Production 구현 미완: `ImportPreflightClassifier` / `WorkingMediaNormalizer` / `SDRWorkingMediaContract` Phase 6 구현 대상~~ 구현 상태(2026-10-02): `ImportPreflightClassifier`(`efbcff9`) · `SDRWorkingMediaContract`와 Plan(Step 4A `75c2cb9`) · `AVFoundationWorkingMediaNormalizer`(Step 4B `da1f337`) 구성요소 구현 · 검증, 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현 |
| Clean-aperture Normalization / Tone-map Eligibility Boundary (ADR-049) | Phase 6 — Accepted(2026-10-01); Revision 1(여러 Description 합의 · Normalization Transform Eligibility) Accepted(2026-10-01), ~~미구현: Inspector Aperture Facts · Classifier 경로 판정 · Step 3 매핑 · Step 4A Plan 경로 · Step 4B 내장 / SDR Geometry 두 경로(Task 29e, 29f)~~ 구현 상태(2026-10-02): Task 29e · 29f 구성요소 구현 · 검증(`da1f337`), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현 |
| Normalized Output Cadence Grid / Frame Hold (ADR-048 Revision 1) | Phase 6 — Accepted(2026-10-01), ~~미구현: Step 4B Cadence Scheduler(Task 29g) · iPhone 12 테스트 기기 실제 Media 재검증~~ 구현 상태(2026-10-02): Task 29g 구현 · 검증(`da1f337`), `HDR-1` iPhone 12 테스트 기기 재검증 통과(Sample 137개, `720/600` Hold, 종료 `2722/600`) |
| Exact Cadence Validation / Leading-Gap Failure (ADR-048 Revision 2) | Phase 6 — Accepted(2026-10-02), ~~미구현: Output Validator의 평균 Rate 거부 제거와 경계 Test(Task 29h)~~ 구현 상태(2026-10-02): Task 29h 구현 · 검증(`da1f337`) |
| Capture Codec Invariant + Import Codec Boundary (ADR-046) | Phase 4 코드는 Codec 미명시(Default 의존) → ~~Phase 6 Task 29b Enforcement 미구현 / Phase 6 Task 29a Codec Family Preflight 미구현~~ 구현 상태(2026-10-02): Task 29b 구현(`bfc4451`, Direct Camera H.264 SDR 명시 요청 · 불가 시 안전 실패); Task 29a Codec Family 판정 구성요소 구현(`efbcff9`, 모든 Format Description 판정은 `da1f337`), Import 흐름 연결은 미구현 |
| QuickTime-only Photos Import Container (ADR-044) | Phase 5(Container 미검사) / Phase 6(신뢰성 있는 Container Inspection + Per-item Unsupported-container 제외, 미구현; MP4 Remux 없음) — 구현 상태(2026-10-02): Container Inspection · 판정 구성요소 구현(`5416111` Inspector, `efbcff9` Classifier, `c570d5b` Selection Preflight), 사용자 Import 흐름(Select Clips / Editor Add / Replace) 연결은 미구현 |
| Trim | Phase 7 |
| Fill + Crop / Framing | Phase 7 |
| Full Vlog Preview | Phase 8 |
| Export / Save / Share | Phase 9 |
| Draft Recovery / Storage Safety | Phase 10 |
| Permissions / Error Handling | Phase 11 |
| Accessibility / Haptics / Visual Polish | Phase 12 (Recording Haptics 구현: Phase 4, 승인된 정책의 Polish: Phase 12) |
| iPhone 12 Performance Validation | Phase 13 |
| End-to-End MVP Verification | Phase 14 |
| TestFlight | Phase 15 |

세부 Feature ID의 정확한 연결이 필요한 경우 구현 시작 전에 현재 `FEATURES.md`를 기준으로 Phase 작업 계획에 명시한다.

---

# Phase 0 — Project Bootstrap

## Goal

빈 Repository를 실제 iOS 개발이 가능한 최소 Xcode Project로 전환한다.

이 Phase에서는 사용자 기능을 구현하지 않는다.

## Included

- Xcode Project 생성
- SwiftUI App Target 생성
- Unit Test Target 생성
- UI Test Target 생성
- iOS 18.0 Deployment Target 적용
- iPhone 전용 Target 정책 적용
- 기본 Folder Structure 생성
- App Environment Skeleton 생성
- Design System Skeleton 생성
- Logging Skeleton 생성
- Git ignore 확인

## Explicitly Excluded

- 실제 Home UI
- Camera
- Video Recording
- SwiftData Model
- Video Import
- Preview
- Export
- Third-party Dependencies

## Implementation Tasks

1. Xcode에서 Mellow App Project를 생성한다.
2. Bundle Identifier는 실제 App Store 준비 전 변경 가능한 값으로 사용하되 임의의 Company 정보는 만들지 않는다.
3. Minimum Deployment Target을 iOS 18.0으로 설정한다.
4. Supported Device Family를 iPhone-only로 구성하고 Native iPad Device Family를 활성화하지 않는다.
5. `MellowApp`, `MellowTests`, `MellowUITests` Target을 확인한다.
6. `ARCHITECTURE.md`의 Initial Project Structure를 기준으로 Folder Structure를 생성한다.
7. `MellowApp.swift`는 App Entry Point만 담당하도록 유지한다.
8. `AppEnvironment`의 빈 Dependency Container Skeleton을 생성한다.
9. `AppRouter`는 필요한 최소 구조만 생성하고 실제 Navigation은 구현하지 않는다.
10. `DesignSystem` Folder와 기본 Placeholder File을 생성한다.
11. OSLog Category를 위한 Logging Skeleton을 생성한다.
12. 프로젝트가 Clean Build 되는지 확인한다.

## Tests

- 기본 Unit Test Target 실행
- 기본 UI Test Target 실행
- App Launch Test 확인

## Physical Device Test

- iPhone 12에서 App 설치
- iPhone 12에서 App Launch
- 빈 기본 화면이 정상적으로 표시되는지 확인

## Acceptance Criteria

- Xcode Project가 iOS 18.0 기준으로 Build 된다.
- iPhone Simulator에서 App이 Launch 된다.
- iPhone 12에 설치 및 Launch 된다.
- Third-party Dependency가 없다.
- Folder Structure가 Architecture 문서와 일치한다.
- Compiler Warning이 없다.
- App Target이 iPhone-only Device Family로 구성되고 Native iPad Support가 활성화되지 않는다.

## Exit Criteria

모든 Acceptance Criteria를 만족하고 `main`에 Merge 가능한 상태여야 한다.

---

# Phase 1 — Domain and Persistence Foundation

아래 Duration 요구사항은 ADR-029의 현재 제품 기준으로 정렬한 것이며 완료된 Phase 1 구현 / 검증 당시의 10초 Baseline을 새 구현 완료로 재해석하지 않는다.

기존 Domain Policy와 Test의 실제 5초 정렬은 Phase 4 Recording 구현 전에 수행하며 이번 문서 변경에는 포함하지 않는다.

## Goal

실제 UI와 Media 기능을 만들기 전에 Mellow의 Project 및 Clip Domain과 Draft Metadata Persistence 기반을 구현한다.

## Included

- `VlogProject`
- `VlogClip`
- `ProjectOrientation`
- `ClipSourceKind`
- `ClipPolicy.maximumDuration`
- Clip Duration Invariant
- SwiftData Persistent Model
- Repository Boundary
- In-memory Test Repository
- Project 자동 이름 생성
- Project Duration 계산
- Clip Order Model

## Explicitly Excluded

- 실제 Video File 저장
- Camera
- Import
- Thumbnail
- Trim UI
- Home UI
- Preview
- Export

## Implementation Tasks

1. Domain Model과 SwiftData Model의 책임을 정의한다.
2. `ProjectOrientation`에 `portrait9x16`, `landscape16x9`를 구현한다.
3. `ClipPolicy.maximumDuration = 5 seconds`를 단일 기준으로 정의한다.
4. 유효하지 않은 Clip Duration을 Domain Layer에서 거부한다.
5. Project Duration을 Clip Effective Duration의 합으로 계산한다.
6. Project Display Name을 `createdAt`과 Locale 기반 Formatter로 생성한다.
7. `ProjectRepository` Protocol을 정의한다.
8. SwiftData 기반 Repository Implementation을 작성한다.
9. Test용 In-memory Repository를 작성한다.
10. Relative Media Path를 저장할 수 있는 구조를 준비한다.
11. Clip 순서 변경 로직을 Domain 또는 Repository Layer에 구현한다.

## Unit Tests

- 5초 Clip 허용
- 5초 초과 Clip 거부
- 0 이하 Duration 거부
- Portrait Orientation 생성
- Landscape Orientation 생성
- Project Duration 합산
- Clip Reorder
- 자동 Project Display Name
- Repository Project Create / Read / Update / Delete
- 여러 Project 저장 및 조회

## Acceptance Criteria

- SwiftData에 Project Metadata를 저장할 수 있다.
- App을 재실행해도 Project Metadata가 복구된다.
- Clip Duration Rule이 UI 없이도 강제된다.
- Project Duration 계산이 정확하다.
- Unit Tests가 모두 통과한다.

## Exit Criteria

Domain과 Persistence Layer가 UI 없이 독립적으로 테스트 가능해야 한다.

---

# Phase 2 — Home, Recent, and Vlog Creation

이 Phase의 Continue Entry와 승인 Baseline은 당시 구현 이력이며 ADR-030의 Launch Entry 대체는 Phase 3에서 수행한다.

Phase 2 완료 기록을 새 Target UX 구현 완료로 해석하지 않는다.

**Status:** Completed

2026-09-13 사용자 승인으로 iPhone 12 테스트 기기 / iOS 26.6.2의 Physical-device Gate와 최종 Visual Review가 통과했다.

ADR-028은 Active Structural UX Decision으로 유지하며 `DESIGN.md` 6–7절의 최종 Launch / Recent 표현을 승인된 Phase 2 Baseline으로 확정한다.

승인 범위는 Format-first Launch, Header 없는 중앙 구성, 무배경 Format Choices, Default SF Dynamic Type, White / Black Page, 조건부 중앙 Continue, 전용 Recent Grid, Neutral Placeholder와 Recent-only Compact Date다.

Canonical Project Naming, Orientation, Ordering과 Menu → Delete → Confirmation 의미는 유지한다.

Phase 3는 별도 지시 전까지 시작하지 않는다.

## Goal

사용자가 App을 실행하고 새 Vlog를 만들거나 기존 Vlog를 다시 열 수 있는 첫 번째 실제 사용자 Flow를 완성한다.

## Included

- Home
- Recent
- Empty State
- New Vlog
- 9:16 / 16:9 선택
- Project 생성
- 자동 Project 이름
- Recent 정렬
- 기본 Placeholder Thumbnail
- Representative Thumbnail Source Selection과 Derived-data Failure Handling
- Project 삭제 Confirmation

## Explicitly Excluded

- 실제 Camera Preview
- 실제 Recording
- Video Import
- Clip Editor
- Preview
- Export

## Decision Gate Before Implementation

Home / Recent의 Structural UX Gate는 사용자 승인 ADR-028로 해결되었다.

- Recent는 Adaptive Thumbnail Grid다.
- Item은 Neutral Placeholder, 기존 Domain의 자동 이름, Orientation / Aspect Ratio와 Clip Count만 표시한다.
- Launch Orientation 선택 자체가 Primary Creation Action이며 중간 New Vlog Action을 제거한다.
- 저장된 Project가 있을 때만 Continue Action으로 전용 Recent Projects Grid에 진입한다.
- Native Semantic Color로 Light / Dark Appearance를 따르고 Accessibility Dynamic Type에서는 한 열로 전환한다.
- 전용 Orientation Selection 화면의 9:16 Portrait / 16:9 Landscape 선택 즉시 Project를 저장하고 추가 확인 없이 Camera Placeholder로 진입한다.
- Item Menu의 Delete에서 System Confirmation Alert를 거치며 Swipe-to-delete는 사용하지 않는다.
- 0 Clip Project도 동일한 Recent Item과 `0 clips`로 표시하며 별도 Card나 Draft Category를 만들지 않는다.

ADR-026의 Empty Project Behavior는 이 Gate에서 구현하며 0 Clip Project를 정상 Draft로 표시하고 다시 열 수 있게 한다.

Empty Project의 동일 Item / Neutral Placeholder 구조는 ADR-028로 확정하며 비구조적 Visual Tuning과 Project-level Corruption의 Exact Failure Presentation은 각 Owning Gate로 유지한다.

Accepted Representative Thumbnail Source Selection과 Derived-data Failure 책임은 다시 Open으로 만들지 않는다.

## Implementation Tasks

1. Launch Orientation Chooser를 구현한다.
2. 두 Format 선택을 Primary Creation Action으로 배치한다.
3. 전용 Recent Projects Grid와 조건부 Continue Action을 구현한다.
4. Recent는 `updatedAt` 기준 최신순으로 정렬한다.
5. Clip이 없는 Project에는 Placeholder를 표시한다.
6. 선택 전에는 Project를 생성하지 않는다.
7. 9:16 선택 시 Portrait Project를 생성한다.
8. 16:9 선택 시 Landscape Project를 생성한다.
9. Project Name 입력은 요구하지 않는다.
10. Project 생성 후 Camera Placeholder 화면으로 진입한다.
11. 기존 Recent Project를 다시 열 수 있게 한다.
12. Project 삭제 시 Confirmation을 표시한다.
13. Project 삭제 후 Home 상태를 갱신한다.
14. 0 Clip Project를 Recent에서 Valid Draft로 표시하고 다시 열며 자동 삭제하지 않는다.
15. 0 Clip Project가 Project Orientation을 유지한 채 이후 Recording과 Photos Import 기능의 유효한 Target으로 남도록 Domain과 Persistence 경계를 유지한다.
16. Home / Recent, New Vlog / Orientation Selection과 기존 Project Delete Confirmation에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
17. Recent Project Representative Thumbnail Source를 current logical Clip Order와 Clip Usability로부터 평가하여 첫 번째 Healthy / Usable Clip Identity 또는 usable Source 없음을 반환하게 한다.
18. 0 Clip 또는 All-unavailable Project는 unrelated Project Thumbnail이나 임의 Media를 재사용하지 않고 Placeholder를 사용하며 Thumbnail Missing, Corruption 또는 Generation Failure가 Project / Clip Corruption이나 Recent 전체 Load Failure가 되지 않게 한다.
19. Representative Source Selection과 Derived Thumbnail Cache를 Project / Clip Metadata 및 Media와 분리하여 Stored Thumbnail Path를 Source of Truth로 사용하지 않게 한다.
20. Phase 2는 future Reorder, Replace 또는 Clip Acquisition 기능을 선행 구현하지 않으며 source-selection boundary가 이후 current Clip Order와 Availability Mutation을 다시 평가할 수 있게 한다.

## Unit Tests

- Recent Sorting
- New Portrait Project
- New Landscape Project
- 자동 Project Name
- Project Delete
- 0 Clip Project Create / Read / Reopen
- Representative Source Selection: 0 Clip Project
- Representative Source Selection: one Healthy Clip
- Representative Source Selection: multiple Healthy Clips
- Representative Source Selection: first logical Clip Unavailable
- Representative Source Selection: All-unavailable Project
- Thumbnail Cache Missing / Corruption과 Generation Failure의 non-fatal Fallback

## UI Tests

- Fresh Launch → 9:16 선택 → 저장
- Fresh Launch → 16:9 선택 → 저장
- Recent Project 재진입
- 0 Clip Recent Project 재진입
- Project 삭제 Cancel / Confirm
- Relaunch Persistence와 Continue Action Visibility
- Light / Dark Appearance와 Accessibility Dynamic Type

## Physical Device Test

- iPhone 12에서 Portrait Home 사용성 확인
- Orientation Selection UI 확인
- Dynamic Type 기본 범위 확인

## UI Accessibility Verification

Home / Recent, New Vlog / Orientation Selection과 기존 Project Delete Confirmation에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- 사용자가 새 Vlog를 이름 입력 없이 만들 수 있다.
- 9:16과 16:9 Project가 올바르게 생성된다.
- 여러 Draft가 Recent에 표시된다.
- App 재실행 후 Recent가 유지된다.
- Project 삭제가 정상 동작한다.
- 0 Clip Project가 Recent에 표시되고 다시 열리며 자동으로 삭제되지 않는다.
- 0 Clip Project의 Project Orientation이 유지되고 이후 Recording과 Photos Import 기능의 유효한 Target으로 남는다.
- Recent Representative Thumbnail은 current logical Clip Order의 첫 번째 Healthy / Usable Clip을 Source로 사용하고 Unavailable Clip은 Source Selection에서만 건너뛴다.
- 0 Clip 또는 All-unavailable Project는 unrelated Thumbnail을 재사용하지 않고 Placeholder를 사용하며 Thumbnail Failure가 Project / Clip 상태나 Recent 전체 Load를 손상시키지 않는다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

Camera 없이도 Project Lifecycle의 기본 흐름이 완성되어야 한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 3 — Camera Foundation

ADR-030의 Camera Shell / Structural Navigation을 소유하며 ADR-032에 따라 V1 Portrait-only 범위와 Direct-to-Camera Launch를 함께 소유한다.

**Status:** Completed — 2026-09-14 iPhone 12 Physical-device Gate 통과, Portrait-only V1 Camera Baseline 승인. ("Phase 4는 시작하지 않았다"는 2026-09-14 당시 기록이며 Phase 4는 이후 완료되었다.)

2026-09-14 Physical Review 결과:

- Splash, 첫 실행 Onboarding 이후 Portrait Camera 직접 진입, Full-bleed Live Preview, Projects Access, Flip / Mirroring, 1.0×–2.0× Pinch, Duration Selector, `Rotate your iPhone` Orientation 동작을 iPhone 12에서 확인했다.
- Background → Foreground 복귀 시 Live Preview가 다시 보이기까지 약 0.5–1.0초가 걸리며 V1에서 이를 허용한다. Session은 Scene `.inactive` 시점에 정지하는 Privacy-conservative Policy를 유지하며 Background-only 정지로 바꾸지 않는다.
- Camera Session 재시작 자체는 약 0.2–0.3초이며 기존 Session Configuration을 재사용한다. `AVCaptureVideoPreviewLayer`에는 공개 First-frame Callback이 없으므로 Session-running Latency와 Visible Preview를 구분해 기록한다.

Phase 3 V1이 소유하는 범위는 다음과 같다.

- `MellowSplashLogo`를 사용하는 Launch / Splash Branding 통합
- 첫 실행 Permission Onboarding
- Camera Authorization
- Camera Foundation 준비 / Prewarming
- Portrait Camera를 Application Root로 하는 직접 진입
- Full-bleed Portrait Preview와 9:16 Framing Guide
- Camera Chrome의 Projects Access와 전용 Recent Projects 유지
- 기존 Camera Foundation Lifecycle / Switching / Zoom 작업

Phase 3 V1은 다음을 더 이상 전달 범위로 요구하지 않는다.

- Portrait / Landscape Format Chooser
- Landscape Camera Shell과 Landscape Control Rail
- Landscape Camera Framing / Physical-device 검증
- Landscape 전용 Camera Accessibility Geometry 검증

View와 UI / Accessibility Test는 Portrait-only Direct-to-Camera 구조로 정렬하며 실제 iPhone 12 확인 전 완료로 표시하지 않는다.

Camera의 Compact Project-content Access와 같은 Project의 Review / Editor 연결 구조를 정하되 실제 Capture는 Phase 4, Thumbnail / Clip Management는 Phase 5, 이후 Editing / Preview / Export는 각 기존 Phase에 남긴다.

## Goal

실제 촬영을 시작하기 전 안정적인 Camera Session과 Preview 기반을 구현한다.

## Included

- Launch / Splash Branding (`MellowSplashLogo`)
- Direct-to-Camera Portrait Root
- Camera Chrome Projects Access
- Camera Permission
- Rear Camera Preview
- Front Camera Preview
- Rear 1× Wide Camera
- Rear Preview Continuous Zoom
- Front / Rear Switching
- Camera Session Lifecycle
- Camera Authorization / Preview Readiness
- Device Orientation Detection
- Orientation Mismatch State
- Front Preview Mirroring
- SwiftUI Preview Bridge

## Explicitly Excluded

- 실제 Video Recording
- Portrait / Landscape Format Chooser: ADR-032로 V1에서 제거
- Landscape Camera Layout / Control Rail / Landscape 전용 Physical / Accessibility 검증: Post-V1
- App Launch만으로 수행하는 빈 Project 저장
- Microphone Permission / Input / Audio Session 구성: Phase 4 소유
- 선택한 최대 Duration Timer
- Audio Recording File
- Clip 저장
- Import
- Front Camera Zoom
- 0.5× Ultra Wide / Telephoto / Lens Selector
- Tap to Focus
- Exposure Control
- Torch
- Dual Camera

## Decision Gate Before Implementation

ADR-023의 Camera Capture, Rear Zoom, Permission, Front Mirroring과 Orientation High-level Behavior가 Accepted 상태여야 한다.

ADR-029의 1–5초 최대 Preset / 기본 3s 정책을 전제로 Duration Selector의 배치 / Interaction 구조를 이 Gate에서 승인하되 실제 Recording은 Phase 4에 남긴다.

2026-09-13 사용자 승인으로 다음 Camera Shell 구조와 Rear Zoom Gate가 해결되었다.

- Camera Preview는 화면을 거의 전부 채우는 Full-bleed Surface를 사용하며, Project Aspect Ratio는 프레이밍 가이드/오버레이로 표현한다.
- Portrait Controls와 Landscape Trailing Controls에 Flip, Shutter Shell과 Compact Project-content Slot을 배치하며 Camera Timeline을 만들지 않는다.
- `1s / 2s / 3s / 4s / 5s`, 기본 `3s` Selector는 Phase 3에서 UI State만 변경한다.
- Mismatch는 조용한 `Rotate your iPhone` 안내와 Shutter 비활성화로 표현한다.
- Rear 1× Wide에서 Pinch-to-zoom을 사용하고 1.0×–2.0×로 Clamp한다.
- Persistent Zoom Control은 없으며 Pinch 중에만 작은 Numeric Indicator를 허용한다.
- Camera Permission만 요청하며 Denied / Restricted 안내는 최소 Settings 진입으로 유지한다.
- Microphone Permission / Input과 Recording Readiness는 Phase 4에서 구현하고 Photos Import는 기존 Phase 6에 남긴다.

2026-09-13 ADR-032로 다음 V1 범위가 추가로 확정되었다.

- V1의 새 Capture는 `9:16 Portrait`만 사용하며 Landscape 새 Project 생성 / Capture는 Post-V1로 유예한다.
- Format Chooser를 제거하고 첫 실행은 `Splash → Permission Onboarding → Portrait Camera`, 이후 실행은 `Splash → Portrait Camera`로 진입한다.
- Splash는 `MellowSplashLogo` Artwork만 사용하고 인위적인 지연 없이 준비되는 즉시 전환한다.
- Projects 진입은 Camera Chrome의 Upper Trailing으로 이동하며 Camera에 Recent Grid를 직접 표시하지 않는다.
- App Launch만으로 비어 있는 Vlog Project를 저장하지 않는다.
- 지원하지 않는 자세에서는 조용한 `Rotate your iPhone` 안내를 유지한다.
- Landscape Domain / Schema 표현과 기존 Landscape Project 데이터는 유지하며 Migration하지 않는다.

Rear Zoom의 승인된 Product Maximum은 2.0×이며 iPhone 12에서 화질, Clamp와 Gesture Feel을 검증하고 다른 Physical Lens로 자동 전환하지 않는다.

Primary Record Action, Front / Rear 지원, Rear 1× Wide와 1× 이상 Continuous Zoom, Project Orientation 고정, Permission 동작, Front Mirroring과 조용한 mismatch 안내는 재결정하지 않는다.

이 Gate는 0.5× Ultra Wide / Telephoto / Lens Selector 또는 Front Zoom을 MVP 후보로 다시 열지 않는다.

이 Gate는 Camera Shell과 현재 Phase의 Control 구조만 정하며 이후 Recording / Import 기능을 미리 구현하지 않는다.

Recording 표현이 Camera Layout 구조에 이미 영향을 주는 부분은 Phase 3 전에 결정하고 Phase 4 전용 표현만 다음 Phase의 Gate로 남긴다.

## Implementation Tasks

1. `CameraCaptureService` Protocol과 Production Implementation을 작성한다.
2. Camera Session을 Main Thread 밖의 안전한 Serial Context에서 구성한다.
3. Rear Camera Input을 구성한다.
4. Front Camera Input을 구성한다.
5. Camera Permission 결과를 기다린 뒤 Session을 준비하며 Microphone Permission / Input은 Phase 4에 남긴다.
6. Camera Preview Layer를 SwiftUI에 Bridge한다.
7. View 재생성으로 Session이 반복 생성되지 않게 한다.
8. Camera Permission State를 처리한다.
9. Front / Rear Camera Switching을 구현한다.
10. 실제 Running Session과 발견된 반대 Camera Capability가 있을 때만 Switch를 제공하며 Recording API는 추가하지 않는다.
11. Device Orientation을 감지한다.
12. Project Orientation과 Device Orientation mismatch 상태를 Feature Layer에 제공하며 V1 UI는 Portrait Project 기준으로만 구성한다.
13. App Background 진입 시 Session을 안전하게 정지한다.
14. Foreground 복귀 시 필요한 조건에서 Session을 재개한다.
15. 현재 Phase의 Camera Controls, Front / Rear Switch와 Orientation 안내에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
16. Rear Camera는 기본 1× Wide Device를 선택하고 Preview에서 1× 이상 Continuous Zoom을 제공하며 승인된 Maximum Product Quality Limit으로 Clamp한다.
17. Front Camera에 Zoom Capability나 UI를 노출하지 않고 Front Preview를 Mirrored Appearance로 표시한다.
18. Camera Authorization, Required Capture Device / Session Configuration과 실제 Running 상태를 Preview Readiness에 반영하며 Recording / Import 책임을 추가하지 않는다.
19. Project Orientation, Device Physical Orientation, UI Orientation과 Video Presentation Orientation Signal을 분리한다.
20. Portrait Project의 Portrait Posture와 Landscape Project의 Landscape Left / Right를 유효 상태로 판단하고 Mismatch / Face Up / Face Down / Unknown / Unstable 상태를 Recording Start에 유효하지 않은 상태로 제공한다. (2026-12-21 주석: Face Up / Face Down의 의미는 ADR-033 Amendment 3이 바꾸었다 — DECISIONS 참조. 이 항목은 Phase 3 당시 기록이다.)
21. Camera Capability가 기대와 다르거나 unavailable이면 Low-level Error를 직접 노출하지 않는 Typed Failure로 전달한다.

## Unit Tests

- Camera Position State
- Orientation Mismatch Policy
- Permission State Mapping
- Camera Switch State Rule
- Rear Zoom 1× Minimum / 승인된 Maximum Clamp Policy
- Camera-only Authorization과 Preparation / Running Readiness 및 Permission → Prepare → Start 순서
- Portrait / Landscape Left / Landscape Right Eligibility 및 Face Up / Down / Unknown / Unstable 거부
- Project / Device / Presentation Orientation State 분리

## UI Tests

실제 Camera 대신 Mock Camera Service를 사용한다.

- Permission Granted State
- Permission Denied State
- Rear / Front Switching UI
- Orientation Mismatch UI
- Rear Zoom 승인 Interaction과 Zoom 상태 Visual Feedback
- Camera Denied / Restricted 안내와 Shutter 비활성화 및 결정적인 Mock Service 사용
- 첫 실행 Onboarding → Portrait Camera 진입과 이후 실행의 Portrait Camera 직접 진입
- Camera Chrome의 Projects Access → Recent Projects 이동
- Landscape Camera Layout / Control Rail UI Test는 V1 범위가 아니다.

## Physical Device Test

iPhone 12에서 다음을 검증한다.

- Rear Preview
- Front Preview
- Rear 1× Wide Device Selection
- Rear Preview에서 1×부터 승인된 Maximum까지 Continuous Zoom과 Clamp
- Front Preview Mirrored Appearance와 Front Zoom UI 없음
- Front / Rear Switching
- Portrait Project에서 Orientation 안내와 Landscape 자세의 조용한 `Rotate your iPhone`
- Splash → (첫 실행 Onboarding →) Portrait Camera 진입
- Camera Chrome Projects Access → Recent Projects
- Face Up / Face Down / Unknown / Unstable 상태의 Recording Start 차단 (2026-12-21 주석: Face Up / Face Down의 의미는 ADR-033 Amendment 3이 바꾸었다 — DECISIONS 참조. 이 항목은 Phase 3 당시 기록이다.)
- Camera Permission 요청 / Denied / Restricted 상태와 Shutter 비활성화
- Background / Foreground Session 복구

## UI Accessibility Verification

현재 Phase의 Camera Controls, Front / Rear Switch와 Orientation 안내에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- Camera Preview가 안정적으로 표시된다.
- Front와 Rear Camera를 Recording이 없는 상태에서 전환할 수 있다.
- Rear Camera는 기본 1× Wide를 사용하고 Preview에서 1× 이상 Continuous Zoom이 승인된 Maximum Quality Limit 안에서 동작한다.
- 0.5× Ultra Wide / Telephoto / Lens Selector와 Front Camera Zoom이 MVP Camera UI에 노출되지 않는다.
- Front Preview는 Mirrored Appearance를 사용한다.
- Camera Permission과 실제 Session Configuration / Running 상태가 준비되기 전 Preview Ready로 보고하지 않으며 Microphone은 요청하지 않는다.
- Orientation Mismatch / Face Up / Down / Unknown / Unstable 상태는 Recording Start 불가 상태로 전달되고 Landscape Left / Right는 모두 Landscape Project에 유효하다.
- Session Start / Stop으로 UI가 Freeze되지 않는다.
- Project Orientation이 Device Rotation으로 변경되지 않는다.
- iPhone 12에서 Preview가 안정적이다.
- Splash 이후 첫 실행은 Permission Onboarding을 거쳐, 이후 실행은 곧바로 Portrait Camera에 도달한다.
- Camera Chrome의 Projects Access로 전용 Recent Projects에 진입할 수 있다.
- App Launch만으로 비어 있는 Vlog Project가 저장되지 않는다.
- V1 Camera UI에 Format Chooser와 Landscape Camera Layout이 존재하지 않는다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

Recording 없이 Camera Infrastructure가 안정적으로 검증되어야 한다.

ADR-032의 Portrait-only V1, Splash 진입, Direct-to-Camera Root와 Camera Chrome Projects Access가 iPhone 12에서 확인되어야 한다.

2026-09-14: 위 Exit Criteria를 iPhone 12에서 충족했다.

ADR-023의 Rear 1× Wide, Preview Zoom Range, Front Preview Mirroring, Permission Readiness와 Orientation Eligibility가 iPhone 12에서 검증되고 Rear Maximum Product Quality Limit 및 Structural UX Gate가 승인되어야 한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 4 — Video Recording

**Status:** Completed — `main` `dbc1f9d` (`feat: complete phase 4 recording`)로 구현·병합되었고 Phase 5가 이 Baseline 위에 구현·완료되었다. 아래 Decision Gate / Implementation Task 서술은 Phase 4 계획과 구현 당시의 기록이며 Active Blocker가 아니다.

ADR-032에 따라 Phase 4 Recording은 V1 Portrait 9:16만 대상으로 하며 Landscape Recording 복원은 Post-V1 Product Decision이다.

### ADR-033 Capture-First Revision — 2026-09-14

ADR-033은 이 Phase의 전제를 다음과 같이 바꾸며 아래 본문 중 충돌하는 항목은 이 Revision을 따른다.

- Direct Camera Recording은 Project를 만들지 않고 Project-owned Media로 Commit하지 않는다. 결과는 `Temporary Staging → Finalize → 검증 → Photos Add Save → Staging 삭제` Lifecycle을 따른다.
- 성공 Capture는 Photos에 실제로 존재하는 Media에만 대응한다. Photos Save 실패는 성공으로 보고하지 않고 Project를 만들지 않으며 복구 가능한 Save Error와 명시적 Recovery Policy를 따른다.
- Microphone은 선택 권한이다. Denied / Restricted여도 무음 Video Recording을 허용하고 `mic.slash` 상태와 상태별 Control 동작(`.notDetermined` 요청 / `.denied` Settings / `.restricted` 설명)을 제공한다.
- 첫 실행 Onboarding은 `Camera → Microphone → Photos Add`를 설명 후 한 번에 하나씩 요청하며 Location은 요청하지 않는다.
- Direct Capture 최소 길이는 1.0초다. Manual Early Stop / Interruption / Background 시 1.0초 이상이고 Finalization이 성공하면 Photos에 저장하고 미만이면 폐기한다. Background에서 Recording을 계속하지 않는다.
- Hard Crash 이후에는 Best-effort Staging Recovery만 수행한다.
- Recording 시작은 upright Portrait 자세에서만 허용하며 Landscape / Face Up / Face Down / Unknown / Unstable에서는 거부한다.
- Recording 중 Duration Picker / Flip / Projects / Navigation을 잠그고 Shutter만 Manual Stop으로 유지한다. Shutter 주변 Circular Progress Ring이 `elapsed / selected maximum`을 표현하며 큰 숫자 Timer를 두지 않는다.
- Recording State는 `idle → preparing → recording → finishing → savingToPhotos → idle`, 실패 시 `failed / cleanup → idle`이며 Project 생성은 포함하지 않는다.
- ADR-020 / ADR-021 / ADR-024의 Transactional Commit, Late Commit 차단, Recovery Classification과 Storage Preflight는 Photos Import와 Phase 5의 Project Media Materialization(Select Clips)에 계속 적용되며, Recording에는 Staging File Write와 Photos Save를 위한 Storage Preflight / Cleanup만 적용한다.
- Select Clips, 단일 저장 Project 생성, Load Last Saved, 대체 확인과 Safe Atomic Replacement는 Phase 5가 소유하며 Phase 4는 구현하지 않는다.

Microphone Permission / Input / Audio Session과 Camera + Microphone Recording Readiness는 Phase 4 소유이며 Phase 3 Preview Foundation은 Camera Permission만 사용한다.

## Goal

ADR-029의 `1s / 2s / 3s / 4s / 5s` 최대 Duration Selector, 기본 `3s`, Manual Early Stop과 선택한 Maximum Auto Stop을 실제 iPhone에서 완성한다.

Duration은 Clip 사이에 변경 가능한 Capture-level 설정이며 Project Orientation의 불변성은 유지한다.

Preset은 정확한 Output 길이를 강제하지 않으며 3s 선택 후 1.4초 Stop도 허용한다.

Phase 4 Recording 구현 전 기존 Domain Policy / Test를 `0 < effectiveClipDuration <= 5 seconds`로 정렬한다.

### Documentation-first Transition Inventory

현재 Swift 구현은 아직 ADR-029의 5초 상한을 구현하지 않았으며 아래 목록은 변경 대상 / 검증 경로이고 완료 기록이 아니다.

| 현재 구현 / Test | 현재 상태 | Migration Owner |
| --- | --- | --- |
| `MellowApp/Domain/Policies/ClipPolicy.swift` — `maximumDuration`, `validateEffectiveDuration` | 상수는 `.seconds(10)`이며 공통 Validation도 이 상한을 사용한다. | Phase 4: 실제 Recording 도입 전에 5초 상한으로 정렬한다. |
| `MellowApp/Domain/Models/VlogClip.swift` — initializer, `assigningSortOrder` | `trimDuration` Validation이 기존 ClipPolicy에 의존하며 Recorded / Imported 모두 기존 상한을 적용한다. | Phase 4: 공통 Policy 변경 후 생성 / Reorder 경로를 검증하며 별도 상한을 중복 구현하지 않는다. |
| `MellowApp/Core/Persistence/PersistedVlogModels.swift` — `PersistedVlogClip.domainValue(projectID:)` | VlogClip 복원 시 기존 Policy에 의존하며 독립적인 Duration 상수는 없다. | Phase 4: 새 Policy의 Persistence Round-trip / 복원 영향과 Integration Test를 확인한다. |
| `MellowTests/DomainModelsTests.swift` — `testTenSecondClipIsAccepted` | 10초 Clip을 허용한다. | Phase 4: 5초 경계 허용 Test로 정렬한다. |
| `MellowTests/DomainModelsTests.swift` — `testClipLongerThanTenSecondsIsRejected` | `6_001 / 600`초로 기존 상한 바로 위를 검증한다. | Phase 4: 5초 바로 위 거부 경계로 정렬한다. |
| `MellowTests/DomainModelsTests.swift` — `testProjectDurationSumsEffectiveClipDurations` | 3초 + 7초 Clip을 사용한다. | Phase 4: 각 Clip이 새 상한을 만족하는 Fixture로 정렬하며 Project Total 자체의 10초는 유효하다. |
| `MellowTests/DomainModelsTests.swift` — `makeClip` | 기본 Fixture가 10초이며 Reorder Test도 이를 사용한다. | Phase 4: 새 상한에 맞는 Fixture와 Reorder 검증으로 정렬한다. |

Phase 3 Camera Foundation과 UI-only Duration Selector는 실제 Recording / Auto Stop 또는 5초 Domain Migration의 구현 완료를 뜻하지 않으며 Photos Import / Trim도 이후 Phase에 남긴다.

Phase 6는 공통 Policy에 맞는 5초 이하 전체 Source의 Import / Normalization / Materialization을 구현하고 Phase 7은 Trim 검증을 구현하며 ADR-042에 따라 Photos Source 전체 길이에도 5초 상한을 적용한다. (2026-12-18 ADR-058: 5초를 넘는 Source는 거부하지 않고 사용자가 고른 1.0–5.0초 구간만 같은 Phase 6 Pipeline으로 가져온다; 모든 Clip의 5초 상한은 그대로다.)

Phase 3는 기존 Camera Shell / Structural UX 경계 안에서 Selector 배치와 Interaction 구조만 결정하며 실제 Selector의 Recording 동작과 Domain / Test Migration은 Phase 4에 남긴다.

### Camera Shell Transition Inventory

현재 Swift/WIP 구현에서 다음 항목은 문서 승인 대상과 정렬 대상인 이행 미스매치로 추적한다.

ADR-032 이후 현재 Swift/WIP과 문서 기준의 이행 미스매치는 다음과 같으며 문서 Review 이후 구현 정렬 작업으로 수행한다.

- `OrientationSelectionView` / Format Chooser가 남아 있으므로 Splash → (첫 실행 Onboarding →) Portrait Camera Root로 정렬해야 한다.
- Camera 구성에 Landscape Composition과 Landscape Trailing Control Rail이 남아 있으므로 Portrait-only V1 범위로 단순화해야 한다.
- Landscape Camera UI Test와 Landscape Accessibility Geometry 검증이 남아 있으므로 V1 범위에서 제외해야 한다.
- Projects Button이 Format Chooser에 있으므로 Camera Chrome의 Upper Trailing으로 이동해야 한다.
- Project 생성이 Orientation 선택에 묶여 있으므로, Format Chooser 제거 후에도 App Launch만으로 빈 Project를 저장하지 않는 ADR-032 Invariant를 유지해야 한다.
- Launch / Splash Branding이 아직 `MellowSplashLogo`와 연결되지 않았으므로 Native Launch Presentation에 통합해야 한다.

다음 Camera Foundation 작업은 보존 대상이며 이 정렬로 폐기하지 않는다.

- `CameraCaptureService`, `AVFoundationCameraService`, `CameraSessionWorker`, `FakeCameraCaptureService`, `CameraModel`
- Orientation / Readiness 모델링, Front / Rear Switching, Front Mirroring, Rear Zoom
- Camera-only Permission Flow, Prewarming, Session Lifecycle 정확성과 Stop-on-leave 동작
- iPhone 12에서 확인한 약 200–300 ms Camera 재진입 성능
- 기존 Accessibility Audit Coverage


Preset의 Relaunch 유지, Project별 기억과 기존 Clip 영향은 Phase 4 구현 전 사용자 결정 Gate로 남긴다. — **Resolved(2026-11-24, 소유자 승인 — ADR-029 Clarification):** 마지막으로 선택한 Duration을 App-level Preference로 기억해 다음 실행에서 복원하며(없거나 무효면 3초) Project별로 기억하지 않고 기존 Clip에 영향을 주지 않는다.

최초 Production Media를 생성하는 Phase이므로 공통 Media Commit Lifecycle의 최소 구현과 기본 Crash / Relaunch Recovery를 이 Phase에 포함한다.

이 안전성 구현을 Phase 10까지 미루지 않는다.

## Included

- 1080p 30 fps Recording
- Audio Recording
- Manual Stop
- 선택한 최대 Duration Auto Stop
- Recording Progress
- Clip File Staging(Temporary, Photos Save 후 삭제)
- Safe Media Write
- Photos Add 권한과 Direct Photos Save
- Microphone 권한 상태와 무음 Recording
- 첫 실행 Onboarding의 Camera → Microphone → Photos Add 순차 요청
- Direct Capture 최소 1.0초 검증
- Recording Control Lock
- Best-effort Staging Recovery
- Front Camera Recording
- Rear Camera Recording
- Rear Active Recording Continuous Zoom
- Recording Start Orientation Match Gate
- Front Preview / Recorded Result Mirroring Parity
- Camera Recording Readiness(Microphone은 선택)
- Recording Haptic 기본 구현
- Interruption 기본 대응

## Explicitly Excluded

- Project 생성 / Project Clip 추가 / Project-owned Media Commit: ADR-033에 따라 Phase 5 소유
- Select Clips / Load Last Saved / Project 대체 UI: Phase 5 소유
- Location 권한
- Front Camera Zoom
- 0.5× Ultra Wide / Telephoto / Lens Selector
- Focus Control
- Exposure Control
- Torch
- Camera Switch during Recording
- Filters
- 4K Recording
- 60 fps Recording

## Architecture Contract Before Implementation

`ARCHITECTURE.md` 25절과 59절 및 Accepted ADR-020의 저장 완료, Validation, Failure Boundary, Recovery와 Cleanup 계약은 Phase 4 진입 전에 확정되어 있어야 한다.

구현 시점에는 Process Death 이후 Operation / Project / Clip / Media의 연결을 복구할 수 있는 가장 단순한 Durable Representation을 사용하며 특정 Manifest Format이나 Database Uniqueness 구현을 미리 고정하지 않는다.

ADR-021의 Project Invalid Target과 Late Commit 차단 계약도 Recording Finalization부터 적용하며 기존 Project Delete 경로와 연결한다.

ADR-023의 Rear 1× Wide / Continuous Zoom, Front Mirroring, Camera / Microphone Permission, Orientation Match와 Mid-record Rotation 계약도 Phase 4 Recording Flow에 적용한다.

ADR-024의 Operation-aware Storage Preflight, Operation-scoped Shortage, No Silent Quality Downgrade와 Runtime Disk Full Safety 계약도 최초 Media Writing 전에 적용한다.

## Decision Gate Before Implementation

### Recording Storage Technical Gate

실제 Recording Media Writing을 구현하기 전에 다음 항목을 사용자 승인으로 확정한다.

- 최대 5초 Recording의 Estimated Peak Additional Storage 계산 방법
- Recording에 필요한 Safety Reserve 정책
- 승인된 1080p / 30 fps Capture Profile과 Storage Estimate의 관계

정확한 Capture Codec / Bitrate, Estimate Formula의 상수와 Safety Reserve bytes는 이 Gate에서 실제 Pipeline Profile을 기준으로 결정하며 이번 Baseline에서 값을 임의로 고정하지 않는다.

이 Gate는 ADR-024의 `Required Free Space = Estimated Peak Additional Storage + Safety Reserve` 계약을 구체화해야 하며 해결되기 전에는 실제 Recording Media Writing 구현을 시작하지 않는다. — **Resolved for V1(2026-11-24, 소유자 승인 — ADR-024 Clarification):** V1 Capture는 Estimate + Reserve 계산 대신 Recording File 생성 전 Staging Volume의 Available Capacity 200 MiB 이상이라는 고정 규칙을 쓴다(정확히 200 MiB 통과, 미만 · 읽기 불가는 차단). 위 Estimate / Bitrate 상수 항목은 V1에서 쓰지 않는다.

### Orientation-During-Recording Gate — Resolved 2026-09-14

ADR-033 Resolution: Recording 시작은 upright Portrait에서만 허용하고, 시작 후에는 Clip의 Capture / Output Orientation을 Recording 전체 동안 Portrait으로 고정한다. 이후 Landscape / Face Up / Face Down / Unknown / Unstable로 바뀌어도 자세 변경만으로는 Stop / Restart하거나 Orientation을 바꾸지 않으며 Shutter Stop, 최대 Duration 도달, Inactive / Background / System Interruption에서만 종료한다. Active Recording 중에는 `Rotate your iPhone`을 차단 상태로 사용하지 않고 종료 직후 자세를 재평가하여 다음 Recording의 Readiness를 복원한다.

### Structural UX Gate

Recording UI를 구현하기 전에 다음 Structural UX Pending을 사용자 승인으로 해결한다.

- 확정된 Circular Progress Ring의 Layout-level 표현과 Record Control 주변 배치
- Progress Ring의 색상 / 표현 (ADR-033: 큰 숫자 Timer와 `00:02 / 00:03` Text는 두지 않는다)
- Photos 저장 완료 / 저장 실패 Feedback의 비 Haptic Presentation 구조와 `mic.slash` Control의 배치
- Recording Storage 부족으로 해당 작업을 시작할 수 없고 기존 Media는 유지되며 공간 확보 후 재시도할 수 있다는 상태의 Presentation 구조

Phase 3에서 승인한 Camera Layout을 재사용하며 ADR-029의 선택형 최대 1–5초 Recording, Manual Stop / Auto Stop과 Circular Progress Ring 방향은 다시 Open으로 만들지 않는다.

Recording Haptic은 H04 사용자 승인에 따라 Start에는 제공하지 않고 Successful Manual Stop과 Successful selected-maximum Auto-stop 완료 시 동일한 종료 의미의 subtle completion haptic을 제공하며 이 UX Gate에서 사용 여부를 다시 결정하지 않는다.

Recording Error / Interruption의 Haptic은 별도 Pending으로 유지하며 정상 Recording의 승인 정책을 다시 Open으로 만들지 않는다.

## Implementation Tasks

1. `AVCaptureMovieFileOutput` 기반 Recording을 구현한다.
2. 기본 Capture Profile을 1080p 30 fps로 설정한다.
3. Recording Start와 Stop API를 구성한다.
4. 사용자가 선택한 최대 Duration 이전 언제든 Stop할 수 있게 한다.
5. Capture Pipeline 자체에서 선택한 Maximum Duration을 강제한다.
6. UI Progress Ring을 구현한다.
7. Progress 계산은 Monotonic Time을 사용한다.
8. 선택한 최대 Duration Auto Stop 이후 정상 Completion Flow로 들어간다.
9. Audio Track이 포함되도록 구성한다.
10. Recording 결과를 App-owned Temporary Staging File에 생성하고 Incomplete Write와 Completed Staging을 구별하며 Project / Clip Identity를 만들지 않는다.
11. Finalize된 Staging Media의 Playability와 `1.0s <= duration <= selected maximum`을 검증하며 1초 미만은 폐기한다.
12. 검증된 Media를 Photos Add 권한으로 사용자 Photos Library에 저장하고 저장 성공 후에만 Staging File을 삭제한다.
13. Photos Save 실패 시 성공으로 보고하지 않고 복구 가능한 Save Error를 표시하며 Staging Asset은 명시적 Recovery Policy에 따라 보존 / 정리한다.
14. Photos에 실제로 존재하는 Media에만 성공 Capture UI를 대응시킨다.
15. Recording Start에 Haptic이 발생하지 않도록 하며 Record Button Tap 또는 Recording Start 성공을 Haptic 발생 조건으로 사용하지 않는다.
16. Successful Manual Stop과 Successful selected-maximum Auto-stop 완료 시 "이 Clip의 Recording이 종료되었다."라는 동일한 의미의 subtle completion haptic을 제공하고 기존 Visual Recording State / Circular Progress / Completion State를 유지한다.
17. Recording 중 App Background 또는 Session Interruption을 처리한다.
18. Background / Interruption 시 즉시 정지 / Finalize하고 1.0초 이상이면 Photos에 저장, 미만이면 폐기하며 Background에서 Recording을 계속하지 않는다.
19. 다음 실행에서 Crash가 남긴 Staging Media를 Best-effort로 검증하여 Playable이고 1.0초 이상이면 Photos Recovery Save를 시도하고 아니면 삭제한다.
20. Recovery Save는 Photos Save가 실제로 성공한 경우에만 성공으로 보고하며 동일 Staging Asset의 중복 저장을 방지한다.
21. Staging Artifact는 Photos Save 성공 또는 Recovery 판정 이후에만 정리하며 Cleanup 실패가 이미 Photos에 저장된 Clip을 무효화하지 않게 한다.
22. Recording 중 Duration Picker, Flip, Projects와 Navigation을 잠그고 Shutter만 Manual Stop으로 유지하며 저장 성공 / 폐기 / 실패 후 복원한다.
23. Recording 성공 / Photos Save 성공 어느 경우에도 VlogProject를 생성하지 않는다.
24. Recording Control, 현재 시간 / Progress 표현과 저장 완료 Feedback에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
25. Rear Camera의 승인된 Zoom Range 안에서 Active Recording 중 Continuous Zoom을 지원하고 Zoom 변경이 현재 Recording을 Stop / Restart하거나 새 Clip을 만들거나 선택한 최대 Duration Timer와 Durable Media Operation Identity를 Reset하지 않게 한다.
26. Front Recording에는 Zoom UI나 Behavior를 제공하지 않는다.
27. Record Request에서 Camera Authorization, Photos Add Authorization, Required Capture Device와 Session Configuration, upright Portrait 자세를 Media Writing과 Progress / 선택한 최대 Duration Timer 시작 전에 검증하며 Microphone은 Audio 포함 여부만 결정한다.
28. Microphone이 Denied / Restricted이면 무음 Video Recording을 허용하고 `mic.slash` 상태와 상태별 Control 동작을 제공하며, Photos Add가 Denied / Restricted이면 Capture 시도 시 Settings / Recovery 경로를 제공하고 성공 Capture로 취급하지 않는다.
29. Recording 시작은 upright Portrait 물리 자세에서만 허용하고 Landscape / Face Up / Face Down / Unknown / Unstable에서는 거부하며 Phase 3 Preview / Readiness 표현은 유지한다.
30. Recording 시작 시 Clip Orientation을 Portrait으로 고정하고, Mid-record 자세 변경(Landscape / Face Up / Face Down / Unknown / Unstable)만으로 현재 Recording을 Stop / Restart하거나 새 Clip을 만들거나 Orientation / Aspect Ratio를 변경하거나 Camera를 전환하거나 Active Rear Zoom을 Reset하지 않게 하며, Active Recording 중 `Rotate your iPhone`을 차단 상태로 표시하지 않는다.
31. Recording 종료 직후 물리 자세를 재평가하여 upright Portrait이 아니면 `Rotate your iPhone` Readiness 안내를 복원하고 다음 Recording을 막으며, upright Portrait으로 돌아오면 Ready 상태를 복원한다.
32. Direct-recorded Front Clip이 Preview에서 본 Mirrored Appearance를 이후 Preview / Editing / Export에서도 유지하도록 승인된 Transform Ownership을 적용한다.
33. Interruption은 Successful Manual Stop이나 Auto-stop으로 표시하지 않고 Completion Haptic을 자동 발생시키지 않으며 결과 Media는 1.0초 규칙과 Finalization 검증에 따라 Photos 저장 또는 폐기한다.
34. Recording Operation과 실제 Media Writing을 시작하기 직전에 작업 대상 Volume의 현재 Usable Capacity를 확인하고 승인된 최대 5초 Capture Profile의 예상 Media, Staging / Finalization Overhead, Transactional Commit과 Recovery-safe Overlap 및 Safety Reserve를 반영한 Required Free Space를 계산한다.
35. Recording Storage Preflight가 실패하면 Operation-owned Artifact나 부분 Operation State를 만들지 않고 Recording / Progress / 선택한 최대 Duration Timer를 시작하지 않으며 기존 Clip과 Draft를 변경하지 않는다.
36. Recording 공간 부족은 해당 Recording만 차단하고 앱 전체를 Fatal State로 전환하거나 1080p / 30 fps, Audio 또는 최대 Recording Duration을 조용히 낮추지 않는다.
37. Preflight 통과 후 Write / Finalization 도중 Disk Full이 발생하면 Partial Output을 성공 Capture로 표시하지 않고 Staging Artifact를 Recovery Candidate 또는 Disposable로 분류한다.
38. Finalize는 성공했지만 Photos Save가 실패하면 Staging Media를 Recovery Candidate로 보존하고 재시도 가능하게 하며 성공으로 보고하지 않는다.
39. 사용자가 공간을 확보한 뒤 새로운 Recording을 재시도할 수 있게 하며 실패한 Operation의 정리가 Photos에 이미 저장된 Clip이나 저장 Project를 손상시키지 않게 한다.

Completion Haptic을 종료 직전 예고 신호로 사용하지 않으며 Haptic을 사용할 수 없거나 사용자가 인지하지 못해도 기존 Visual Feedback으로 Recording 상태를 이해할 수 있게 한다.

정확한 Haptic API / Style / Intensity / Sharpness / Pattern / Duration / Generator 구현은 승인된 의미를 유지하는 적절한 Native iOS 방법으로 Phase 4 구현 중 선택하고 실제 iPhone 12에서 Tuning하며 이 문서에서 특정 API나 값을 확정하지 않는다.

Interruption으로 짧아진 Recording의 보존 여부는 기존 확정 Policy와 Validation을 따르며 불완전한 Write를 정상 Final Media로 승격하지 않는다.

## Unit Tests

- 1 / 2 / 3 / 4 / 5초 최대 Preset, 기본 3s, Clip 사이 선택 변경과 Manual Early Stop Policy
- 3s 선택 후 1.4초 수동 종료 및 각 Preset별 Auto Stop
- Domain에서 5초 허용 / 5초 초과 및 0 이하 거부
- Manual Stop State
- Auto Stop State
- Recording Progress Calculation
- Invalid Recording Completion 처리
- 성공 Capture(Photos 존재) 조건과 Progress State의 구분
- 1.0초 미만 Manual Stop / Interruption / Background 폐기와 1.0초 이상 저장 판정
- Recording 성공 / Photos Save 성공 시 Project 미생성
- Recording 중 Control Lock과 종료 후 복원
- 정상 Recording Start에서 Haptic Event가 발생하지 않음
- Successful Manual Stop과 Successful selected-maximum Auto-stop이 동일한 Completion 의미의 Haptic Event로 연결됨
- Active Rear Zoom 변경 중 동일 Clip / Timer / Media Operation Identity 유지와 승인 Range Clamp
- Camera / Photos Add Permission, Capability, upright Portrait 자세 실패 시 Recording / Progress / Timer 미시작 및 Microphone Denied 시 무음 Recording 허용
- Recording Start Gate: upright Portrait 시작 허용, Landscape / Face Up / Face Down / Unknown / Unstable 시작 거부
- Portrait 시작 → Recording 중 Landscape 회전 → Recording 계속, Portrait 시작 → Recording 중 Face Up → Recording 계속
- Mid-clip에 Clip / Output Orientation과 Rear Zoom 상태가 변하지 않음
- 유효하지 않은 자세에서 종료 → 다음 Recording 차단, upright Portrait 복귀 → Ready 복원
- Interruption과 Successful Completion State / Haptic Event 분리
- 승인된 Capture Profile 기반 Recording Estimated Peak Additional Storage와 Safety Reserve 입력 적용
- Storage Preflight 실패 시 Recording Operation / Progress / 선택한 최대 Duration Timer 미시작
- Recording Storage 부족이 다른 사용 가능한 Operation을 전역 차단하지 않는 상태 분리
- Storage 부족 시 1080p / 30 fps, Audio와 최대 Duration 유지 및 Silent Downgrade 금지
- Runtime Disk Full과 Photos Save 실패의 Failure State 및 Staging Recovery Candidate 분류

## Integration Tests

- 생성된 Movie File이 AVAsset으로 열리는지 확인
- Microphone Authorized 시 Audio Track 존재, Denied 시 무음 Video 확인
- `1.0s <= Duration <= selectedMaximum <= 5 seconds` 확인과 1초 미만 폐기
- Photos Add Save 성공 후 Staging File 삭제 확인

Media Commit의 주요 Failure Boundary에 기본 Failure Injection Integration Test를 적용한다.

| Boundary | 검증 결과 |
| --- | --- |
| A. File 생성 전 실패 | Committed Clip 없이 Operation을 안전하게 정리한다. |
| B. Write 도중 실패 | Incomplete Output과 Completed Staging을 구별하고 Partial Output을 등록하지 않는다. |
| C. Staging 작성 완료 후 중단 | 새 실행에서 Durable Identity로 Valid Staging을 연결하여 복구하며 일반 Temporary Cleanup으로 삭제하지 않는다. |
| D. Validation 실패 | 정상 Clip Metadata를 생성하지 않고 Ownership과 Operation State를 확인하여 Cleanup을 분류한다. |
| E. Normalization 도중 실패 | 정규화가 필요한 경로에서 Incomplete Output을 Final Media로 등록하지 않고 Valid Source / Staging을 보존한다. |
| F. Materialization 후 Metadata Save 직전 또는 Save 실패 | 정상 Clip을 표시하지 않고 Media를 Recovery Candidate로 보존하며 재실행 후 동일 Identity로 Metadata Commit을 재개한다. |
| G. Metadata Save 성공 직후 UI Update 전 중단 | Persisted Metadata로 Clip을 한 번만 복구한다. |
| H. Cleanup 실패 | Committed Clip을 유지하고 반복 Cleanup에서 이미 정리된 Artifact로 인한 오류를 반복하지 않는다. |

Phase 4에서 Normalization이 필요하지 않은 Recording 경로는 임의의 Codec / HDR 정책을 추가하지 않고 공통 실패 처리 계약을 검증하며 실제 Import Normalization Pipeline은 Phase 6에서 검증한다. — **ADR-046(2026-09-18):** Capture Codec은 이후 H.264 · SDR · QuickTime으로 확정되었고 Phase 4 구현은 아직 Default Codec에 의존한다(Phase 6 Task 29b에서 명시 적용).

ADR-033에 따라 Recording은 Project를 만들거나 참조하지 않으므로 Project Delete / Late Commit 경합은 Recording 경로에 적용하지 않는다. 이 계약은 Phase 5의 Project Media Materialization(Select Clips)과 Photos Import에서 검증한다.

Recording Storage Preflight 부족 상태를 주입하여 Operation-owned Artifact, Recording, Progress와 선택한 최대 Duration Timer가 시작되지 않고 기존 Committed Clip과 Draft가 유지되는지 확인한다.

Staging Write, Finalization과 Metadata Persistence 경계에서 Runtime Disk Full을 주입하여 Partial Output이 성공으로 Commit되지 않고 Valid Media가 Recovery Candidate로 보존되며 안전하게 분류된 Disposable Artifact만 정리되는지 확인한다.

공간 확보 후 Recording을 재시도하여 이전 실패의 Cleanup / Reconciliation과 새 Commit이 중복 Clip이나 기존 Media 손상을 만들지 않는지 확인한다.

## Physical Device Test

iPhone 12에서 다음을 반드시 검증한다.

- Rear Camera 2초 Manual Stop
- Rear Camera 4초 Manual Stop
- Rear / Front Camera의 1 / 2 / 3 / 4 / 5초 각 Preset Auto Stop과 Manual Early Stop
- Front Camera Recording
- Rear Camera 1× Recording
- Recording 전 Rear Zoom
- 하나의 Clip Recording 중 Rear Zoom In과 1× 복귀
- Rear Zoom으로 Clip이 분리되거나 선택한 최대 Duration Timer가 Reset되지 않음
- 승인된 Rear Maximum Zoom Clamp
- Front Preview와 Direct-recorded Result의 Mirrored Appearance 일치
- Audio 정상 Recording
- 연속 여러 Clip 촬영
- Recording 후 즉시 다음 Recording
- Portrait 9:16 Capture (V1은 Portrait 전용, ADR-032 / ADR-033)
- upright Portrait에서만 Recording Start 허용, Landscape / Face Up / Face Down / Unknown / Unstable 시작 차단
- Portrait 시작 후 Landscape / Face Up으로 회전해도 Recording이 계속되고 Clip Orientation이 Portrait으로 유지됨
- Recording 종료 직후 자세 재평가로 다음 Recording Readiness 복원
- 1×이 아닌 Rear Zoom 상태에서 Recording 중 Device Rotation에도 Zoom 유지
- Camera 또는 Photos Add Permission Denied / Restricted에서 성공 Capture 차단(Settings Recovery) 및 Import 접근 가능
- Microphone Permission Denied / Restricted에서 무음 Video Recording 허용, `mic.slash` 상태 표시 및 Import 접근 가능
- Background Interruption
- 승인된 5초 Recording의 실제 Storage Growth와 Preflight Estimate의 합리성 측정
- Recording Storage Preflight 부족 시 Recording / Progress / 선택한 최대 Duration Timer 미시작과 기존 Clip / Draft 보존
- Runtime Disk Full 주입 가능한 범위에서 Partial Output 미등록, Recovery Classification과 공간 확보 후 재시도
- 저장 경계에서 중단 후 Relaunch 시 Valid Staging / Materialized Media의 복구와 중복 Clip 방지
- Recording Finalization 중 Project Delete 이후 Late Result와 Relaunch가 Project를 되살리지 않는지 확인
- Record Button Tap / Recording Start 성공에 Haptic이 없고 Successful Manual Stop / selected-maximum Auto-stop 완료 시 subtle completion haptic이 동일한 종료 의미로 인지되는지 확인
- 종료 직전 예고 Haptic이 없으며 Haptic을 사용할 수 없거나 인지하지 못하는 경우에도 Visual Recording State / Circular Progress / Completion State로 상태를 이해할 수 있는지 확인

### Recording Baseline Measurement Evidence

Phase 4는 Physical iPhone 12에서 Rear / Front Camera, 최대 5초 Recording, Active Rear Zoom, Repeated Clip Capture, Commit, Thumbnail과 Draft Persistence를 포함한 재현 가능한 Recording Baseline Measurement Evidence를 남긴다.

Evidence에는 Scenario, Build / Commit, actual Recording Behavior, Relevant Elapsed 또는 Commit-latency Observation, Memory / Thermal Anomaly와 Repeated Capture Observation을 기록하며 Capture Stability, Completion Reliability와 Unexpected Dropped 또는 Failed Capture를 함께 관찰한다.

이 Baseline Measurement는 Phase 13 Performance Acceptance Profile의 Input이며 이 Phase에서 Final Numeric Performance Threshold를 요구하거나 임의로 만들지 않는다.

## UI Accessibility Verification

Recording Control, 현재 시간 / Progress 표현과 저장 완료 Feedback에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- 모든 저장된 Clip은 최대 5초다.
- 선택한 최대 Duration 도달 시 Recording이 자동 종료된다.
- Manual Stop이 안정적으로 동작한다.
- Recording Start에는 Haptic이 없고 Successful Manual Stop과 Successful selected-maximum Auto-stop 완료 시 동일한 종료 의미의 subtle completion haptic을 제공한다.
- Haptic은 종료 직전 예고나 유일한 상태 전달 수단이 아니며 사용할 수 없거나 인지하지 못해도 기존 Visual Feedback으로 Recording 상태를 이해할 수 있다.
- Video와 Audio가 정상 저장된다.
- Recording 중 Camera Switch는 불가능하다.
- Rear Zoom은 Recording 중에도 승인된 1× 이상 Range에서 동작하며 Recording / Clip / Timer / Project Orientation을 다시 시작하거나 변경하지 않는다.
- Front Recording에는 Zoom이 없고 Direct-recorded 결과는 Front Preview의 Mirrored Appearance를 유지한다.
- Camera 또는 Photos Add Permission이 없거나 upright Portrait 자세가 아니면 Recording / Progress / 선택한 최대 Duration Timer를 시작하지 않으며, Microphone 거부는 무음 Recording을 허용하고 Photos Import는 계속 사용할 수 있다.
- Mid-record Rotation은 현재 Recording이나 Clip Orientation / Active Rear Zoom을 변경하지 않고 Recording 종료 후 자세를 다시 검사한다.
- Interruption은 Successful Completion으로 표시하거나 Completion Haptic을 자동 발생시키지 않으며 결과 Media는 ADR-020 / ADR-021을 따른다.
- 연속 Recording으로 App이 불안정해지지 않는다.
- iPhone 12에서 실제 촬영이 정상 동작한다.
- Photos Save가 성공하기 전에는 성공 Capture로 표시하지 않으며 Progress만 표시할 수 있다.
- Durable Operation Identity로 재실행 후 Media와 Commit 상태를 연결할 수 있다.
- Metadata Save 직전 / 직후 실패 후에도 Valid Media가 잘못 정리되거나 Clip이 중복 등록되지 않는다.
- 기본 Failure Boundary Integration Test가 통과하며 Cleanup 실패가 저장 완료된 Clip을 무효화하지 않는다.
- Recording은 성공 / 실패 어느 경우에도 VlogProject를 생성하거나 수정하지 않는다.
- Recording 시작 전 Operation-aware Storage Preflight가 승인된 Estimate와 Safety Reserve를 적용하고 부족하면 Operation / Recording / Progress / 선택한 최대 Duration Timer를 시작하지 않는다.
- Runtime Disk Full 또는 Storage로 인한 Metadata Persistence 실패를 성공으로 표시하지 않고 기존 Media를 보호하며 Recovery Candidate를 보존한다.
- Storage 부족 때문에 Capture Quality, Frame Rate, Audio나 최대 Recording Duration을 자동으로 낮추지 않는다.
- 공간 확보 후 Recording을 안전하게 재시도할 수 있다.
- iPhone 12 Recording Baseline Measurement Evidence가 재현 가능한 Scenario와 Environment를 식별하며 Phase 13 Profile Approval의 Input으로 보존된다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

직접 촬영만으로 여러 Clip을 Project에 안전하게 추가할 수 있어야 한다.

공통 Media Commit Lifecycle과 기본 Relaunch Recovery가 Production Recording 경로에 적용되고 위 Failure Boundary Test 및 iPhone 12 검증이 완료되어야 한다.

승인된 Recording Haptic 정책의 Unit Test와 iPhone 12 검증이 완료되어야 하며 Phase 12를 최초 구현이나 사용 여부 결정 시점으로 삼지 않는다.

ADR-023의 Active Rear Zoom, Permission Readiness, Orientation Start Gate / Mid-record Rotation, Front Mirroring과 Interruption Safety 계약의 Test 및 iPhone 12 검증이 완료되어야 한다.

ADR-024의 Recording Estimate Formula와 Safety Reserve Gate가 구현 전에 승인되고 Preflight / Runtime Disk Full / Metadata Persistence Failure / Retry Integration Test 및 iPhone 12 실제 5초 Storage Growth 측정이 완료되어야 한다.

Recording Baseline Measurement는 `ROADMAP.md` 3.14절의 Evidence Contract에 따라 기록되어야 하지만 Final Performance Acceptance Threshold는 Phase 13 Gate에서 승인한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 5 — Clip Project Management

**Status:** Completed — `phase/05-clip-management`가 2026-09-17 `main`에 Fast-forward 병합되었다(`ff42ad2` `feat: add project representative thumbnail`, Phase 5 Final Exit Audit 통과). 아래 STEP 항목의 "구현 … Physical Review Pending" 표기는 각 STEP 구현 시점의 역사 기록이며 Phase 5 완료 시점의 Active Blocker가 아니다(Merge Rule에 따라 Exit Criteria / Device Evidence 충족 후 병합). Phase 6 Production 구현은 시작하지 않았다.

## Goal

촬영된 여러 Clip을 하나의 Mini Vlog 구조로 정리할 수 있게 한다.

### ADR-033 Ownership — 2026-09-14

ADR-033에 따라 이 Phase가 V1 Project Composition을 소유한다.

- Camera `Projects` Entry: 저장 Project가 없으면 `Select Clips`, 있으면 `Load Last Saved` / `Select Clips`.
- `Select Clips`에서 Photos Clip을 선택해 단일 편집 가능 Project를 생성하며 필요한 Media를 App-managed Project Storage로 Materialize한다(ADR-020 Transactional Commit 적용).
- 저장 Project가 있을 때의 대체 확인(`Creating a new project will replace your last saved project.`)과 Safe Atomic Replacement(A 보존 → B Workspace → Materialize → Persist → 검증 → 승격 → 그 뒤 A 제거) — **ADR-033 Revision 1(2026-10-02):** 순서는 A 보존 → B Workspace → Materialize → B Media · Metadata 확인 → Gate 안 A 재확인 → B 삽입과 A Metadata 삭제의 단일 Save → B 완전 · A 부재 확인 → 그 뒤 A Media 제거로 바뀌었다; Repository API만 구현되었고 Select Clips 연결은 Phase 6 Pending이다.
- Project 삭제 / 대체는 Mellow Editing Copy만 제거하며 Photos 원본을 절대 삭제하지 않는다.
- Multi-project Recent Projects Grid / Browser는 V1 Primary Flow가 아니며 Post-V1 복원 결정 전까지 구조만 보존한다.
- **Production Projects Wiring — 완료 2026-09-15 (Phase 5 STEP 7):** 일반 Camera `Projects` Control은 이제 Canonical `프로젝트` 화면(`.projectsEntry`)으로 진입하며 `새 프로젝트 시작`은 STEP 6의 실제 PhotosPicker Composition 경로를, `기존 프로젝트 불러오기`는 정확한 저장 Project UUID의 ProjectEditor를 연다. ADR-035 / ADR-036의 "DEBUG Routing으로만 도달" Transitional Staging은 종료되었다. 기존 Recent Browser(`.recent`)는 Canonical Camera 경로에서 더 이상 도달할 수 없고 Phase 2 / 3 회귀용 DEBUG 인자(`-uiTestLegacyRecentProjects`)로만 열리며 Post-V1 Multi-project 결정 전까지 구조만 보존한다.

- **Editor Real Clip Thumbnails + Immersive Timeline — 완료 2026-09-15 (Phase 5 STEP 8, Physical PASS on iPhone 12 테스트 기기):** `ClipThumbnailService`(Project-owned Committed Media, `ProjectMediaStore` Read-only URL Resolver, `AVAssetImageGenerator`, Effective-range Midpoint Frame, Bounded Memory Cache, In-flight Coalescing)와 `ProjectEditorModel`의 Identity 기반 Stale-result Protection이 Ordered Timeline에 실제 Portrait Thumbnail을 공급한다(ARCHITECTURE 56절 "Phase 5 STEP 8 Implementation"). ProjectEditor는 DESIGN 19절의 V4.1 Baseline(Editor 전용 Dark Workspace, Full Flexible Preview Canvas, ≈100pt Bottom Timeline Dock, 44 × 78pt Cell, Signature Orange 2pt Selected Outline, Duration Tag, 중립 Failure Placeholder, Production Timeline은 Add Slot 없이 Clip 1부터 시작)을 사용한다. Reorder / Delete / Undo / Add Clip(ADR-037 PhotosPicker, 미구현) / Unavailable Replace / Representative Thumbnail Wiring / Camera Content-slot 승격 / Playback은 아직 시작하지 않았다.

- **Clip Reorder + Persistence / Autosave — 구현 2026-09-16 (Phase 5 STEP 9, Physical Review Pending on iPhone 12 테스트 기기):** V4.1 Timeline의 Long Press(0.4초) + Horizontal Drag Reorder(Impact Haptic 1회, Lift 1.05, 이웃 Reflow, 32pt Edge Auto-scroll, Drop 시 1회 Commit)와 Non-drag Accessibility Action `앞으로 이동` / `뒤로 이동`이 `ProjectEditorModel`의 단일 Reorder 경로(`VlogProject.reorderClip` → `sortOrder` 0…n-1 정규화 → `ProjectRepository.update` → Read-back 검증 → Committed Order 발행)를 사용한다. Drag 중에는 Temporary Preview Order만 바뀌고 Repository는 Drop에서 한 번만 쓰이며, Cancel은 Committed Order 복귀 / 무기록, 저장 실패는 이전 순서 복귀 + `순서를 저장하지 못했어요.` Alert다. 같은 Clip 집합의 `update`는 Clip Row를 삭제 / 재생성하지 않음을 SwiftData Test로 증명했고, Reorder 결과는 Editor 재진입 / Process Relaunch / Container 재오픈 후 유지된다(Unit + UI Test). Delete / Undo / Add Clip / Playback은 여전히 시작하지 않았다.

- **Logical Clip Delete + Editor Session Undo / Redo — 구현 2026-09-16 (Phase 5 STEP 10 revised per ADR-038, Physical Review Pending):** 선택 Clip의 명시적 Delete(Dock Trailing `trash`, 확인 없음) → 즉시 Active Timeline에서 제거 + Total 감소 + 결정적 Selection Fallback + Durable Pending Deletion Autosave. Undo / Redo는 Navigation Bar 우상단 상시 Control(`실행 취소` / `다시 실행`)의 시간순 LIFO Session History로 Reorder와 Delete를 되돌리고 다시 적용하며(각각 한 번 Autosave + Read-back, 새 편집은 Redo 폐기, 실패 시 State / Stack 불변), 이후 모든 Editor 편집이 같은 모델을 쓴다. Delete Undo / Redo는 같은 Clip UUID / Media / Metadata를 오가며 Duplicate를 만들지 않는다. Domain은 Active(`clips`) / Durable(`deletedClips`, `ClipDeletionRecord`)을 분리하고 `ProjectRepository.update`는 빠진 Clip을 암묵적으로 삭제하지 않으며(`missingDurableClip` 거부) 물리적 Metadata 제거는 명시적 `finalizeDeletedClip`만 가능하다(호출하지 않음). SwiftData Additive Optional Field 4개, Lightweight Migration 검증. Delete-only Snackbar / "가장 최근 삭제 한 건" / Undo Window Timer는 ADR-038로 폐기되었고 Undo Window Gate는 더 이상 존재하지 않는다. **Final Physical Cleanup(Session 종료 후 Pending Deletion의 ADR-021 안전 조건 기반 정리)은 STEP 12A(ADR-039)로 구현되었다.**

- **Deferred Physical Cleanup of Known Pending Clips — 구현 2026-09-16 (Phase 5 STEP 12A, ADR-039, Physical Review Pending):** `ProjectMediaCleanupCoordinator`가 `Project.deletedClips`만 대상으로 Editor Route 제거(Back, 비동기 — Navigation 무대기)와 App 시작(모든 Durable Project) 두 경계에서 Reconcile한다. Live Editor Session 동안 그 Project의 Pending Clip은 절대 정리하지 않으며(Undo / Redo / Redo Invalidation / Reorder / Delete / Add 어느 것도 Cleanup을 촉발하지 않음), 순서는 Canonical Path 완전 일치 → Thumbnail Consumer Idle(Bounded 3초, Timeout은 Defer) → File 삭제 → 부재 검증 → `finalizeDeletedClip`(`updatedAt` 불변)이다. Pending + File 없음은 Crash Recovery로 Finalize, Active + File 없음은 절대 미접촉, Clip별 실패 격리 / Idempotent Retry, 사용자 Error 없음. Cleanup ↔ Composition / Replacement ↔ Editor Project Load는 `ProjectLifecycleOperationGate`로 직렬화되어 Editor가 중간 Snapshot을 읽어 Finalize된 Clip을 되살릴 수 없다. **STEP 12B(Row 없는 Media / Project Directory / 버려진 ProjectWorkspace Sweep, ADR-020 Confirmed Orphan Contract)는 12A 실기기 검증 뒤 별도 Slice로 남는다.**

- **Add Clips to Current Project + Undo / Redo — 구현 2026-09-16 (Phase 5 STEP 11, Physical Review Pending):** Editor Leading `+`가 Production Action이 되어 Editor 전용 PhotosPicker Session → 기존 Phase-5-ready Validator / Admission / `ProjectMediaStore` → `ProjectClipAppendCoordinator`(Validate ALL → Materialize ALL, 실패 시 이 Operation 파일만 제거) → 현재 Project 끝에 Picker 순서 Append → 1회 Autosave + Read-back → 하나의 `.add` History Entry(첫 새 Clip 선택). Cancel / Non-ready / 실패는 All-or-nothing. Undo Add는 새 Clip을 Durable Pending(Inactive)으로 유지하고 Media를 보존하며 Redo는 같은 Identity / 파일을 되살린다; Undo 뒤 새 편집 / Session 종료로 Redo가 사라진 Clip은 STEP 12 Cleanup 대상으로 남는다. Camera 재진입 / Project 대체 / Phase-6 준비 없음.

- **Startup Orphan Media + Workspace Recovery — 구현 2026-09-16 (Phase 5 STEP 12B, ADR-039 Implementation Note, Physical Review Pending):** `ProjectStartupRecoveryCoordinator`가 App 시작 Maintenance(Workspace Sweep → 12A `reconcileAll` → Orphan Recovery, 하나의 Task, Camera 무대기)에서만 Row 없는 Canonical `Projects/<P>/` Directory 전체(삭제 직전 Row 부재 재확인), 존재하는 Project의 `Media/` 직속 Canonical `<UUID>.mov` 중 Active + Pending 어느 Durable Clip에도 ID / Path로 참조되지 않는 파일, `liveWorkspaceIDs`에 없는 Canonical `ProjectWorkspace/<op>/`를 회수한다. `ProjectMediaLayout`이 인정하지 않는 모든 Object(비 UUID 이름, 다른 확장자 / 철자, 미래 Subdirectory, Sidecar, Symlink)는 보존 + Log; CaptureStaging / tmp / Photos는 열거조차 하지 않는다. Metadata 무변경, Clip / Directory별 실패 격리, Idempotent, Live Editor Session Project Skip. **다음 Phase-5 Slice: Unavailable Media / Replace(ADR-026) — 12B는 Unavailable UI를 다루지 않는다.** — 2026-10-06: OD-12 최소 빈 Store 보호 구현(Row 0개 + Canonical Project Directory ≥ 1이면 Directory · 참조 없는 Media 제거 생략, Row 읽기 실패 = 모름, Workspace Sweep 불변; Store Identity · 부분 손실 보호 아님); D7a 미해결 후보는 Process 수명 동안 보존되고 종료 뒤 기존 Cleanup이 회수할 수 있다(Journal · Marker 없음).

- **Unavailable Clip + User-driven Replace — 구현 2026-09-16 (Phase 5 STEP 13, ADR-040, Physical Review Pending):** Project-owned Committed 파일이 없는 Active Clip을 Editor가 매 Load / Active-set 변경마다 파생(`ClipAvailabilityChecking`, 영속 Flag 없음)해 같은 위치 / Total / 선택 / Reorder / History를 유지한 채 `video.slash` Cell + Preview Shell(`클립을 사용할 수 없어요` / `파일을 찾을 수 없어요.` / `클립 교체`)로 보인다. Replace는 System PhotosPicker 1개 Video → 기존 Add Acquisition Stack → `VlogProject.replaceClip`(새 Identity가 같은 Slot, 원 Clip은 Durable Pending) → `.replace` History Entry 1개이며 Undo / Redo · 12A / 12B Media Lifetime · 실패 Atomicity를 기존 경로로 완결한다. Corrupt / Unreadable 기존 파일, Playback, Representative Thumbnail Wiring, Camera Content-slot 승격은 시작하지 않았다.

- **Representative Project Thumbnail Infrastructure + Projects-surface Presentation — 구현 2026-09-17 (Phase 5 STEP 14 re-scoped, ADR-034 §7 / ADR-041, Physical Review Pending):** `ProjectRepresentativeModel`이 저장 Project의 Representative(현재 논리 순서의 첫 Available Active Clip; Pending / Unavailable 제외; 없으면 Placeholder)를 STEP 8 Thumbnail Service + STEP 13 Availability로 파생하고 Identity 기반 Stale-result 차단으로 발행하며, Projects 화면의 80pt Visual이 이를 표시한다(DESIGN §11 Contract 이행). Camera 좌하단 Slot은 ADR-041에 따라 Direct-capture 피드백(Phase 4 그대로)으로 남고 Project Representative / Editor 바로가기가 되지 않는다. Camera Recording은 Project Representative를 바꾸지 않는다(ADR-033). Latest Capture Review / Gallery, Playback / Trim / Framing / Export는 시작하지 않았다.

ADR-030에 따라 Ordered Thumbnail Strip의 Single Tap은 선택, Long Press + Drag는 Reorder이며 Move Earlier / Move Later 같은 Non-drag Accessibility 대안을 제공한다.

Camera의 Compact Project-content Access를 실제 Thumbnail / Clip Review와 연결하고 같은 Persisted Project의 Editor Shell을 구성하며 큰 Preview 영역의 실제 Playback은 기존 Phase 7–8 경계를 따른다.

이 Phase는 Healthy Clip의 Availability와 현재 Effective Edit State를 이후 Shared Individual Clip Preview Flow에 전달할 수 있게 연결하지만 Phase 7의 Trim / Framing UI나 Phase 8의 Full Vlog Preview를 선행 구현하지 않는다.

## Included

- Clip List
- Thumbnail
- Duration
- Clip Selection
- Reorder
- Delete
- Undo
- Project Total Duration
- Add More Clip(PhotosPicker Append, ADR-037)
- Project Autosave
- Logical Deletion과 Deferred Physical Cleanup
- Editor Session Undo / Redo History(ADR-038)와 Process Termination Reconciliation
- Thumbnail Late Result Validity
- Representative Thumbnail Source Re-evaluation
- Unavailable Clip Representation과 User-controlled Replace
- Individual Clip Preview의 Availability와 Effective Edit State 연결 계약

## Explicitly Excluded

- Import
- Trim
- Full Vlog Preview
- Export
- Split
- Duplicate
- Multi-track Timeline

## Decision Gate Before Implementation

아래 Structural UX Pending은 ADR-034로 사용자 승인 해결되었다(정확한 Localization Copy / Visual Tuning만 Polish로 남김; Undo Presentation은 ADR-038로 갱신).

- ADR-030 Ordered Thumbnail Strip의 세부 Layout — Resolved by ADR-034: Horizontal Ordered Strip, Clip당 한 항목, Thumbnail Primary + Compact Duration Label.
- 승인된 Single Tap Selection, Long Press + Drag Reorder와 Non-drag Accessibility 대안의 상세 표현 — Resolved by ADR-034: Single Tap 선택 + Color-only 아닌 Selected State, Long Press + Drag Reorder, Move Earlier / Move Later.
- Clip Delete Action의 Control Placement — Resolved by ADR-034: 선택 Clip의 명시적 Action.
- Snackbar / Toast 등 Undo를 표시할 UI Surface와 Presentation 구조 — Resolved by ADR-034(Transient Bottom Snackbar), **Superseded by ADR-038: Navigation Bar 우상단 상시 Undo / Redo Session History**.
- Project Duration과 Add Clip Action의 배치 — Resolved by ADR-034: Project Total Duration은 Clip 조직 영역 근처의 조용한 보조 정보, `Add Clips`는 명시적 Project-level Action.
- Add Clip의 Acquisition Source — Resolved by ADR-037: Editor `+`는 System PhotosPicker를 열어 Phase-5-ready Media를 현재 Project에 Append하며 Camera에 다시 진입하지 않는다.
- Unavailable Clip의 사용자-visible Representation과 Replace / Delete Action 접근 구조 — Resolved by ADR-034: 논리적 위치 유지 Placeholder + Color-only 아닌 Unavailable State + 명시적 Replace / Delete. 정확한 Presentation / Copy는 ADR-040 / DESIGN 19절 STEP 13.

또한 ADR-034는 다음을 확정한다.

- Camera `Projects`는 전용 Pushed `프로젝트` 화면으로 이동한다(Presentation은 ADR-035가 ADR-034의 Bottom Sheet를 대체; `Camera → 프로젝트 → ProjectEditor`, 표준 Back). 화면 Content는 ADR-036에 따라 항상 두 개의 중앙 Action — Primary `Start New Project`(`새 프로젝트 시작`), Secondary `Load Existing Project`(`기존 프로젝트 불러오기`, 저장 Project 있을 때만 Enabled, ProjectEditor 직접 열기) — 이며 Recent List / Card / Metadata를 두지 않고, 저장 Project가 있을 때 `Start New Project`는 `Creating a new project will replace your last saved project.` 의미의 Cancel / Create New Project 확인을 Projects 화면 위 Native Alert로 표시한다.
- Camera Bottom-left Content Slot은 저장 Project 유무와 무관하게 Phase 4 Session-only Direct-capture 피드백에 남고(ADR-041이 ADR-034 §6의 Editor 진입 승격을 폐기), Project 접근은 Upper-trailing `Projects`, Project Representative Thumbnail은 Projects 화면 Visual이 표시한다. Latest Capture Review / Gallery는 별도 Gate다. 이 Control을 위해 Camera Staging Media를 보관하지 않는다.
- Large Preview는 Phase 5에서 Surface / Shell만 만들고 실제 Effective-result Playback은 Phase 8 소유다. Raw Media를 Shortcut으로 재생하지 않는다.

### Select-Clips Media Boundary — ADR-034

Phase 5 `Select Clips`(= `Start New Project`)는 Phase-5-ready media만 Bootstrap한다. Phase 5는 Project Bootstrap에 필요한 최소 System Selection Boundary 호출, 기본 Media 속성 검사, Usable 여부 Validation, Usable Media의 App-managed Materialize / Copy(ADR-020), Clip Metadata 생성, 단일 저장 Project 구성과 Safe Atomic Replacement를 소유한다. Long-source Segment Selection, 임의 Trim / Re-trim, HDR / Dolby Vision → SDR, 4K → 1080p-class Normalization, Frame-rate Normalization, Crop / Framing과 완전한 Import 편집 UI는 Phase 6 / 7 소유로 유지한다. (**ADR-042, 2026-09-17:** Long-source Segment Selection과 원본 범위 Re-trim은 이후 제외되었으며 5초 초과 Source의 `.tooLong` 거부가 최종 동작이다; 나머지 Phase 6 / 7 소유 항목은 유지.) Non-ready Media는 조용히 자르거나 Transcode / Crop하거나 잘못된 Clip Metadata를 만들거나 Import 성공으로 처리하지 않으며 부분 Commit 없이 Typed `requires import preparation` 결과로 표현한다. 이 경계는 F-MVP-018~F-MVP-022를 Phase 5-complete로 재정의하지 않는다.

Presentation은 ADR-038에 따라 Delete 즉시 UI 제거, 시간순 Session Undo / Redo, Process 종료 후 History 미유지와 동일 Clip Identity / Media 복원을 유지한다("가장 최근 삭제 한 건" 제한은 폐기).

### Project Materialization Storage Technical Gate — Resolved 2026-09-15

> 2026-10-06: 아래 Phase 5 Admission(100 MiB Reserve, 크기를 읽지 못한 File 처리)은 ADR-050 050-C C0 / C0a로 개정이 Accepted되었다(Transfer Volume에서 C0, Copy Fallback 때 Mellow Root Volume에서 C0a; Source Logical Byte + 256 MiB Import Reserve, 크기 · 용량 불명 = Fail-closed) — 미구현이며(2026-10-06: C0 / C0a는 아래 갱신대로 구현) 현재 코드는 아래 계약을 그대로 쓴다. Commit 직전 최종 Guard의 퇴역 시점은 명시되지 않았다. (2026-10-06 갱신: C0 / C0a는 구현되어 현재 Phase 5 선택 흐름(Select Clips · Editor Add · Replace)에 연결되었다(2026-10-06): `ReceivedVideoFile.receive`가 Transfer 복사 직전 실제 Logical 크기로 Transfer Directory Volume의 `Source + 256 MiB Import Reserve`를 검사하고(`ImportTransferCopyGate`; 크기 · 용량 불명 · 잘못된 입력 · Overflow는 거부, 같으면 통과; Provider 파일은 계산 · 변경하지 않음), `ProjectMediaStore.adopt`는 Rename이 실패해 Copy로 넘어갈 때만 쓰기 전에 Mellow Root Volume을 한 번 읽어 같은 요구량을 검사한다(Rename 성공 시 용량을 읽지 않음, 두 Volume을 한 읽기에 청구하지 않음). 거부는 세 흐름 모두 R4 §4 확인 문구(`저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`)를 쓰고 취소는 따로 남는다. Phase 5 Commit 직전 최종 Guard(100 MiB, 추가 0)와 그 기존 문구는 바꾸지 않았고 퇴역 시점은 미결이다. 내부 정규화 Coordinator · Retry Controller는 여전히 연결되지 않았다. iPhone 12 실제 Picker Transfer · Adopt 검증은 남아 있다.)

ADR-024의 `Required Free Space = Estimated Peak Additional Storage + Safety Reserve` 계약을 Phase-5-ready Select-Clips Bootstrap에 대해 다음과 같이 확정한다(사용자 승인).

- **Safety Reserve: 100 MiB(104,857,600 bytes)** — `ProjectCompositionPolicy.materializationSafetyReserveBytes`. Phase-5 Project Bootstrap Materialization 전용이며 Phase 4 Recording Reserve(200 MiB), Phase 6 Import Reserve, Phase 9 Export Reserve나 App 전역 Threshold가 아니다. 다른 Operation에 조용히 재사용하지 않는다.
- **실제 Lifecycle:**
  1. **Provider / System 임시 표현** — System Photos Picker가 `ReceivedTransferredFile.file`로 넘기는 파일. System이 소유하며 그 Allocation은 Mellow가 통제하거나 보장하지 않고 Estimate에 포함하지 않는다. 이 URL은 Importing Closure 동안만 유효하므로 검사와 복사는 Closure 안에서 끝낸다.
  2. **Pre-copy 검사(Primary Media Preflight)** — 첫 Mellow 소유 Full-size 복사 직전, 파일마다 순차적으로 `incoming file byte size(실제 stat) + 100 MiB`를 대상 Volume의 **현재** Usable Capacity와 비교한다(`ReceivedVideoFile.admit`). 다중 선택은 파일 N마다 다시 Capacity를 조회하므로 앞서 복사된 파일은 자연히 반영되고 이중 계산되지 않는다. 선택 총량을 미리 알 필요가 없으며 선택 개수 상한을 두지 않는다. 거부되면 그 파일을 복사하지 않고 전체 Composition을 거부하며 같은 Operation의 앞선 Disposable 복사본을 정리한다(All-or-nothing). Gate가 공급되지 않은 상태는 통과가 아니라 거부다.
  3. **Mellow Transfer / Workspace Media** — 통과한 파일만 `tmp/ProjectMediaTransfer`로 복사한 뒤 같은 Volume Rename으로 `Application Support/Mellow/ProjectWorkspace/<op>/`에 Adopt한다.
  4. **Committed Project Media** — Workspace → `Projects/<pid>/Media/<cid>.mov`는 같은 Volume Atomic Rename이며 Full-size 중복 복사가 없다. 따라서 Metadata Commit 직전의 최종 Guard는 추가 Peak Allocation 0 + Reserve만 검사하는 보조 Guard이며 유일한 Materialization Preflight가 아니다.
  5. **Runtime 보호** — Preflight 통과는 Runtime Disk Full을 보장하지 않는다. 복사 / Adopt / Materialize / Persist의 Write 실패는 기존 ADR-020 처리(B 미보고, A 보존, 부분 임시 파일 정리, Photos 원본 미접촉)를 유지한다.
- Phase 5에는 Transcode / Normalization / HDR→SDR / Resize / Intermediate Render / Export Artifact가 없으므로 임의 Overlap Multiplier(2× / 3×)를 두지 않는다. Phase 6 Import는 별도 Estimate / Overlap 정책을 소유한다.
- Capacity 조회 실패(Usable 0)는 자동 통과가 아니라 Insufficient로 처리한다.

Localization Copy만 Tuning / Polish로 남으며(Undo Window Duration은 ADR-038로 불필요) 위 Structural UX Gate는 ADR-034 / ADR-038로 해결되어 해당 UI 구현을 시작할 수 있다.

Replacement Metadata Migration을 구현하기 전에 다음을 사용자 승인으로 해결한다. — **Resolved by ADR-040 (2026-09-16):** 새 Clip Identity(Model B) / Trim Reset / Framing Reset(nil) / Transform 없음 / 새 Identity로 Thumbnail 정상 생성 / Phase 5에는 알릴 Reset이 없음.

- Replacement가 Same Clip Identity를 유지할지 또는 새 Clip Identity와 Slot Reference를 사용할지
- Trim Preserve 또는 Reset
- Framing Preserve 또는 Reset
- Transform Preserve 또는 Reset
- Thumbnail Regeneration
- Metadata Reset을 사용자에게 알리는 방식

이 Gate는 ADR-026의 Replace 가능 여부, 기존 Timeline Position 보존, Failure 시 Placeholder 보존과 Unrelated Reorder 비복원을 다시 Open으로 만들지 않는다.

## Implementation Tasks

1. `ThumbnailService`를 구현한다.
2. Thumbnail을 Cache Data로 관리한다.
3. Project 화면에서 Clip을 Thumbnail 중심으로 표시한다.
4. Clip Duration을 표시한다.
5. Clip Reorder Interaction을 구현한다. — 구현 2026-09-16 (STEP 9, Physical Review Pending)
6. Reorder 결과를 Persistence에 저장한다. — 구현 2026-09-16 (STEP 9, Autosave + Read-back 검증, Physical Review Pending)
7. Clip Delete를 Logical Deletion으로 적용하여 UI에서 즉시 제거한다. — 구현 2026-09-16 (STEP 10, Physical Review Pending)
8. Pending Deletion을 영속적으로 추적하고 Undo에 필요한 기존 Clip Identity, Media, Metadata, Original Index와 Stable Neighbor Anchor를 보존한다. — 구현 2026-09-16 (STEP 10)
9. Editor Session Undo / Redo History(ADR-038, 시간순 LIFO, Reorder + Delete)를 제공한다. — 구현 2026-09-16 (STEP 10 revised; "가장 최근 Delete 한 건" 모델 폐기)
10. Session History가 끝난 Pending Deletion의 Physical Media Cleanup은 Undo / Recovery / Active Usage / Late Commit 차단과 Safe Classification 조건을 모두 충족할 때까지 지연한다. — 구현 2026-09-16 (STEP 12A, ADR-039: Live Editor Session 동안 금지, Editor 종료 / App 시작 경계에서 File-first Reconcile, Timer 없음; Orphan / Workspace Sweep은 STEP 12B)
11. App Process 종료 후에는 Undo Opportunity를 복원하지 않고 Pending Deletion을 Logical Deletion 확정 상태로 Reconciliation한다. — 구현 2026-09-16 (STEP 10: 재실행 시 Undo 미제공, Clip 재표시 없음, 파괴 없음)
12. Project Total Duration을 계산하여 표시한다.
13. Add Clip Action(Editor Timeline Leading `+`)에서 System PhotosPicker를 열고 Phase-5-ready Media를 현재 Project 끝에 Picker 선택 순서로 안전하게 Append한다(ADR-037): 선택 항목 전부 Validate → Storage Admission → Materialize → Append → Persist → Read-back Verify, All-or-nothing, 대체 Project 생성 없음, Camera 재진입 없음, Non-ready Media는 기존 `requires import preparation` 처리. — 구현 2026-09-16 (STEP 11, Physical Review Pending; Production `+` 노출, History `.add` 통합)
14. Healthy Clip의 Individual Preview 요청이 대상 Clip Identity, Availability와 현재 Effective Edit State를 Shared Composition Flow에 전달할 수 있게 하되 Raw Asset Preview를 기본 경로로 만들거나 아직 존재하지 않는 Trim / Framing UI를 선행 구현하지 않는다.
15. Undo는 기존 Clip Identity와 Media를 재사용하고 이전 Stable Anchor 뒤, 이전 Anchor가 없으면 다음 Anchor 앞, 둘 다 없으면 Clamp된 Original Index로 복원한다.
16. Undo가 현재 다른 Clip의 상대 순서나 Unrelated Reorder를 되돌리지 않도록 한다.
17. Media Usage 추적과 Physical Delete를 조정하여 사용 확인 이후 실제 삭제 사이에도 안전 조건이 유지되도록 한다. — 구현 2026-09-16 (STEP 12A: `ClipThumbnailService.awaitIdle` Consumer Gate + `ProjectLifecycleOperationGate` 직렬화; 이후 Playback / Export Consumer는 같은 Contract에 참여)
18. Thumbnail Generation의 Source Usage를 추적하고 Late Result 적용 직전에 Project / Clip Validity, Clip Usability, Media Identity, current Representative Source Identity와 applicable Edit State를 확인하여 Stale Result를 폐기한다.
19. 참조 Media가 Missing, Unreadable, Corrupt, Validation 실패 또는 Expected Reference와 불일치하는 Clip을 기존 Timeline Position의 Unavailable 상태로 유지하며 자동 삭제하거나 숨기거나 자동 대체하지 않는다. — 구현 2026-09-16 (STEP 13, ADR-040: Phase 5 범위는 Committed 파일 Missing / 해석 불가; Corrupt / Unreadable 기존 파일은 Decode Phase)
20. Unavailable Clip의 Replace Action이 Direct Recording 또는 Photos Import의 기존 Media Acquisition과 Transactional Media Commit을 사용하고 Photos 원본을 변경하지 않으며 성공 전 Placeholder를 유지하고 실패, 취소 또는 Interruption이 다른 Clip과 Project를 손상시키지 않게 한다. — 구현 2026-09-16 (STEP 13: System PhotosPicker 1개 Video, ADR-037 Acquisition Stack 재사용)
21. Successful Replacement가 기존 Logical Slot을 복구하고 Unrelated Reorder를 되돌리지 않게 한다. — 구현 2026-09-16 (STEP 13: `VlogProject.replaceClip`)
22. Unavailable Clip의 Delete에 ADR-021의 Logical Delete, Undo, Active Usage와 Physical Cleanup 계약을 적용한다. — 구현 2026-09-16 (STEP 13: 기존 Dock Delete / History / 12A 경로 그대로)
23. Clip 표시, Reorder / Delete / Undo와 Add Clip Controls에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
24. Clip Reorder, Delete, Undo Restore, successful Replace, Availability Change와 Representative Media Identity Change 뒤에는 current logical Clip Order에서 Representative Source를 다시 평가하며 current Source가 없으면 Placeholder를 사용한다. — 구현 2026-09-17 (STEP 14: Navigation / Scene 경계 Refresh)
25. Replacement가 완료되기 전 또는 실패한 경우에는 ADR-026의 existing Unavailable Placeholder와 current Representative Source 상태를 유지하고 successful Replacement 뒤에만 Representative Source를 다시 평가한다. — 구현 2026-09-17 (STEP 14)
26. Representative Source가 Delete 또는 Unavailable Transition으로 바뀌면 old cached Thumbnail을 current Representative로 계속 신뢰하지 않고 다음 Healthy / Usable Clip 또는 Placeholder를 사용하게 한다. — 구현 2026-09-17 (STEP 14: Request-identity 검증)

Undo Window Duration은 ADR-038로 불필요해졌으며 특정 Lease / Counter / Coordinator Type을 이 Phase의 선행 결정으로 강제하지 않는다.

아직 구현하지 않은 Preview / Export Consumer는 Test Double로 기본 Usage / Release 계약을 검증하고 실제 Production Service 검증은 Phase 8 / 9에서 수행한다.

## Unit Tests

- Reorder
- Delete
- Undo
- Pending Deletion Cleanup
- 연속 Delete에서 Undo가 시간 역순으로 되돌리고 Redo가 다시 적용하는지 확인(ADR-038)
- Undo의 Clip Identity / Media 재사용과 Duplicate Clip 방지
- Reorder 이후 이전 Anchor 우선, 다음 Anchor 대체 및 Original Index Clamp
- 양쪽 Anchor가 재정렬되거나 사라진 경우의 결정적 복원과 다른 Clip 상대 순서 보존
- Undo Eligibility / Recovery / Active Usage별 Physical Delete 차단
- Project Total Duration
- Autosave
- Healthy Clip Individual Preview 요청의 Availability와 Effective Edit State 전달
- Representative Source Selection의 current logical Clip Order와 Unavailable Clip Skip
- Reorder, Delete, Undo Restore, successful Replace와 Availability Change 후 Representative Source Re-evaluation
- Representative Source Delete 또는 All-unavailable Transition의 Placeholder Fallback
- Replace Failure의 current Representative State Preservation
- Unavailable Clip이 기존 Position에 남고 Healthy Clip의 Reorder와 Editing을 막지 않는지 확인
- Replacement Failure가 Placeholder, Project와 다른 Clip을 보존하는지 확인
- Successful Replacement가 Unrelated Reorder 없이 Original Logical Slot을 복구하는지 확인

## Integration Tests

- Session History 종료 후에도 Active Consumer가 참조하는 Media는 보존되고 Release 이후 안전하게 Cleanup되는지 확인
- Pending Deletion 중 Process Termination 후 Relaunch에서 Undo와 Clip이 자동 복원되지 않는지 확인
- 동일 Deletion / Cleanup의 반복 Reconciliation과 이미 정리된 Artifact 처리
- Undo와 Cleanup 경합에서 Physical Delete 이후 Undo 성공이 발생하지 않는지 확인
- Thumbnail 작업 중 Clip / Project 삭제, Representative Source 변경, Media Identity 또는 applicable Edit State 변경 후 Late Result 폐기
- Project Delete의 영속적인 Invalid Target과 Metadata 정리 / Deferred Cleanup 순서

## UI Tests

- Multiple Mock Clips
- Reorder
- Delete + Undo
- 연속 Delete 이후 마지막 Clip에만 사용자-visible Undo 제공
- Delete 후 다른 Clip Reorder와 Undo를 함께 수행해 복원 위치 확인
- Pending Deletion 중 종료 후 Relaunch에서 삭제된 Clip이 다시 표시되지 않는지 확인
- Add Clip `+` → PhotosPicker → Phase-5-ready Append(현재 Project 유지, Cancel 시 무변경, Non-ready 시 무변경)
- Unavailable Clip Representation과 Replace / Delete 접근
- Replacement Failure 후 Placeholder 유지

## Physical Device Test

- 실제 촬영 Clip 10개 이상에서 스크롤 및 Reorder
- Thumbnail 생성 성능
- Delete + Undo 안정성
- 연속 Delete, Reorder 후 Undo 및 Pending Deletion 중 강제 종료 / Relaunch
- Unavailable Clip이 있는 Project에서 Healthy Clip Reorder / Editing과 Replace / Delete

## UI Accessibility Verification

Clip 표시, Reorder / Delete / Undo와 Add Clip Controls에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- 여러 Clip의 순서를 변경할 수 있다.
- 삭제 후 Undo가 정상 동작한다.
- Undo는 같은 Clip Identity와 Media를 복원하며 현재 다른 Clip의 Reorder를 보존한다.
- Undo / Redo는 Editor Session의 시간순 편집 History를 따르며 새 편집은 Redo를 폐기한다(ADR-038).
- Process Termination 이후 Undo Opportunity를 복원하거나 삭제된 Clip을 다시 표시하지 않는다.
- Undo Opportunity 종료만으로 Local Media를 삭제하지 않으며 Physical Delete 안전 조건이 모두 충족된 이후 정리한다.
- Active Usage가 있는 Media는 Release 전까지 유지되고 Stale Thumbnail Result는 삭제된 Clip이나 Project를 되살리지 않는다.
- Representative Thumbnail은 current logical Clip Order의 첫 번째 Healthy / Usable Clip을 Source로 사용하고 Reorder, Delete, Undo Restore, successful Replace와 Availability Change 뒤에 다시 평가한다.
- Unavailable Clip은 Timeline Position을 유지하면서 Representative Source Selection에서만 건너뛰며 usable Source가 없으면 Placeholder를 사용한다.
- Replace Failure는 existing Unavailable Placeholder와 current Representative Source 상태를 유지하고 Stale Thumbnail Result는 새 current Representative를 덮어쓰지 않는다.
- Project Duration이 정확하다.
- UI가 전문 Video Timeline처럼 복잡하지 않다.
- Healthy Clip의 Individual Preview 요청은 대상 Clip의 Availability와 현재 Effective Edit State를 전달하며 다른 Clip의 Unavailable 상태 때문에 차단되지 않는다.
- Unavailable Clip은 기존 Timeline Position에 사용자-visible 상태로 남고 자동 Delete, 자동 대체 또는 Silent Removal이 발생하지 않는다.
- Healthy Clip은 Unavailable Clip이 있어도 계속 사용할 수 있다.
- Replace Failure는 기존 Placeholder, Project와 다른 Clip을 유지하고 Successful Replacement는 Unrelated Reorder 없이 Original Logical Slot을 복구한다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

촬영한 Clip만으로 Project 구조를 안정적으로 관리할 수 있어야 한다.

Logical Deletion, Session Undo / Redo History, 결정적 복원, Unavailable Clip Replacement와 Deferred Cleanup의 Unit / Integration / UI Test 및 iPhone 12 검증이 완료되어야 한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 6 — Photos Video Import

**Status:** Not Started — Documentation Replanning 완료 2026-09-17 (ADR-042, Level 3 Product / UX Change). Production 구현은 시작하지 않았다. — **구현 상태(2026-10-02): In Progress** — 위 문장은 작성 시점의 상태다. 구성요소 구현(`efbcff9` · `5416111` · `c570d5b` · `bfc4451` · `75c2cb9` · `da1f337`); 사용자 Import 흐름(Select Clips / Editor Add / Replace) 통합은 미구현이며 Phase 6은 완료되지 않았다. (2026-10-06 갱신: 사용자 Import 흐름은 Select Clips `f61e66b`와 Editor Add / Replace `a38817d`로 통합 구현되었고 소유자 수동 iPhone 12 관찰 일부가 PASS했다(비공개 기기 증거 기록); Phase 6은 여전히 In Progress · Needs Device Test이며 어떤 Gate도 닫히지 않았다.) (2026-11-23 갱신: 아래 계층별 상태표의 오래된 문구를 날짜 표기로 바로잡고 "Exit 항목 대조 — 2026-11-23"을 추가했다; 새 기기 실행은 없으며 Phase 6은 그대로 In Progress · Needs Device Test다.) (2026-12-14 갱신: HDR 출력 Metadata 수정과 Ordered PhotosPicker 선택의 iPhone 12 기기 증거, Rollback-to-Workspace 항목별 대조, 남은 기기 시나리오 조사를 아래 "기기 증거 갱신 — 2026-12-14" 이하에 추가했다; 남은 Exit 항목은 그대로이며 Phase 6은 In Progress · Needs Device Test다.) (2026-12-14 갱신 2: 기기 시나리오 G1–G4a 결과, Rollback 공백 Test, 공유 C0 Admission Slot 재현, 전송 단계 Overlay 제안, 수동 VoiceOver 기기 확인 Deferred를 아래 "기기 시나리오 실행 G1–G4a — 2026-12-14"에 추가했다; Phase 6은 In Progress · Needs Device Test다.) (2026-12-14 갱신 3: ADR-050 "실제 Source"의 저조도 Noise를 실제 저조도 Camera File의 Simulator 실행으로 충족 처리했다(소유자 승인); iPhone 12 기기 확인은 아래 "저조도 Source — 2026-12-14"에 따로 기록하며 Phase 6은 In Progress · Needs Device Test다.) (2026-12-21 갱신: 2026-12-20 iPhone 12 · iPhone 14 Pro 기기 증거와 통합 Suite 결과를 아래 "증거 대조 — 2026-12-21"에 항목별로 대조했다; 새 기기 실행은 없으며 Phase 6은 In Progress · Needs Device Test다.)

### ADR-042 Replanning — 2026-09-17

ADR-042에 따라 Photos Video는 **전체 Source Duration이 `1.0s <= duration <= 5.0s`(양 끝 포함)일 때만** 받아들인다. 1.0초 미만 또는 5.0초를 초과하는 Photos Source는 Import하지 않으며 임의의 긴 Source에서 최대 5초 Segment를 선택하는 기능, Segment Selection UI, 원본 Source Reference 유지, 원본 전체 범위 Re-trim은 V1 / MVP에서 제공하지 않는다. (2026-12-21 대조: 5.0초 초과 거부와 Segment Selection 없음은 2026-12-18 ADR-058 Long Video Range Selection으로 대체되었다; 이 문단은 ADR-042 당시 기록이다 — 아래 "증거 대조 — 2026-12-21".)

Camera 정수 Preset은 Photos Import와 무관하며 전체 Source가 1.0–5.0초 안에 있으면 1.3초 / 2.7초 / 4.5초 / 5.0초 같은 비정수 Duration도 유효하다(정수 불필요). 정확히 1.0초와 5.0초는 허용, 0.4초 / 0.8초 같은 1.0초 미만은 거부, 5.0초 초과는 거부, 0 이하 / 읽을 수 없음은 Invalid Media다.

**Structural UX:** ADR-042 Revision 4(2026-09-17)로 Normalization-required Import의 자동 진입 / Blocking Preparation Sheet / 취소 / Runtime 실패 · Retry / Storage 부족 / Preflight Invalid Filtering / 통합 안내 우선순위 / Accepted Set 경계가 모두 확정되어 Phase 6 Structural UX Gate는 해결되었다. Technical Gate는 그대로 Pending이다.

**구현 상태 구분:** 5.0초 초과 거부는 Phase 5가 이미 세 경로에서 구현·검증했다. **1.0초 미만 거부는 아직 구현되지 않았다**(`Phase5ReadyMediaValidator`는 `0 < d`만 검사하고 `testShortClipsAreAcceptedWithoutCameraMinimum`이 0.4초를 Ready로 고정) — 이는 Phase 6 구현 요구사항이다. Per-item Filtering, Preparation Sheet, 취소, Retry, Storage Preflight Presentation, Invalid Media Filtering, 새 안내 Copy도 모두 아직 구현되지 않았으며 Swift / Test는 별도 승인된 구현 작업에서만 변경한다.

**구현 상태(2026-10-02):** 1.0초 미만 거부와 Per-item 판정은 Phase 6 `ImportPreflightClassifier`(`efbcff9`, 정확한 Rational `1.0 s ≤ duration ≤ 5.0 s`, 허용치 없음)와 `ImportSelectionPreflight`(`c570d5b`) 구성요소에 구현되었다. 이 구성요소들은 아직 Select Clips / Editor Add / Replace 흐름에 연결되지 않았으므로 현재 사용자 흐름은 여전히 `Phase5ReadyMediaValidator`를 사용하며 1.0초 미만 Source를 거부하지 않는다. Phase 6 계층별 상태는 다음과 같다.

| 계층 | 상태(2026-10-02) |
| --- | --- |
| Step 4A 순수 Contract · Raster Policy · Plan · Preflight 논리 | 구현 · 테스트(`75c2cb9`) |
| Step 4B Normalizer Engine · Cadence Scheduler · Output Validator · Cleanup 동작 | 구현 · 검증(`da1f337`; iPhone 12 테스트 기기 `MellowTests` 693/693 · Debug / Release 기기 Build 성공 · 독립 Review 승인) |
| 실제 `HDR-1` Full-aperture HDR 구조 검증과 소유자 시각 판정 | `HDR-1` · 현재 Step 4B 구현(`da1f337`) · iPhone 12 테스트 기기 · 승인된 내장 Full-aperture 경로에 한해 통과(일반 Dolby Vision 인증 아님) |
| Import Source Inspection · Selection Preflight 구성요소 | 구현(`5416111`, `c570d5b`, Phase 6 확장은 `75c2cb9` · `da1f337`) |
| Direct-camera H.264 SDR Enforcement(Task 29b) | 구현(`bfc4451`) |
| Select Clips / Editor Add / Replace 통합 | 2026-10-06: Select Clips Phase 6 경로 연결(ADR-050 050-D D7b 구현 항목; Simulator Test, Needs Device Test); 2026-10-06: Editor Add / Replace도 Phase 6 경로로 연결(D7b Editor 결정 1–3; Simulator Test, Needs Device Test); 2026-10-06: `a38817d` 소유자 수동 iPhone 12 관찰 — Editor Add와 저장 Project 대체 Select Clips 일부 PASS, Replace · Retry · Storage 거부 · 불확실한 Save · 강제 Route 제거 미검증(비공개 기기 증거 기록; Needs Device Test 유지) |
| Save 결과 처리 결정(ADR-050 050-D D8.5a) | P1–P6 · P8 Accepted(2026-10-02), Production 미구현; P7(동기 Editor 변경) 보류; 구현 Slice 순서는 정해지지 않음 — 2026-10-05: Select Clips 부분 연결(D8.5b — 단일 Save `replaceProject`, Gate 안 Prior 읽기 · 관측 · 분류, Projects "모름" 상태, Select Clips 한정 추가 안내 승인); Editor 결과 처리와 P7은 미구현; 기기 검증 남음(Simulator UI Test만 실행) — 2026-10-05: Editor 결과 처리와 P7 결정 · 연결(D8.5c — 모든 Editor 변경이 공유 Gate 안의 하나의 내부 Commit, Save 전 정지 · `priorConfirmed` · Reconciliation 잠금 안내, 진행 중 Back 잠금); Rollback · Retry · 일반 Late Result 정책 미결; 기기 검증 남음 |
| Save 뒤 Media 보존(ADR-050 050-D D8.0 보존 규칙) | Select Clips 생성 · 확인 실패, Editor Add / Replace Save 시도 실패, 두 Save `.replacingSaved`의 A Media 제거 조건 수리 · Test; 실패 안내 · Editor 다시 읽기(2026-10-02: D8.5a P2 · P3 · P6으로 결정됨, 미구현) · 결과 판정 연결 · Startup Cleanup 개정은 Pending — **2026-11-23 문서 대조:** 위 "Pending"은 작성 시점의 상태다 — 실패 안내와 결과 판정은 Select Clips(`56ebd68`, D8.5b)와 Editor(`8e06ece`, D8.5c)에 연결되었고 Phase 6 경로(`f61e66b` · `a38817d`)가 이를 쓴다; Startup Cleanup 개정은 OD-12 최소 빈 Store 보호(2026-10-06)로 결정 · 구현되었다. 기기 증거: Save 실패 무변경(배치 기록 §10 F6), Save 확인 불가 때 Media 보존(§11 F7). Store 식별 Marker와 부분 손실 보호는 미결로 남는다 |
| Lifecycle Gate 적용(ADR-039 §8 확장 / 050-D D6 · D8.4 직렬화 전제조건) | Home Project 삭제 · Editor Add / Replace의 Target 재확인 · Materialize · Commit을 공유 Gate로 직렬화 구현 · Test; Prior Snapshot 시점 · 결과 판정 연결 · Rollback · Retry · Late Result · 안내는 Pending — **2026-11-23 문서 대조:** 위 "Pending" 가운데 Prior Snapshot 시점 · 결과 판정 연결 · Rollback · Retry · 안내는 D8.5b / D8.5c / D7a / D7b로 결정되어 구현 · 연결되었다(`56ebd68` · `8e06ece` · `eb46613` · `d910c68` · `557a08d` · `f61e66b` · `a38817d`); Import 대상 Project의 삭제 · 대체 순서는 OD-7 Option A(2026-11-19, Simulator 증거)로 결정되었다. Import가 아닌 작업의 일반 Late Result 정책만 미결이다 |
| Save 결과 관측(ADR-050 050-D OD-10) | 구현 정책 Accepted · `observePersistedState(for:)` 구현 · Test(연결 없음); Lifecycle Gate 직렬화 · 분류기 / Coordinator 연결 · Integration은 Pending (2026-10-02 갱신: Gate 적용 범위는 위 행대로 구현, 관측 Helper의 Gate 안 연결은 Pending) — **2026-11-23 문서 대조:** "연결 없음"은 작성 시점의 상태다 — Gate 안 관측은 Select Clips(`56ebd68`)와 Editor(`8e06ece`)에 연결되었다 |
| Save Outcome 분류(ADR-050 050-D D8.0) | 분류 규칙 Accepted · 순수 `ProjectSaveOutcomeClassifier` 구현(연결 없음); 독립 Read(OD-10) · Lifecycle Gate · Rollback · 안내 · Integration은 Pending (2026-10-02 갱신: OD-10 구현 정책 Accepted · 관측 Helper 구현, 연결은 Pending) — **2026-11-23 문서 대조:** "연결 없음"은 작성 시점의 상태다 — 분류기는 Select Clips(`56ebd68`) · Editor(`8e06ece`)와 Phase 6 Coordinator(`d910c68`)에 연결되었다; 기기 증거는 §10 F6 · §11 F7이며 U2(미확정)는 Unit Test뿐이다 |
| `.replacingSaved` 단일 Save 대체(ADR-033 Revision 1 / OD-14) | Repository API `replaceProject(previousID:with:)` 구현 · Test(연결 없음); Coordinator 연결 · D8 결과 판정 · 안내는 Pending — **2026-11-23 문서 대조:** "연결 없음"은 작성 시점의 상태다 — 단일 Save `replaceProject`는 Select Clips 대체에 연결되었다(`56ebd68`, Phase 6 경로 `f61e66b`); 기기 증거는 저장 Project 대체 Select Clips(§15 SC, §19 SM)다 |
| Accepted Set Storage Estimate · Safety Reserve | Pending 유지(부분): 계산 정책 부분 승인(ADR-050 050-A / 050-B / 050-C 계산 정책, 2026-10-02) · 순수 `ImportStorageEstimator` 구현(Step 5B, 연결 없음); 검사 경계 연결 · Phase 5 Admission 변경 · Integration은 Pending — 2026-10-05: `S_audio` Inspector Fact(`audioPayload`)와 순수 Estimator 오디오 입력 대응 구현(연결 없음); `S_audio` 측정 범위는 OA-4 명확화(2026-10-05: 같은 Track의 저장 · 전달 Byte 중 큰 값, 하나라도 무효면 미측정)로 해결 · 구현 — 2026-10-05: Accepted Set 조합(`ImportStorageWorkSet`: 계획 기준 항목 입력, 남은 출력, 작업별 Metadata) 구현, 연결 없음 — 2026-10-06: 050-C 실행 경계(C0 / C0a / C1 / C2 / C3 / CR)와 부족 안내, Phase 5 Admission 개정 Accepted · 미구현; 내부 C1 / C2 / C3 / CR 경계 검사기(`ImportAttemptBoundaryChecker`) 구현 · 연결 없음 — 2026-10-06(연결 구현): C0 / C0a Transfer 복사 Admission이 Select Clips · Editor Add · Replace에 연결되었고(`50fc45f`), C1 / C2 / C3 / CR 경계가 `ImportRetryController` / `ImportAttemptCoordinator`를 통해 Select Clips(`f61e66b`)와 Editor Add / Replace(`a38817d`)에 연결되었다; 이 Production 경로에서는 Phase 5 Commit 직전 100 MiB 최종 Guard를 더 이상 쓰지 않으며 그 퇴역 시점은 미결이다(DECISIONS ADR-050 050-C 실행 경계 승인 · 구현 상태, D7b 구현 기록). 연결 구현은 완료되었지만 Integration Gate(Runtime Disk Full, 공간 확보 뒤 Retry, iPhone 12 Peak Additional Storage, System PhotosPicker Transfer 관측 등 DECISIONS ADR-050 필수 Integration Gate)와 Phase 6 기기 검증은 열려 있다; 2026-10-07 C1 / CR 부족 기기 확인은 Debug 용량 제어에 의한 모의 검사 결과이며 실제 Disk 부족 검증이 아니다(비공개 기기 증거 기록) — 2026-11-23: ADR-050 OC-6 Option 2 Accepted · 구현(C0 통과 뒤 Accepted Set 이전의 Transfer 복사 쓰기가 확인된 공간 부족으로 실패하면 R4 §4 문구와 `확인`으로 Operation 종료; Select Clips · Editor Add · Replace; Simulator Unit Test만, Needs Device Test); 실제 Runtime Disk Full · 공간 확보 뒤 Retry · Recovery 검증은 그대로 열려 있다 — 2026-11-23: ADR-050 050-E 좁은 회수 정책 Accepted · 구현(다음 실행에서 `tmp/ProjectMediaTransfer`의 버려진 Mellow 소유 Transfer File 회수; Simulator Test만, Needs Device Test) |
| Free-space API / Race 처리 | Pending 유지 — **2026-11-23 문서 대조:** 여전히 미결이다. 현재 코드는 `volumeAvailableCapacityForImportantUsage`를 읽지만 ADR-050 050-C는 이를 "용량 API의 선택이나 신선도 보장으로 승인된 것이 아니다"라고 적고 U의 신선도를 미증명으로 둔다; 검사와 쓰기 사이의 Race는 Runtime 쓰기 실패 처리(R4 §3, OC-6)로만 다뤄진다. 소유자 정책 결정이 필요하다(아래 Pending Technical Gate의 분리된 항목) — **2026-11-24: 소유자 결정으로 Resolved(ADR-050 050-C "Capacity Lookup 결정").** 여섯 경계 모두 기존 대상 Volume의 `volumeAvailableCapacityForImportantUsage`를 읽고, 매 조회 직전에 URL의 Cache된 값을 무효화한 뒤 같은 URL에서 읽으며, 읽을 수 없는 값은 계속 거부한다. Race는 따로 막지 않고 기존 Runtime 쓰기 실패 처리(R4 §3, OC-6 Option 2)로 다루며 검사는 공간을 예약하지 않는다. OS의 갱신 주기와 실제 Purgeable 공간 동작은 미검증이다. 실제 기기의 C0a, Runtime Disk Full, 공간 확보 뒤 Retry는 계속 열려 있다. |
| Blocking Preparation Progress UI · Aggregate Progress | Preparation / Progress UI 미구현(ADR-042 Revision 4로 UX 확정; 2026-10-06: Select Clips는 아래 갱신대로 구현, Editor는 미구현) · Aggregate Progress 계산은 Pending 유지(구현 세부 결정) — 2026-10-06: Aggregate Progress 계산 결정(ADR-050 050-D D7b 5항: 정규화 항목만 같은 가중치, 실제 정규화기 진행률) — 2026-10-06: Select Clips에 Preparation Sheet · 진행률 구현(Needs Device Test) — 2026-10-06: Editor Add / Replace에도 같은 Sheet · 진행률 구현(Needs Device Test) — 2026-10-06: 실기기 Sheet 자동 표시 · 자동 닫힘 · Ready 선택의 Sheet 미표시 · 조용한 취소는 소유자 수동 관찰로 PASS, 진행률 반응성 · Retry · Storage 안내는 미검증(비공개 기기 증거 기록) |
| 실제 사용자 흐름의 취소 / `다시 시도` Source-handle 조정 | Pending 유지 — 2026-10-05: 제한된 복구 계약(ADR-050 050-D D7a: Rollback 자격, 같은 Set Retry, 취소 경계, Target 무효화, 안내) Accepted · 미구현; 2026-10-05: 내부 Rollback 실행기(`ProjectMediaStore.rollBackAttempt`) 구현 · 연결 없음; 050-C 용량 재검사 · 부족 Presentation은 2026-10-06 Accepted · 미구현, Startup Cleanup, 일반 Late Result는 미결 — 2026-10-06: 내부 단일 Attempt Coordinator(`ImportAttemptCoordinator`: C1 / C2 / C3, 소유 Record, Materialize, 단일 Save · 관측 · 분류, Rollback 결과와 보존 Source Fact) 구현 · Test, 연결 없음; 2026-10-06: Retry 자격 분류 소유자 승인(범위 한정) · 내부 `ImportRetryController`(같은 Set Retry, Retry Admission의 CR, 증거 기반 Workspace 소유) 구현 · Test, 연결 없음; Retry 거부 안내 · UI 연결은 미구현 — **2026-11-23 문서 대조:** "연결 없음 · UI 연결 미구현"은 작성 시점의 상태다 — Source 유지는 D7a Rollback-to-Workspace(보존 Source를 Workspace에 두고 같은 Set Retry)로 결정되어 Select Clips(`f61e66b`)와 Editor Add / Replace(`a38817d`)에 연결되었고 Retry 거부 안내는 D7b 1항으로 결정 · 구현되었다. 기기 증거: 실패 주입 뒤 `다시 시도` 성공(§6 F1 · F3 역사적 보고, §20.7 MWF-Add, §21 RV), 준비 중 취소(§6 D1-3, §22.4 CR-K2). 모두 주입된 실패이며 실제 Disk Full 뒤의 Retry는 미검증이다 |
| Project로의 Atomic Materialization / Commit 통합 | 미구현(계약은 확정) — 2026-10-06: 내부 `ImportAttemptCoordinator`가 Accepted Set 단위 Materialize와 단일 Save를 구현 · Test(연결 없음); 사용자 흐름 통합은 미구현 — 2026-10-06: Select Clips(`f61e66b`)와 Editor Add / Replace(`a38817d`)에 연결; Needs Device Test |
| Relaunch Resume / Checkpoint | 정책상 구현하지 않음(ADR-047) |
| 버려진 Workspace 산출물의 시작 시 정리 | 기존 Phase 5 안전망 존재; Normalizer 통합 의무는 End-to-end 연결 · 검증 필요 — **2026-11-23 문서 대조:** 필수이며 기존 기기 증거로 충족되었다 — 배치 기록 §20.3(R2a)과 §20.4(R2b)에서 쓰기 도중 종료된 Import의 Workspace(Transfer 복사본 + `attempt-…/` 하위 Directory 안의 부분 출력 1,930,394 B)가 다음 일반 실행에서 `Recovery workspace removed`로 제거되고 Store와 기존 Media가 그대로였다(Debug `95836a9`); Simulator Integration Test로도 확인했다. 새 재실행은 필요하지 않다 |
| Transfer File의 시작 시 회수(ADR-050 050-E, 2026-11-23) | 구현 · Simulator Integration Test만; Workspace Sweep과 별개로 추적한다 — ROADMAP Physical Device Test와 ADR-050 필수 Integration Gate에 이 회수의 기기 확인을 요구하는 문구는 없으며 기기 관찰은 없다(권장 확인) |
| 일반 Dolby Vision 지원 / 품질 인증 | 주장하지 않음 |
| Phase 6 전체 | 미완료 |

### Exit 항목 대조 — 2026-11-23 (문서 대조, 새 기기 실행 없음)

이 절은 Phase 6의 Physical Device Test · Acceptance · Exit Criteria와 ADR-050 필수 Integration Gate를 2026-11-23 현재의 기록과 대조한 것이다. 요구사항의 범위를 바꾸지 않으며 어떤 Gate도 새로 닫지 않는다. 증거는 비공개 기기 증거 기록(이하 "기록")의 절 번호로 적고 기록된 강도 그대로 쓴다.

| 항목 | 요구 근거 | 이미 있는 증거 | 남은 것 | 기기 요구 |
| --- | --- | --- | --- | --- |
| Workspace Sweep End-to-end(Attempt 하위 Directory 포함) | Physical Device Test("버려진 Workspace / 부분 출력의 시작 시 정리"); ADR-050 필수 Integration Gate "Device: Workspace Sweep End-to-end" | 기록 §20.3 · §20.4(검사 가능한 Snapshot · Console) | 없음 — **필수, 기존 기기 증거로 충족** | 명시(충족) |
| Transfer File 회수(050-E) | ADR-050 "050-E 좁은 회수 정책" | Simulator Integration Test | 기기 관찰 없음 | 문구 없음 — 권장 |
| 강제 종료 뒤 Relaunch: 부분 출력 후 | Physical Device Test | 기록 §20.3 R2a PASS | 없음 | 명시(충족) |
| 강제 종료 뒤 Relaunch: Replace의 기존 Clip 보존 | Physical Device Test | 기록 §20.4 R2b PASS | 없음 | 명시(충족) |
| 강제 종료 뒤 Relaunch: 한 항목 완료 후 | Physical Device Test | 기록 §6 D1-4c — 역사적 보고(Workspace에 Source 3개 + 항목 1 출력, Relaunch 뒤 Sweep · 무변경; 해당 Snapshot 원본은 유실로 표시됨) | 검사 가능한 증거로는 남아 있지 않다; 역사적 보고를 받아들일지는 소유자 판정 | 명시 |
| 강제 종료 뒤 Relaunch: 출력 생성 전 | Physical Device Test | 종료 기록 없음(§6 D1-4a는 INCONCLUSIVE; §21은 출력 전 주입 실패이지 종료가 아니다) | 출력이 하나도 없는 시점의 종료 + Relaunch 1건 | 명시 |
| Materialization 후 Metadata Save 실패 | Physical Device Test | 기록 §10 F6 PASS(주입된 Save 실패, 무변경), §11 F7 PASS(확인 불가 Save, Media 보존) | 없음(U2는 Unit Test뿐이며 기기 요구 문구 없음) | 명시(충족) |
| Storage Preflight 부족 · Normalization 중 Runtime Disk Full · 공간 확보 후 재시도 | Physical Device Test; Acceptance("공간 확보 후 Import를 안전하게 재시도"); Exit(ADR-024 문단); ADR-050 Low-storage | 모의 C1 부족(§9 F4, §14 F5), 모의 CR 부족(§6 F3 역사적 보고), 모의 ENOSPC와 Retry(§20.7) — 모두 Debug 제어이며 실제 Disk 부족이 아니다 | 실제 부족에서의 두 관찰: (a) 초기 부족 → `확인` → 공간 확보 → Photos에서 다시 선택 → 성공, (b) 정규화 중 실제 Disk Full → R4 §3 → 공간 확보 → `다시 시도`(보존된 선택) → 중복 없이 성공 | 명시 |
| Transfer 복사 중 공간 부족(OC-6 Option 2) | ADR-050 "OC-6 Option 2" | Simulator Unit Test | 기기 관찰 없음 | 문구 없음 — 권장(위 (a)와 다른 경로) |
| Peak Additional Storage와 Estimate 합리성 | Physical Device Test(OC-5 Option A 명확화 포함); Exit("iPhone 12 Peak Additional Storage 측정이 완료") | 기록 §22.6(M08 · K2) — 아래 "저장 공간 측정" 참조 | 요구 결과가 충족되었는지와 Estimate의 합리성에 대한 소유자 판정; 판정에 더 필요하면 추가 측정 — **2026-11-24(소유자 결정, 기록 §22.7):** V1은 현재 출력 Estimate 공식과 256 MiB Reserve를 유지한다. 기존 M08 · K2 증거는 C1 거부 경계(M08 290.7 MiB, K2 301.5 MiB)를 설명하며 두 값을 바꿀 충분한 근거를 주지 않는다. 저용량 적합성 판정과 이 행의 기기 Exit 요구는 열려 있다 | 명시 |
| 실제 System PhotosPicker Transfer 관측 | ADR-050 필수 Integration Gate 첫 항목("iPhone 12" 명시) | K2의 Workspace Source 크기가 보관 원본과 같다는 간접 관측뿐(§22.6) | Provider File 위치 · Volume · 해제 시점 · Clone 여부 · `.current` Encoding — 현재 승인된 범위 그대로 필수 | 명시 |
| Import 중 Project Delete / Replacement와 늦은 Completion | Physical Device Test; Acceptance; ADR-050 D6 "OD-7 Option A"(기기 확인 보류 · 미실행) | Simulator Integration Test | 기기 확인 — 현재 승인된 범위 그대로 필수. 지원되는 UI로 이 상황에 도달하는 경로는 확인되지 않았다(코드 확인) | 명시 |
| 접근성: VoiceOver Label / Announcement | Physical Device Test 마지막 문단("실기기에서 … VoiceOver Label / Announcement를 확인") | 기록 §23.2 — 준비 Sheet의 제목 읽기 · 진행 안내 · VoiceOver `취소` PASS(소유자); 배경 격리는 첫 구현에서 FAIL, 수정본은 Simulator만 통과 | 배경 격리의 기기 재확인; 실패 / Retry Alert · Storage 부족 Alert · 통합 제외 안내의 기기 VoiceOver 확인은 기록에 없다 | 명시 |
| 접근성: Dynamic Type · Contrast · Touch Target · Reduce Motion | UI Accessibility Verification; Acceptance 마지막 항목; Exit 마지막 문단("필요한 iPhone 12 확인") | Simulator UI Test(가장 큰 글자 크기의 Sheet, 실패 Alert와 제외 안내 Audit — 기록 §23.1) | Storage 부족 Alert의 자동 Audit 없음(Mac에서 가능); **2026-11-24: Simulator에서 해소 — Select Clips의 초기 Storage 부족 Alert(R4 §4)를 Korean으로 표시해 Contrast · Hit Region · Element Description Audit 통과(기록 §23.1 Update); 기기 VoiceOver와 실제 저용량 복구는 열려 있다.** Reduce Motion 검토 · 검증 기록 없음; **2026-11-24: 준비 Sheet의 Reduce Motion Source 검토 기록됨(기록 §23.2a — Mellow가 넣은 Animation 없음, 변경 불필요); 기기 검증은 열려 있다;** 가장 큰 글자 크기와 Reduce Motion의 iPhone 12 확인은 §23.2에 "not verified" | 기기를 명시하는 문구는 "기존 iPhone 12 Device Gate를 유지"뿐 — 범위는 소유자 확인 사항 |
| 실제 Source 범주 | ADR-050 필수 Integration Gate "실제 Source"(이 줄에는 기기 문구가 없다) | 실제 촬영본: 4K HDR / Dolby Vision 30 fps(§13 K1, §22 K2), 1080p HEVC SDR(§22 S1080), Phase-5-ready Camera Clip(§6 D1-1d S1); 합성 Fixture: 4K SDR(M08), 60 fps(M05), Portrait Aspect Mismatch(§16 AF, §22 A2) | 기기 기록에 없는 범주: 4K60 HDR, 고Detail / 고움직임, 저조도 Noise, 2 Channel 초과 AAC, non-AAC `audioTranscode`; 합성 Fixture가 "실제 Source"로 인정되는지 — **2026-11-24(소유자 승인 해석, ADR-050 필수 Integration Gate "실제 Source" 명확화):** 검사된 Camera File 또는 결정적 Fixture가 기록된 실행에서 해당 경로를 거치고 결과가 확인되면 충족이다. 충족: Phase-5-ready Camera Clip, 4K30 SDR, HDR / Dolby Vision(4K 30 fps), 1080p60, Portrait Aspect Mismatch, 고Detail / 고움직임(합성 Noise가 보인 속성만), AAC Passthrough(Stereo), non-AAC `audioTranscode`. Source는 있으나 Import 없음: `UHD-1`(4K SDR 30 fps) · `HDR-2` — 이 Gate가 요구하지 않음. 남은 것(적합한 Source 없음): 4K60 HDR / Dolby Vision, 저조도 Noise(실제 저조도 촬영본 필요), 2 Channel 초과 AAC Passthrough — **2026-11-24 갱신:** 2 Channel 초과 AAC Passthrough는 Simulator의 결정적 6 Channel AAC Fixture로 충족되었다(Plan `passthroughAAC`, 출력의 압축 Audio Packet이 입력과 Byte 단위로 동일); 남은 것은 4K60 HDR / Dolby Vision과 저조도 Noise 둘이다 — **2026-11-24 갱신 2:** 4K60 HDR / Dolby Vision은 Simulator의 결정적 Fixture(2160×3840, 60 fps, 10 bit HLG, Dolby Vision Configuration Atom `dvvC` Profile 8 포함)로 충족되었다(출력 1080×1920, 30 fps, H.264 High SDR Rec.709); Camera 4K60 Dolby Vision File과 RPU 처리는 확인하지 않았다; 남은 것은 저조도 Noise 하나다 — **2026-12-14 갱신(소유자 승인, Simulator 증거):** 저조도 Noise는 실제 저조도 Camera File `LL-1`를 Production 경로로 실행한 Simulator 기록으로 충족되었다(DECISIONS ADR-050 "실제 Source" 갱신 2026-12-14); 남은 범주는 없다; iPhone 12 기기 확인은 아래 "저조도 Source — 2026-12-14"에 따로 기록하며 이 충족에 포함되지 않는다 | 문구 없음 — 실제 Source File로 Mac에서 실행할 수 있는지는 소유자 확인 사항 — **2026-11-24: 위 해석으로 결정됨; iPhone 12 또는 PhotosPicker를 명시하는 다른 요구사항은 그대로다** |
| Rollback-to-Workspace 항목(부분 Materialize, Save 실패, Restoration 실패, Mixed Set Retry, Post-commit 확인 실패) | ADR-050 필수 Integration Gate(이 줄에는 기기 문구가 없다) | Simulator Integration Test(`ImportAttemptCoordinatorTests` · `ImportRetryControllerTests`); 기기: §10 F6, §11 F7, §20.7 | 항목별 통과 표시가 문서에 없다(대조와 표시는 Mac 작업) | 문구 없음 |
| Phase 6 Technical Gate 충족 | Exit Criteria 세 번째 문단 | 아래 Pending Technical Gate의 2026-11-23 정리 | Free-space API · 신선도 · Race 처리의 소유자 정책 결정 — **2026-11-24: 결정 · 구현됨(ADR-050 "Capacity Lookup 결정"); 이 행에 남은 정책 결정 없음** | 해당 없음 |
| Baseline Measurement(네 Source)와 Cancellation Responsiveness | "Import / Normalization Baseline Measurement Evidence" | 기록 §22(M08, K2, S1080, A2, CR-K2) | 없음 — 닫힌 것으로 유지(M08의 식별은 시각 확인뿐이라는 한계는 기록되어 있다) | 명시(충족) |

**저장 공간 측정 — 요구 결과와 측정 방법의 구분(OC-5 Option A와 기록 §22.6 유지):**

- 요구 결과: 4K SDR과 4K HDR / Dolby Vision Source에서 실제 Import Peak Additional Storage(Mellow 소유 Transfer 복사본 포함)를 iPhone 12에서 측정하고 Preflight Estimate의 합리성을 판단할 수 있어야 한다. 요구사항은 측정 방법을 정하지 않는다.
- M08과 K2가 측정한 것: 관측한 Mellow Folder 안의 Logical File 증가를 약 0.27–1.1초 간격으로 Sample한 값 — Peak +1,794,513 B / +20,099,204 B(Workspace의 Source + 부분 출력), C0가 계산한 크기와 Workspace Source 크기의 일치(1,259,421 B / 13,077,265 B), C1 출력 Estimate 대비 Commit된 출력(65.14배 / 6.38배), 256 MiB Reserve는 별도. OC-5 Option A에서 Transfer 복사본은 Rename 뒤의 Workspace Source와 같은 File이므로 그 Byte는 위 Sample에 한 번 들어 있다.
- 알 수 없는 것: Transfer Folder에 머문 시간, 실제 순간 Peak(완성된 출력이 Source 옆에 있는 순간은 Sample되지 않았고 "Source + 최종 출력" 1,815,495 B / 20,524,784 B는 계산이다), 물리 Disk 증가, Provider File의 동작. C0a는 실행되지 않았다.
- 소유자 판정이 필요한 것: (1) 위 Sample과 계산이 요구된 "Peak Additional Storage 측정"으로 충분한지, (2) Estimate와 256 MiB Reserve가 합리적인지. 수치 기준은 어느 문서에도 없다.
- 더 촘촘한 Sampling, 기기 여유 공간 관측 같은 수단은 제안된 측정 방법일 뿐 요구사항이 아니다.

**남은 소유자 결정의 구분:**

- 정책 결정(1): Free-space API · 신선도 · Race 처리의 승인. — **2026-11-24: 승인됨(ADR-050 050-C "Capacity Lookup 결정"); 남은 정책 결정 0.**
- 측정 결과에 대한 판정(2): 저장 공간 측정의 충분성과 Estimate 합리성(위); 역사적 보고로만 남은 "한 항목 완료 후" 종료 증거를 받아들일지. — **2026-11-24:** Estimate 공식과 256 MiB Reserve는 V1에서 유지하기로 결정되었다(기록 §22.7); 저용량 적합성과 저장 공간 측정의 충분성 판정은 남아 있다.
- 문구 범위 확인(2): 접근성 가운데 VoiceOver 외 항목의 iPhone 12 확인 범위; ADR-050 "실제 Source" 범주의 기기 필요 여부와 합성 Fixture 인정 여부. — **2026-11-24:** "실제 Source" 해석은 결정되었다(ADR-050 명확화); 남은 문구 범위 확인은 접근성 항목 1개다.
- 범위가 이미 승인되어 다시 결정하지 않는 것: Picker Provider 관측 Gate, 삭제 · 대체 중 Import의 기기 확인, 실제 Disk Full과 공간 확보 뒤 복구. 이들을 기기에서 실행하는 수단(관측 Log, Trigger, 공간 소진 방법)은 정해지지 않았고 정책이 아니라 실행 방법이다; Production 또는 Debug 코드 변경이 따르면 별도 승인이 필요하다.
- 기록 §20의 찾을 수 없는 "proposed R4 revision"은 역사적 맥락이며 어떤 기준으로도 쓰지 않는다.

### 기기 증거 갱신 — 2026-12-14 (iPhone 12, Needs Device Test 유지)

이 절은 2026-12-14의 두 기기 실행을 위 Exit 항목 대조에 반영한다.

어떤 Gate도 새로 닫지 않으며 위 표의 남은 항목은 그대로다.

**HDR 출력 Metadata(AVE) 수정** — 통합 구현, 근거 비공개 기기 증거 기록.

- 결함: iOS 27.2 Simulator Runtime이 원본의 Ambient Viewing Environment(AVE)를 SDR로 변환된 Frame에 남겨 출력 검증이 HDR Metadata로 거부했다; 수정은 합성된 SDR Frame에서 AVE · MDCV · CLLI Attachment만 제거한다.
- 관찰(iPhone 12 테스트 기기, iPhone13,2, iOS 27.2.1): 실제 System PhotosPicker로 Editor Add(K2 · HDR-3 · M08), Replace(K2), Select Clips(HDR-3 · K2 · M08)를 실행했고 저장된 출력 7개 모두 H.264 1080×1920 BT.709 Video Range이며 AVE · MDCV · CLLI · Dolby Vision Box가 없었다.
- K2 출력은 2026-11-18 기기 출력과 120 Frame 모두 디코드 결과가 Bit 단위로 같았다.
- 기기 Runtime은 AVE를 전파하지 않았으므로 기기에서 이 수정은 Guard로만 작동한다.
- 위 표에 주는 영향: "Select Clips / Editor Add / Replace 통합" 행에서 미검증이던 Replace가 실제 PhotosPicker로 기기에서 관찰되었다(Debug `-uiTestRemoveActiveClipMedia`로 Clip 하나의 Media만 제거해 Replace를 연 실행). "실제 Source"의 HDR / Dolby Vision 범주에 다른 기기(iPhone 18 Pro Max)의 HLG + Dolby Vision + AVE Camera File(HDR-3)이 기기 Import로 추가되었다; 범주는 이미 충족이었다.
- 바뀌지 않은 것: 4K60 HDR Camera File, 저조도 Noise(실험 브랜치 Round 6의 저조도 촬영본은 Apple Log 2이며 Production 증거가 아니다), Retry · 저장 공간 부족 · 강제 종료 항목.

**번호가 붙는 PhotosPicker 선택(Ordered Selection)** — 통합 구현, 근거 비공개 기기 증거 기록.

- 관찰: Editor Add에서 번호 배지, 선택 해제 뒤 번호 재정렬, 재선택, 최종 Clip 순서(K2 → HDR-3 → M08)를 확인했고 새 Clip 3개의 디코드 Frame이 같은 원본의 이전 출력과 같았다; Select Clips는 배지만 확인한 뒤 취소했고 Project · Store는 바뀌지 않았다.
- 미검증: Ordered Selection으로 Select Clips를 Commit한 순서, Replace의 기기 실행(소유자 판단으로 생략), Dynamic Type · VoiceOver · 제한된 Photos 접근.

### Rollback-to-Workspace 항목별 대조 — 2026-12-14 (문서 · 코드 대조, 새 실행 없음)

ADR-050 필수 Integration Gate의 "Rollback-to-Workspace: 부분 Materialize, Save 실패, Restoration 실패, Mixed Set Retry 성공; Post-commit 확인 실패에서 Media 보존"을 자동 Test와 기기 기록에 대조한다.

이 줄에는 기기 문구가 없다.

모든 Test는 Simulator XCTest이며 실제 SwiftData Store와 실제 Media Root를 쓰고 실패는 Test Double로 주입한다.

| 항목 | 자동 Test(대표) | 기기 기록 | 상태 |
| --- | --- | --- | --- |
| 부분 Materialize | `ImportAttemptRollbackTests.testPartialMaterializationLocatesEachCandidateBeforeActing` · `testMixedAttemptRestoresReadyRemovesOwnOutputsAndTheAttemptDirectory`(실행기); `ImportAttemptCoordinatorTests.testPartialMaterializationRestoresEveryCandidateIncludingTheFailingItem`(새 Project, R · N · R · R, 항목 2에서 이동 전 · 후 실패) | 없음 | 통과 표시 — 실패 항목이 정규화 항목인 경우와 Add · Replace Target은 아래 공백 1 · 2 |
| Save 실패(`priorConfirmed`) | `ImportAttemptCoordinatorTests.testPriorConfirmedSaveRollsBackVerifiedInsideTheGate` · `testPriorConfirmedReplacementAndAddLeaveTheExistingProjectUntouched` · `testNormalizedReplacePriorConfirmedRestoresOnlyTheAttemptsCandidates` · `testPriorConfirmedAfterACancellationReportsIt`; `ImportRetryControllerTests.testPriorConfirmedIsRetried` | 기록 §10 F6(Ready 1개 Editor Add, 모든 Save 실패, 무변경; Retry 성공은 그 Seam으로 도달 불가) | 통과 표시 — 흐름 수준의 파일 확인은 공백 6 |
| Restoration 실패 | 실행기: 점유된 원래 경로 · Rename 오류 · Workspace 소실 · 크기 불일치 각각(`ImportAttemptRollbackTests`); Coordinator: `testFailedRestorationIsUnresolvedAndPreservesTheFile`(점유만), 다음 실행 회수 `testUnresolvedRestorationLeftoversAreReclaimedByTheNextLaunch` · `testRowlessNewProjectLeftoversFollowTheOrphanRulesAndTheEmptyStoreGuard`; Retry 없음: `ImportRetryControllerTests`의 `retainedUnresolved` | 없음 | 통과 표시 — 점유 외 원인의 Coordinator · 흐름 수준은 공백 4 · 5 |
| Mixed Set Retry 성공 | `ImportRetryControllerTests.testPartialMaterializationRollbackThenMixedSetRetryCommitsFromTheRestoredFiles`(새 Project, R · N · R) | 기록 §20.7 MWF-Add · §21 RV는 정규화 항목 하나의 Materialize 전 실패이며 Mixed가 아니다 | 통과 표시 — 흐름 수준 · Add · Replace와 중복 `.mov` 검사는 공백 2 · 3 |
| Post-commit 확인 실패에서 Media 보존 | `ImportAttemptCoordinatorTests.testSuccessfulSaveWithUnavailableVerificationPreservesMediaWithoutRollback` · `testIndeterminateReplacementPreservesBothProjectsMedia` · `testNormalizedReplaceUncertainSaveOutcomesPreserveMedia` · `testEditorUpdateUnverifiedPreservesMedia`; Select Clips · Editor 흐름 Test | 기록 §11 F7(U1, Media 보존) | 통과 표시 — U2는 기기 기록 없음 |

자동 Test 수준의 실제 공백(규칙이 요구하지만 어느 Test도 단언하지 않는 것):

1. Coordinator 수준에서 실패 항목 k는 언제나 Ready 항목이다; 실패 항목이 정규화 항목인 경우는 실행기 Unit Test만 있다.
2. 부분 Materialize와 Mixed Set Retry는 새 Project Target에서만 실행된다; Editor Add · Replace와 `.replacingSaved`에는 없다.
3. Select Clips · Editor 흐름 Test는 Mixed Set의 실패 → `다시 시도`를 실행하지 않으며, Controller Test는 Retry 뒤 `Projects/`의 `.mov` 개수를 세지 않는다(중복 없음은 Clip 수와 Project 수로만 확인).
4. Rename 오류 · Workspace 소실 · 크기 불일치가 `unresolved` → `retainedUnresolved` → Retry 없음으로 이어지는 것은 실행기 수준에서만 확인된다.
5. Rename-back 실패에서 나오는 미해결 정리 안내는 흐름 수준 Test가 없다(Select Clips의 기존 Test는 Normalizer 정리 실패로 도달한다); Editor의 Live Route 미해결 정리 안내도 Test가 없다.
6. Save 실패 흐름 Test는 Ready 파일이 Workspace로 돌아왔는지와 `Projects/`가 그대로인지를 단언하지 않는다.
7. 확인된(`verifiedClean`) 새 Project Rollback 뒤 남는 빈 `Projects/<B>/`를 다음 실행이 회수하는 Test가 없다(D7a 1항 명확화가 이 처리를 Startup Cleanup에 맡겼다).

문서 불일치(소유자 확인 필요, 이 대조는 어느 쪽도 고르지 않는다): DECISIONS D4 5항은 Restoration 실패 때 Materialize 경로의 파일 제거를 시도한다고 적지만, 뒤의 D7a 1항과 "미해결 후보의 보존 범위" 명확화(2026-10-06)는 풀리지 않은 파일을 보존한다고 적으며 코드와 Test는 보존을 따른다; D4 머리말은 5항이 D7a와 일치한다고 적는다. (2026-12-21 문서 정리, G-0 A7 소유자 승인: D7a를 기준으로 정리했다 — DECISIONS D4 머리말과 5항에 날짜 주석을 달았고 원문은 보존한다.)

기기 공백: 부분 Materialize, Restoration 실패, Mixed Set Retry, Save 실패 뒤 Retry 성공, U2는 기기 기록이 없다; 이 Gate 줄은 기기를 요구하지 않는다.

### 남은 기기 시나리오 조사 — 2026-12-14 (코드 대조, 기기 실행 없음)

- **PhotosPicker Provider 관측:** 지금 코드는 Importing Closure 안에서 Provider 파일을 바로 C0 검사 뒤 `tmp/ProjectMediaTransfer`로 복사하며 Provider 파일의 위치 · Volume · 해제 시점 · Clone 여부 · 전달 Byte를 기록하지 않는다; 관측 수단은 병합하지 않은 DEBUG 전용 계측 Build의 `-debugPickerTransferLog`로 준비했다(비공개 개발 이력).
- **출력 생성 전 / 한 항목 완료 후 강제 종료:** 기존 DEBUG `-uiTestNormalizerDelay=<ms>`가 각 정규화 항목의 출력 생성 전에 멈추므로 첫 항목의 대기에서 종료하면 "출력 생성 전", 두 번째 항목의 대기에서 종료하면 "한 항목 완료 후"가 된다; 위 DEBUG 브랜치는 대기 지점마다 순번과 완료된 출력 수를 Log한다.
- **Import 중 Project 삭제 · 대체와 늦은 완료:** 삭제는 Projects 화면의 `더 보기` → `프로젝트 삭제`뿐이며 Select Clips는 선택부터 Commit까지 삭제 · 새 프로젝트 · 불러오기를 막는다. Editor는 Picker 전송 단계(`loadTransferable` 복사)에서 Back이 보이므로 그 사이 Projects 화면에서 삭제 · 대체에 도달할 수 있지만, 전송이 끝나면 Route 확인(`isRouteLive`)이 Attempt 시작 전에 선택을 버리므로 늦은 완료가 생기지 않는다. Attempt가 시작된 뒤(Preflight부터 Commit까지)는 Back이 숨겨지므로 지원되는 UI 경로는 확인되지 않았다; VoiceOver Escape(두 손가락 Z 동작)가 숨겨진 Back에도 Navigation을 Pop하는지는 코드로 정해지지 않으며 기기 확인이 필요하다. Attempt 단계의 경쟁은 Coordinator Test가 덮는다.
- **코드 읽기로 찾은 잠재 결함(미재현):** `ReceivedVideoFile.admission`은 Select Clips와 Editor의 두 Selector가 공유하는 Static Slot이며 어느 쪽이든 끝날 때 `nil`로 지운다; Editor 전송 단계에서 Back으로 나가 Select Clips를 시작한 뒤 남은 Editor 전송이 늦게 끝나면 Select Clips의 C0가 Gate 없음으로 거부되어 저장 공간 부족 안내가 잘못 나올 수 있다. 재현하지 않았고 Production 변경은 승인이 필요하다.

### 기기 시나리오 실행 G1–G4a — 2026-12-14 (iPhone 12, Needs Device Test 유지)

근거: 비공개 기기 증거 기록; Build는 병합되지 않은 DEBUG 계측 Build(비공개 개발 이력).

| 항목 | 결과 | 남은 것 |
| --- | --- | --- |
| 실제 System PhotosPicker Transfer 관측(ADR-050 필수 Integration Gate) | G1: Provider 파일은 Mellow Caches 안 · 전송 Directory와 같은 Volume, Closure 반환 뒤 500 ms 안에 해제, Mellow 복사본은 APFS Clone, `.current`가 두 자산 모두 원본 Byte를 그대로 전달(SHA-256 일치) | 다섯 미지 사항이 기기에서 관찰되었다; 충족 판정은 소유자 확인. iCloud 자산 · 편집된 자산 · 다른 iOS 버전은 관찰하지 않았다 |
| 강제 종료 뒤 Relaunch: 출력 생성 전 | G2: 출력 없는 Workspace(원본 복사본 + 빈 `attempt-…`)가 다음 실행에서 제거되고 Store · Media 무변경, 화면 안내 없음 | 없음 — **기기 증거로 충족** |
| 강제 종료 뒤 Relaunch: 한 항목 완료 후 | G3: 원본 복사본 둘 + 완성된 출력 하나의 Workspace가 다음 실행에서 제거되고 Store · Media 무변경, 화면 안내 없음 | 없음 — **검사 가능한 기기 증거로 충족**(역사적 보고 수용 여부는 더 이상 판정할 필요 없음) |
| 준비 중 취소(추가 관찰) | G3 실행 중 소유자가 단일 항목 시도를 Sheet에서 취소; 흔적 없음 | 없음 |
| Import 중 Project Delete / Replacement와 늦은 Completion | G4a: Editor 전송 단계에서 지원되는 UI로 `프로젝트 삭제` · `새 프로젝트 시작`이 활성임을 확인; 늦게 끝난 전송 결과는 버려지고 늦은 완료 없음. Attempt 단계(Preflight–Commit)는 지원되는 UI 경로 없음(코드 대조) | 실제 삭제 · 대체 실행은 Project 보존 지시로 하지 않았다; VoiceOver Escape 확인(G4b)은 Deferred; 이 행의 충족 여부는 소유자 판정 |
| 접근성: VoiceOver Label / Announcement(기기) | 소유자 결정으로 수동 VoiceOver 기기 확인 전체가 Deferred(G4b 포함) — 통과로 표시하지 않는다; 2026-12-16 ADR-054로 Excluded(소유자 결정)로 바뀌었다 | 자동 Accessibility Test와 Source 검토로 대체할 범위; Dynamic Type · Reduce Motion은 별도 |

**Rollback-to-Workspace 공백 1–7 — 2026-12-14 갱신:** 위 대조의 일곱 공백은 병합되지 않은 Test 전용 브랜치(비공개 개발 이력)의 Coordinator · Retry Controller · Select Clips / Editor 흐름 Test로 모두 덮였다(Simulator, 영향받는 6개 Class 177개 통과; Production 코드 변경 없음; 병합되지 않음). 기기 공백과 D4 5항 · D7a 문서 불일치는 그대로다.

**공유 C0 Admission Slot — 2026-12-14 재현:** 위 잠재 결함은 같은 Test 전용 브랜치의 `PhotosVideoSelectorTests.testEditorSessionResolvingClearsTheOpenSelectClipsAdmissionGate`(Strict `XCTExpectFailure`)로 Simulator에서 재현되었다 — Editor Session이 끝나면 열려 있는 Select Clips의 Gate가 지워지고 그 C0가 `admissionUnavailable`로 거부되며, Selector는 이를 저장 공간 부족(`.insufficientStorage`)으로 돌려준다. 기기 재현은 하지 않았고 수정은 Production 변경 승인이 필요하다.

**전송 단계 준비 Overlay — 2026-12-14 제안:** 구현 계획 비공개 기기 증거 기록(즉시 상호작용 차단, 0.5초 표시 지연, 전송 단계 Indeterminate Progress, 정규화 단계로 이어지는 같은 Overlay). ADR-042 Revision 4 개정이 필요하며 승인 전에는 구현하지 않는다.

System PhotosPicker는 Duration으로 항목을 미리 숨기지 못하므로 사용자가 5초 초과 Video를 탭할 수 있다. Mellow는 Metadata Validation 후 해당 항목을 거부하고 Materialize / Normalize / Persist / Append / Replace / Commit 어느 것도 하지 않으며 Photos 원본을 변경하지 않는다. 5.0초 초과 거부는 Phase 5 STEP 6 / 11 / 13이 이미 세 경로(`새 프로젝트 시작` / Editor `+` / `클립 교체`)에서 같은 Validator(`requires import preparation(.tooLong)`)와 같은 Copy(`영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`)로 구현·검증한 동작이며 Phase 6은 이를 유지하고 다른 Duration 정책을 만들지 않는다. 1.0초 미만 거부는 Phase 6이 같은 세 경로에 추가하며 Canonical 안내는 ADR-042 Revision 2(2026-09-17 승인)의 `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`다(Above-maximum 안내와 별개, 세 경로 동일).

Duration 규칙의 구분은 ADR-042의 표를 따른다: Direct Capture(ADR-029 / ADR-033) · Photos Source Eligibility(ADR-042) · Phase-5-ready Media(ADR-034 §2) · Phase-6 Normalization-required Media · Invalid Media · Phase 7 비파괴 Trim.

### 저조도 Source — 2026-12-14 (Simulator 증거로 충족, iPhone 12 확인 별도 실행)

근거: DECISIONS ADR-050 필수 Integration Gate "실제 Source"의 2026-12-14 갱신; 영상 · 보고서 · 측정 Data는 Git 밖 비공개 보관소에 있다.

| 구분 | 내용 | 상태 |
| --- | --- | --- |
| Simulator 증거 | `LL-1`(iPhone 12 촬영 저조도 4K 24 fps HEVC SDR)를 Production Selection Preflight · Plan Builder · Normalizer로 3 Run(iPhone 17 Simulator iOS 27.2) | ADR-050 "실제 Source"의 저조도 Noise 충족(소유자 승인) — 기기 검증이 아니다 |
| iPhone 12 Part A(2026-12-14) | 같은 Harness를 iPhone 12 테스트 기기(iOS 27.2.1)에서 직접 3 Run하고 같은 기준으로 Simulator 출력과 비교 | 실행 · 통과 — 판단은 Simulator와 같다(Raster 사유 하나, `builtInToneMap`, 1080×1920, Frame Duration 1/24 s, `passthroughAAC`, 출력 검증 위반 없음) |
| iPhone 12 Part B(2026-12-14) | 실제 System PhotosPicker로 Editor Add를 실행해 기기 검증 Project의 9번째 Clip으로 추가(소유자 승인) | 실행 · 통과 — 저장 · 순서 · 길이 · Media 무결성 확인(아래) |

- Simulator 증거와 iPhone 12 기기 검증은 서로 대체하지 않는다; 기기 결과는 이 표에 따로 기록한다.
- Part A 기기 출력: H.264 High, 76 Frame 모두 25/600 s(24 fps 유지), 1900/600 s, BT.709, 5,861,213 B(Estimate 38,147,900 B의 15.4%); 압축 Audio Packet이 세 Run 모두 Source와 Byte 단위로 같다.
- Part A 처리: Run당 0.61–0.79 s, Test Host Process의 Physical Footprint 표본 최대 24.3–27.5 MB(Run 전보다 3.1–6.4 MB 증가, 10 ms 표본이므로 정확한 Peak가 아니다), Thermal State Nominal 유지; Simulator의 시간 · Memory는 Host Mac 값이라 비교하지 않는다.
- Part A 화질(ffmpeg로 축소한 Source 대비, Simulator / iPhone 12): 검정 눌림은 둘 다 없고(Y=235 미만 Band 평균 차 0.12 이하), 색 변화는 0.05 / 0.12 Code Value 이하, 휴대폰 화면 Y ≥ 230 비율은 9.08% / 8.85%(기준 9.09%)로 Highlight가 유지된다.
- 기기 Encoder는 저조도 Grain을 Simulator보다 훨씬 많이 줄인다: 그림자 Band Luma Noise가 기준의 57–63%(Simulator 85–91%)이고 Bit Rate는 14.7 / 21.6 Mb/s이며, 4배 Gain에서는 매끈한 Patch로 보이지만 보통 밝기에서는 거의 구별되지 않는다; 승인된 규칙에 Noise 기준이 없으므로 위반이 아니며 소유자 지시로 Encoding 설정은 바꾸지 않았다.
- 처음 5 Frame의 PSNR 저하는 기기가 더 작다(약 1.5 dB, Simulator 약 2.7 dB); 기기 Encoder는 Byte 단위로 결정적이지 않다(Run 1 = Run 2, Run 3 다름).
- Part A는 Project Data를 바꾸지 않았다(실행 전후 Snapshot의 Store Row와 모든 Media SHA-256 동일); 기기의 평가 Folder는 제거했다.
- Part B 결과: 다른 Project 3개의 Row와 기존 Media 34개가 모두 그대로이고, 기존 Clip 8개의 Row(순서 0–7, 길이, Trim, Framing)가 그대로이며, 새 Clip은 Sort Order 8, `imported`, Source · Trim 길이 1900/600 s, Media 5,861,213 B로 추가되었다.
- Part B 출력은 Part A Run 1과 디코드 Frame이 같고 Audio Packet이 Source와 같다; Project 길이는 29.295 s에서 32.462 s가 되었고 `ProjectWorkspace` · `tmp/ProjectMediaTransfer`는 비어 있다.
- 24 / 30 fps 혼합 Project: 기존 8개 File은 30 fps(모든 간격 20/600 s), 새 File은 24 fps(모든 간격 25/600 s)이며 저장된 길이가 각 File의 길이와 같다.
- 미검증: 30 → 24 fps Clip 경계의 재생 전환 — Editor Preview 재생이 아직 구현되지 않았으므로 Phase 8 Physical Device Test로 이연한다(소유자 결정).
- 비교 보고서와 Snapshot은 Git 밖 비공개 보관소에 있다.
- Phase 6은 In Progress · Needs Device Test 그대로다.

### 증거 대조 — 2026-12-21 (문서 · 증거 대조, 새 기기 실행 없음)

이 절은 2026-12-20 iPhone 12 읽기 전용 세션(S1, Release `b62904e`), 같은 날 iPhone 14 Pro 자동 검증(통합 Build `0e15e8e`, 별도 Test Project, 합성 Media만 사용)과 통합 Suite 결과를 Phase 6의 Physical Device Test · Acceptance · Exit 항목과 대조한 것이다.
요구사항의 범위를 바꾸지 않으며 어떤 Gate도 닫지 않는다; Phase 6은 In Progress · Needs Device Test 그대로다.
근거는 비공개 기기 증거 기록(iPhone 14 Pro 자동 검증 보고 P1–P10 · L1–L3, S1 세션 Log, 2026-12-20 Checklist 갱신과 결정 준비 문서)이며 기록된 강도 그대로 쓴다.
분류: **검증 완료**(기기 결과가 요구를 충족), **부분 검증**(기기 증거가 일부이거나 소유자 판정 대기), **미해결**(기기 증거 없음 또는 결함 · 문서 불일치 열림), **예외 승인**(이 문서에 이미 기록된 소유자 승인으로 범위 · 방식이 바뀐 항목).
Simulator Suite(통합 Build `0e15e8e`): Unit 1,445개(1개 기존 Skip) 실패 0, UI 127개 모두 통과 — Simulator 증거이며 기기 항목을 닫지 않는다.

(2026-12-21 G-0 갱신: 아래 표의 분류는 소유자 G-0 결정에 따라 여섯 분류로 바꾸었다 — **검증 완료 (증거)**, **소유자 수용 (조건부)**, **기기 확인 대기**, **마일스톤 예외 (연기)**, **문서 정리 완료**, **미해결**; 결정과 남은 조건은 Phase 8 "G-0 결정 (2026-12-21, 내부 RC 마일스톤)"을 따르며 이 분류는 어떤 Gate도 닫지 않는다.)

| # | 요구 | 분류 | 증거 | 남은 것 |
| --- | --- | --- | --- | --- |
| 6-1 | Storage Preflight 부족과 정규화 중 Runtime Disk Full, 공간 확보 후 재시도 | 소유자 수용 (조건부) | iPhone 12 DEBUG 주입(2026-10-07); iPhone 14 Pro DEBUG 주입 L1(C1 부족 → `저장 공간이 부족해요`, 추가 없음, 같은 실행의 다음 선택 성공) · L2(정규화 중 ENOSPC 주입 → `영상을 준비하지 못했어요` → `다시 시도`로 Clip 정확히 1개, 부분 출력 없음, Workspace 비움) · L3(재시도 CR 부족 → 추가 없음, 이후 선택 성공) 통과(2026-12-20) | 실제 디스크를 채운 실행은 없다(iPhone 12 디스크 채우기는 소유자 금지, 2026-12-14); 주입이 증명하지 못하는 것은 iOS Purgeable 공간 회수, 실제 Disk Full의 오류 종류, 가득 찬 상태의 Store · Log 쓰기다 — 주입 증거를 Exit 근거로 받아들일지는 소유자 결정 — G-0(2026-12-21) A1: 내부 RC에 한해 주입 증거를 받아들였다; 실제 디스크 고갈 검증은 미결로 남는다(위 세 잔여 위험 그대로) |
| 6-2 | Peak Additional Storage와 Estimate 합리성 | 소유자 수용 (조건부) | iPhone 12 M08 · K2(위 "Exit 항목 대조 — 2026-11-23"); iPhone 14 Pro P2a: ADR-058 구간 단계가 원본 전체 사본(166.35 MB = 원본 크기)을 `ProjectWorkspace`에 두고, 출력 7.0 MB, 확정 뒤 Workspace · tmp 비움 | Sample과 Estimate · 256 MiB Reserve의 충분성 소유자 판정(2026-11-23부터 열림); ADR-058 긴 원본 일시 사본은 연속 Sample 없이 Snapshot 한 번만 기록 — G-0(2026-12-21) A2 조건(종료 전 확인) 코드 대조 결과: 두 요구가 모두 계산에 들어간다 — (a) 원본 전체 Staging 사본은 쓰기 직전 C0(`tmp/ProjectMediaTransfer` Volume, 원본 Logical 크기 + 256 MiB)와 Rename이 실패할 때만 C0a(Mellow Root Volume, 같은 식)로 검사되며 ADR-058 구간 단계가 쓰는 사본도 이 사본이다; (b) 정규화 출력은 C1 · C2 · C3 · CR이 남은 출력 예상(구간은 구간 길이 기준, 구간 소리는 Transcode 예상) + Metadata + 256 MiB로 검사하고 이미 쓴 사본은 그때의 용량 읽기에 반영된다; 사본과 출력의 합을 처음에 한 번에 계산하지는 않고 각 쓰기 직전 경계에서 차례로 검사한다(설계대로 Fail-closed) — 조건 충족, 내부 RC에 한해 수용; 예상식 · Reserve는 증명된 상한이 아니고 합산 Peak의 연속 표본은 없다 |
| 6-3 | 실제 PhotosPicker Provider 관측(ADR-050 필수 Integration Gate) | 검증 완료 (증거) | G1(2026-12-14, 위 표) | 충족 판정은 소유자 확인; iCloud 전용 · 편집된 자산 · 다른 iOS 버전은 관측하지 않음 — G-0(2026-12-21) A3: 이전에 검증된 Provider 범위(로컬 · 편집되지 않은 자산 · iOS 27) 안에서 종료; 범위 밖 Provider 형태는 검증되지 않은 채 남는다 |
| 6-4 | Import 중 Project Delete / Replacement와 늦은 Completion | 기기 확인 대기 | G4a 도달성 확인(코드 대조), 늦은 결과 Unit Test | 실제 삭제 · 대체 실행 없음; iPhone 14 Pro 실행은 Test Project를 지우므로 소유자 세션 뒤로 미뤘다 — G-0(2026-12-21) A4: 실행 승인 — iPhone 14 Pro Test Project에서만, 청취 확인 뒤, Snapshot 보존, 개인 Media 보호; 데이터 무결성 · 정리 실패는 면제하지 않는다; 실행 전에는 통과가 아니다 |
| 6-5 | Dynamic Type · Reduce Motion 기기 확인(3.11절) | 마일스톤 예외 (연기) | Simulator 접근성 감사, 390 pt UI Subset 17/17(`b62904e`) | 기기 확인 범위 소유자 결정 — G-0(2026-12-21) A5: 내부 RC 마일스톤에 한해 연기(PASS 아님, 요구사항 유지) |
| — | 수동 VoiceOver 기기 확인 | 소유자 수용 (조건부) | ADR-054(2026-12-16)로 Excluded | ADR-054 범위(소유자가 운영하는 기기 검증에서 제외); G-0 항목 아님 |
| — | 공유 C0 Admission Slot 결함(위 2026-12-14 재현) | 마일스톤 예외 (연기) | Simulator Strict `XCTExpectFailure` 재현 | 기기 재현 없음; 수정은 Production 변경 승인 필요; V1 차단 여부 판정 대기 — G-0(2026-12-21) A6: 내부 RC 마일스톤에 한해 연기; 결함은 열린 채 추적한다(Fail-closed, 잘못된 부족 안내 가능) |
| — | D4 5항 · D7a 문서 불일치(위 2026-12-14) | 문서 정리 완료 | 문서 대조 | G-0(2026-12-21) A7: DECISIONS D4 머리말과 5항에 D7a 기준 날짜 주석을 달았다(원문 보존) |
| — | 전송 단계 준비 Overlay(ADR-042 Revision 4 개정 제안) | 마일스톤 예외 (연기) | 2026-12-14 제안 | 소유자 결정 — G-0(2026-12-21) A8: 기존 취소 · 데이터 무결성 보장이 그대로인 조건으로 내부 RC 마일스톤에 한해 연기 |
| — | 6-2 · 6-4의 기기 배정 | 소유자 수용 (조건부) | Phase 8 "기기 배정 예외(2026-12-20, 소유자 승인)" | iPhone 14 Pro 결과는 정확성 근거이며 iPhone 12 성능 근거를 대신하지 않는다 |

이미 기기 증거로 충족되어 다시 하지 않는 항목: `HDR-1` HDR → SDR · Cadence(2026-10-02), 2026-10-07 기기 Batch, 출력 생성 전 / 한 항목 완료 후 강제 종료(G2 · G3), HDR 출력 Metadata 수정과 Ordered PhotosPicker(2026-12-14), 저조도 Part A · B(2026-12-14), Baseline Measurement(M08 · K2 · S1080 · A2 · CR-K2).

ADR-058 대체 표시: 이 Phase의 "5.0초 초과 거부" · "Segment Selection 없음" 문장(ADR-042 Replanning, Accepted Direction, Explicitly Excluded, Implementation Task 5, Unit Test, Physical Device Test, Acceptance Criteria, Exit Criteria)은 2026-12-18 ADR-058로 상한 거부 부분이 대체되었다; 기록 보존을 위해 원문은 바꾸지 않고 대표 문장에만 날짜 주석을 단다.
2026-10-07 Batch의 "5초 초과 거부" 기기 결과도 같은 이유로 현재 동작의 근거가 아니다.

소유자 결정이 필요한 것:

1. 6-1: 주입 증거(iPhone 12 2026-10-07 + iPhone 14 Pro L1–L3)와 위 세 잔여 위험을 Exit 근거로 받아들일지, 아니면 iPhone 14 Pro에서 DEBUG Filler 방식(별도 Code 승인 필요)으로 실제 채우기를 할지.
2. 6-2: M08 · K2와 P2a 기록이 "Peak Additional Storage 측정"으로 충분한지, Estimate와 256 MiB Reserve가 ADR-058 긴 원본 사본까지 합리적인지.
3. 6-3: G1으로 Gate 충족(로컬 · 편집되지 않은 자산 · iOS 27 범위)으로 볼지.
4. 6-4: iPhone 14 Pro Test Project 삭제를 포함한 실행 시점.
5. 6-5: 기기 확인 범위(iPhone 12 자동 실행 / Phase 13으로 이동 / 가져오기 안내 · 구간 화면만).
6. 공유 C0 Admission Slot 결함의 V1 차단 여부와 수정 승인.
7. ADR-058 대체 뒤 Exit의 "5.0초 초과 거부" 문구를 어떻게 판정할지(문서 동기화 승인).
8. Phase 6 종료 또는 남는 항목의 Exception and Replanning 기록 — 이 대조는 종료를 판정하지 않는다.

(2026-12-21 G-0: 위 결정 요청은 Phase 8 "G-0 결정 (2026-12-21, 내부 RC 마일스톤)"에서 항목별로 처리되었다; 남은 조건은 그 절을 따르며 Phase 6은 닫히지 않았다.)

## Goal

Photos Library의 기존 Video 중 전체 길이가 5초 이하이면서 Phase-5-ready 경계(Portrait / ≤1080p-class / ≤30 fps / SDR)를 벗어나는 Video를 Mellow Project에 안전하게 추가할 수 있게 한다.

ADR-020의 공통 Media Commit Lifecycle(Phase 4 Recording 최소 Lifecycle, Phase 5 Project Materialization / Cleanup / Recovery 경계)을 Import Normalization에도 적용하며 별도의 저장 완료 또는 Orphan 판정 기준을 만들지 않는다. Phase 5는 Normalization을 구현하지 않았으며 Normalization Pipeline 자체는 Phase 6이 새로 구현한다.

## Included

- System Photos Picker(기존 `PhotosVideoSelector` 경로 재사용, Broad Photos Read 권한 없음)
- Video Codec Family Preflight(ADR-046): Container 통과 후 Video Codec이 H.264(`avc1` / `avc3`) 또는 HEVC(`hvc1` / `hev1`) Family일 때만 계속; ProRes / ProRes RAW / MJPEG / 기타 / Unknown Codec은 Preflight Unsupported(기존 Invalid / Unsupported 안내, Codec별 문구 없음, Fast Path / Normalization / Materialize / Persist / Append / Replace 없음, Photos 원본 · 기존 Clip 보존); Codec Family 자체는 Normalization 사유가 아니다(Ready HEVC = Fast Path). ~~Preflight 순서: Duration → Invalid → Container → Codec → Orientation → Normalization.~~ — **ADR-048(2026-09-30):** Preflight 순서: Duration → Invalid → Container → Codec → Orientation → Working-raster Feasibility → Audio Facts → Normalization(HDR → Frame Rate → Raster → Audio Transcode).
- Source Container Preflight(ADR-044): 실제 Container가 QuickTime Movie인 Source만 Container-eligible(H.264 / HEVC 모두 가능, Container Eligibility ≠ 자동 수락); MP4 / ISO BMFF / 기타 / Unknown Container는 신뢰성 있는 Media / Container Inspection(File Type / Brand — 확장자만으로 판정 금지, `.mp4`→`.mov` 개명은 Eligible이 되지 않고 `.mov`→`.mp4` 개명은 QuickTime 증명 시 Ineligible이 되지 않음)으로 Per-item 제외(Copy / Remux / Normalize / Persist / Append / Replace 없음), 남은 QuickTime 후보로 계속, 전부 제외 시 Select Clips 미생성 / Add 무변경, Replace 후보 거부 시 기존 Clip · Media · Metadata · Slot 보존; 기존 Invalid / Unsupported 범주 안내(`일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`, 복합 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`), MP4 전용 Alert 없음
- Video Selection과 전체 Source Duration Eligibility 검사(`1.0s <= duration <= 5.0s`; 기존 5.0초 초과 `.tooLong` 거부 유지 + 1.0초 미만 거부 신규 구현; Validation 결과가 최소한 Below-minimum / Above-maximum / Normalization 필요 / Invalid Media를 구분)
- Source Metadata Load(Duration, Display Transform, Resolution, Frame Rate, Color / Dynamic Range)
- SDR / HDR / Dolby Vision Source 허용(5초 이하)
- 4K / High-resolution 및 30 fps 초과 Source 허용(5초 이하)
- Presentation Orientation Preflight(ADR-043 Revision 1): `preferredTransform` 적용 후 `presentationHeight > presentationWidth`일 때만 Orientation-eligible; Landscape(`<`)와 Square(`==`)는 하나의 Non-portrait Presentation으로 V1 미지원 → Per-item 제외(Materialize / Remux / Normalize / Persist / Append / Replace 없음, 임시 / Project-owned Media 생성 없음), Portrait 항목으로 계속; 전부 Non-portrait이면 Select Clips Project 미생성 / Add 무변경; Non-portrait만 제외 시 `일부 영상이 제외되었어요` / `세로 형식이 아닌 영상은 추가할 수 없어요.`, 단일 후보 / Replace 후보 Non-portrait은 `지원하지 않는 영상이에요` / `세로 영상을 선택해주세요.`로 거부 + 기존 Clip · Media · Metadata · Slot 보존; 복합 사유는 기존 통합 안내; 항목 수 표시 없음, Landscape / Square 별도 안내 없음. 자연 크기 1920×1080 + 90° Transform(Presentation 1080×1920)과 Mirrored Portrait은 Portrait이며 naturalSize만으로 판정하지 않는다.
- Working-raster Feasibility Preflight(ADR-048): Orientation 다음 · Normalization 사유 이전에 ADR-047 알고리즘의 짝수 정렬 출력이 `outputHeight > outputWidth`인지 확인; 아니면(예: 1080×1081 → 1080×1080) 기존 Invalid / Unsupported 범주로 Per-item 제외(Crop / Pad / 늘리기 / Upscale / 여백 우회 없음, Non-portrait으로 재정의하지 않음, 새 안내 없음); 정렬 후 Portrait을 유지하는 인접 Raster(1080×1082, 1079×1080, 2160×2164)는 허용
- Audio Facts Preflight(ADR-048): Audio Track이 있으면 Format / Sample Rate / Channel Facts를 신뢰성 있게 검사할 수 있어야 하며 Facts가 모순되면 안 됨; 아니면 기존 Invalid / Unsupported 범주로 Per-item 제외(Audio 전용 안내 · Codec 이름 없음, Replace 기존 Clip 보존)
- Normalization Audio(ADR-048): Audio 없음 → 출력 Audio 없음(무음 합성 없음); AAC → Passthrough(Normalization 사유 아님); 알려진 non-AAC(LPCM / ALAC / APAC 등) → 네 번째 Normalization 사유 `audioTranscode`(유일한 사유 가능)로 AAC-LC 48 kHz, Mono 96 kbps / 2채널 이상 Stereo 128 kbps(2채널 초과는 명시적 Stereo Downmix); Export Audio 결정 아님
- 출력 Frame Duration 유도(ADR-048): 유효한 `minFrameDuration` → `max(minFrameDuration, 1/30)`; 없으면 유한하고 0보다 큰 Nominal Frame Rate로 `max(1 / nominalFrameRate, 1/30)`; 둘 다 없으면 `1/30`; 새 Normalization / 거부 사유 아님, 30 fps 초과 출력 없음 — ADR-048 Revision 1(2026-10-01): 정규화 Video 출력은 `t_k = k × outputFrameDuration`(`t_k < E`)의 모든 Target에 정확히 한 Frame을 가지며 새 Frame이 없는 Target은 가장 최근 Rendering Frame을 유지한다(보간 · 미래 Frame 없음, Audio 불변, `2d` Interval 허용 없음) — ADR-048 Revision 2(2026-10-02): 출력 Cadence는 정확한 Presentation-time Grid로 검증하며 짧은 마지막 Sample 때문에 30을 넘을 수 있는 `nominalFrameRate` / `sampleCount / duration`은 거부 조건이 아니다; 0 이하에 실제 Frame이 없으면 Typed Runtime 실패
- Aperture / Tone-map 경로 판정(ADR-049): Inspector가 Encoded Raster · Clean Aperture · Pixel Aspect · Full / Non-full 판정을 수집하고 Normalization 사유 다음에 경로를 정한다 — 사유 없음 → Fast-path Copy(Aperture 무관); 사유 + Full Aperture → ADR-045 §4 내장 Compositor 정규화; 사유 + Non-full + 신뢰성 있는 SDR Rec.709 → Geometry 전용 정규화(Crop · Padding · Aperture 밖 번짐 없음); 사유 + Non-full + HDR / Wide-color / SDR 미증명(또는 신뢰할 수 없는 Aperture 증거) → 기존 Invalid / Unsupported 범주로 Per-item 제외(새 안내 없음, Media Operation 없음, Replace 기존 Clip 보존)
- 여러 Description 합의와 Normalization Transform Eligibility(ADR-049 Revision 1): 사유가 있는 항목만 선택된 Video Track의 모든 관련 Video Format Description이 Aperture 상태 · Geometry · (Geometry 전용 경로에서) SDR Rec.709 증명에서 합의하고 Preferred Transform이 Translation · 1/4 회전 · Mirroring · 유한하고 0이 아닌 축 정렬 Scale로만 이루어진 가역 Mapping이어야 하며, 실패하면 기존 Invalid / Unsupported 범주로 Per-item 제외(새 안내 없음, Media Operation 없음); 사유 없는 항목은 Fast Path 유지
- Duration-eligible이지만 Phase-5-ready가 아닌 Source의 Normalization-required Import 준비 상태
- Project-owned Media Materialization
- 1080p-class / 30 fps / SDR Working Media(전체 Source 기준)
- Source Presentation Aspect Ratio와 Framing 가능 영역 보존
- Imported Clip 생성(`sourceKind = .imported`, `trimStart = 0`, `trimDuration = sourceDuration = Working Media Duration`, `framing = nil`)
- 공통 Media Commit Recovery 적용
- Phase 5 Select Clips / Add / Replace 세 경로가 같은 Eligibility Rule과 같은 Normalization 경로를 사용
- Normalization-required Import Presentation(ADR-042 Revision 4): 자동 진입, Blocking Preparation Sheet `영상을 준비하고 있어요` / `잠시만 기다려주세요.` + 가시적 Progress + `2/5` 위치 + `취소`, 전부 Phase-5-ready이면 Sheet 없음, 성공 시 자동 Dismiss + 통합 제외 안내 1회, 취소 / Runtime 실패(`영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` / `다시 시도` / `취소`) / Storage 부족(`저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`)의 Cleanup과 무변경 보장, Preflight 판별 Invalid Media Per-item 제외(`일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`), 복합 제외 안내(`일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`)
- 기존 Multi-select Session(Select Clips / Add)의 Per-item Duration Filtering(ADR-042 Revision 3): Duration-ineligible 항목(1.0초 미만 / 5.0초 초과)만 Transaction 전에 제외하고 통합 안내 1회 표시, Duration-eligible 항목(Phase-5-ready + Normalization-required 혼재 가능)은 Accepted Set으로 계속, Accepted Set의 Preparation / Commit은 Atomic(실패 시 부분 Mutation 없음), 전부 Ineligible이면 무변경 + 통합 안내

## Explicitly Excluded

- 5초 초과 Photos Source의 Import(ADR-042)
- MP4 / ISO BMFF / 기타 non-QuickTime / Unknown Container Source의 Import, MP4 → QuickTime Remux, Passthrough / 임의 Container 변환, Container 변환 안내 / 옵션, 사용자 선택 출력 Container(ADR-044)
- ProRes / ProRes RAW / Motion JPEG / 기타 / Unknown Video Codec Source의 Import 또는 Transcode, Codec 변환 옵션, Codec별 안내 문구, Capture Codec 설정 UI(ADR-046)
- Non-portrait Presentation(Landscape / Square) Photos Source의 Import / Normalization / Crop-to-portrait / Padding / Rotation 안내 / 변환 옵션 / Transform Bake / Framing 준비(ADR-043 Revision 1)
- Long-source Segment Selection / Import Editing State / Segment Selection UI(ADR-042)
- Source Reference(Photos Asset Identity, App-owned 원본 복사본) 유지(ADR-042)
- 원본 전체 범위 Re-trim(ADR-042)
- Full Trim UX 완성
- Advanced Crop
- Fit Layout
- Blur Background
- 새로운 별도의 Multi-selection Import 기능(Phase 5 Select Clips / Editor Add의 기존 Multi-select Session은 그대로 유지되며 사라지지 않는다. Duration-ineligible 항목의 Per-item 제외와 Accepted Set Atomicity는 ADR-042 Revision 3을 따르며, Duration 외 Invalid Media 범주에 대한 부분 성공 정책은 별도 승인 없이 도입하지 않는다.)

## Decision Gate Before Implementation

### Accepted Direction — ADR-022 / ADR-042 / ADR-043 / ADR-044 / ADR-046 / ADR-047 / ADR-048 / ADR-049

다음 방향은 이미 Accepted이며 Phase 6 Definition of Ready에서 확인한다.

- Photos Source Eligibility `1.0s <= entire source duration <= 5.0s`(양 끝 포함, ADR-042 사용자 승인)
- Portrait Presentation Source만 Import 허용 — preferredTransform 적용 후 `presentationHeight > presentationWidth`만 Eligible, Landscape / Square(Non-portrait Presentation)는 Preflight Per-item 제외, Media Operation 없음(ADR-043 + Revision 1 사용자 승인)
- 실제 Container가 QuickTime Movie인 Source만 Import 허용(H.264 / HEVC), 확장자 비권위, MP4 / 기타 / Unknown Container는 Preflight Per-item 제외 + Remux 없음(ADR-044 사용자 승인)
- Video Codec Family H.264(`avc1` / `avc3`) / HEVC(`hvc1` / `hev1`)만 Import 허용, 그 밖(ProRes / ProRes RAW / MJPEG / 기타 / Unknown)은 Preflight Per-item 제외 + Transcode 없음; Mellow 직접 촬영은 QuickTime `.mov` · H.264 · SDR을 명시 요청(ADR-046 사용자 승인)
- SDR / HDR / Dolby Vision Source Import 허용 — **ADR-049(2026-10-01):** 단, Normalization이 필요한 Non-full Clean Aperture Source 중 HDR / Wide-color / SDR 미증명 항목은 Preflight에서 기존 Invalid / Unsupported 범주로 제외
- 4K / High-resolution Source Import 허용
- HDR / Dolby Vision → SDR Working Media — **ADR-049(2026-10-01):** Tone-mapping은 Full-aperture Source에 대한 ADR-045 §4 내장 Compositor 경로만 사용(Custom Compositor Pre-conversion은 대체로 승인되지 않음)
- Working Media 30 fps 및 1080p-class Target
- Photos Source 원본 보존
- Project Fill + Crop을 Normalization에 bake-in하지 않음
- Source Presentation Aspect Ratio와 이후 Framing 가능한 유효 영역 보존
- Segment Selection 없음, Source Reference 없음, 원본 범위 Re-trim 없음 (ADR-042)
- Working Media Raster는 절대 Upscale하지 않음 — `scale = min(1.0, 1080 / width, 1920 / height)`, 각 변 짝수 내림, 최소 출력 크기 없음(ADR-047 사용자 승인); Render Geometry(ADR-047 Revision 1, 2026-10-01 사용자 승인): 전체 Presentation Frame을 정확한 짝수 Raster에 Render, Crop · Padding · Letterbox · Pillarbox 없음, 짝수 정렬 나머지는 영향받는 변당 최대 1 출력 Pixel의 축별 Parity Resample(일반 Stretch · 사용자 옵션 아님)
- Normalization 도중 Process 종료 시 Resume 없음 — Durable Resumable Operation ID / Checkpoint / Background Continuation 없음, Workspace UUID는 Ephemeral, 다음 시작의 STEP 12B Workspace Sweep이 정리, 사용자는 Import를 다시 시작(ADR-047 사용자 승인)
- Normalization Audio — Audio 없음은 Audio 없는 출력, AAC는 Passthrough, 알려진 non-AAC는 `audioTranscode` 사유로 AAC-LC 48 kHz Mono 96 kbps / Stereo 128 kbps(2채널 초과 명시적 Downmix), 알 수 없거나 모순된 Audio Facts는 Preflight Invalid / Unsupported 거부(ADR-048 사용자 승인)
- Working-raster Feasibility — ADR-043 Orientation 판정은 그대로, 짝수 정렬 후 출력이 Portrait이 아니면(1080×1081 → 1080×1080) Preflight에서 기존 Invalid / Unsupported 범주로 거부, Plan Builder에 도달하지 않음(ADR-048 사용자 승인)
- Cadence Fallback — `minFrameDuration` 우선, 없으면 Nominal Frame Rate, 둘 다 없으면 30 fps, 항상 ≤ 30 fps(ADR-048 사용자 승인)
- Cadence Grid와 Frame Hold — 정규화 Video 출력은 0에서 시작하는 `outputFrameDuration` Grid의 모든 Target(`t_k < E`)에 정확히 한 Frame, Target 이하의 가장 최근 Rendering Frame 선택 · 새 Frame이 없으면 유지 · 미래 Frame / 보간 / Blend 없음, 첫 Target 이하에 Frame이 없으면 안전 실패, Session은 `E`에서 종료, Audio 불변, 엄격한 Cadence Validator 유지(ADR-048 Revision 1 사용자 승인)
- Exact Cadence Validation과 Leading-Gap Failure — 계획 Cadence(`d ≤` 30 fps) · 실제 Sample Cadence(0 시작 정확한 Grid, 모든 인접 간격 정확히 `d`, 정확한 `E`에서 끝나는 짧은 마지막 Sample 허용) · 평균 / Metadata Rate(진단용)를 구별하고, 평균 Rate만으로 거부하지 않으며, 0 이하에 실제 Frame이 없는 Source는 Typed Runtime 실패(검은 Lead-in · 미래 Frame 당김 · 새 Preflight 범주 · Copy 없음)(ADR-048 Revision 2 사용자 승인)
- Clean-aperture 정규화 경계 — 사유 없음은 Aperture 무관 Fast Path, 사유 + Full Aperture는 내장 Compositor, 사유 + Non-full + 신뢰성 있는 SDR Rec.709(긍정적 709 / 709 / 709, HLG / PQ / Rec.2020 / Dolby Vision 없음, 10-bit 가능)는 Geometry 전용 정규화, 사유 + Non-full + HDR / Wide-color / SDR 미증명은 Preflight 기존 Invalid / Unsupported 거부; Clean Aperture는 새 Normalization 사유가 아니며 새 Copy 없음(ADR-049 사용자 승인)
- 여러 Description 합의와 Normalization Transform 경계 — 첫 번째 Description만으로 경로를 고르지 않으며, 축 정렬 Scale은 허용하고 Shear · 임의 각도 회전 · 비유한 · 비가역 Transform은 사유가 있을 때 기존 범주로 거부, 두 Normalization Engine에 공통, Fast Path 불변(ADR-049 Revision 1 사용자 승인)

### Technical Gate — Resolved by ADR-045 (2026-09-18, Final Device Gate PASS)

**상태: Resolved / PASS.** Technical Device Spike(iPhone 12 테스트 기기, Evidence Branch `spike/06-media-technical-gate` @ `04d836127ddb040676a7bec2972836a331d95fe7`, main에 병합하지 않음)로 다섯 시나리오가 PASS했다: 4K30 SDR Raster Normalization, 1080p60 → ≤ 30 fps Normalization, 결정적 35% Cancellation Cleanup, SDR H.264 QuickTime Fast-path Copy, HEVC Main10 HLG Rec.2020 Dolby Vision → H.264 8-bit Rec.709(사용자 A/B PASS). 요약 · 해시는 ADR-045에만 기록하며 Raw Media / JSON / Screenshot은 저장소에 넣지 않는다. **이 PASS는 Phase 6 Production 구현 완료가 아니다** — Production Pipeline, Per-item Filtering, Preparation Presentation은 아래 Implementation Tasks대로 여전히 구현 대상이다.

ADR-045로 확정된 항목(Working Media = QuickTime `.mov` · H.264 High 8-bit · Rec.709 / 709 / 709 Video Range · 1080p-class Portrait Bounding Box(Scale-down만, Crop / Pad 없음, 짝수 내림) · ≤ 30 fps(`max(minFrameDuration, 1/30)`) · Transform Bake + Identity 출력 · AAC Passthrough; Tone-mapping = `AVAssetReaderVideoCompositionOutput` + `AVMutableVideoComposition` Rec.709 Working Color Space + `AVAssetWriter`; 공개 메타데이터는 형식 / HDR 신호 제거만 증명하고 Tone-curve 품질은 기기 A/B가 Acceptance Evidence; `preferredItemEncoding .current`는 HEVC / HDR 원본 Preflight 도달의 필수 전제; AVE 단독은 HDR 신호 아님; SDR Output Contract는 Normalization 출력에만 적용; 출력 Duration 허용 `source <= output <= source + 1/30 s`; Partial Output Cleanup은 생성 Operation 책임; Idempotent Cancellation Token + 완료 후 취소도 Publish 금지; Source Byte / mtime 불변 확인). — **ADR-048(2026-09-30):** AAC Passthrough는 AAC Source에만 적용되고 알려진 non-AAC Audio는 `audioTranscode` 사유로 AAC-LC 48 kHz Mono 96 kbps / Stereo 128 kbps로 변환되며, `minFrameDuration`이 없으면 Nominal Frame Rate, 둘 다 없으면 `1/30`을 사용한다.

**Production 구현 대상 Abstraction(ADR-045 §11, Spike 코드 Rename / Copy 금지):** `ImportPreflightClassifier`(+ `ImportSourceInspector` Facts), `WorkingMediaNormalizer`, `SDRWorkingMediaContract`. **이관할 Production Test:** Duration 경계 · Orientation 6 Case + 혼합 · Container 7 Case · HDR Trigger Matrix + 709 HEVC Fast Path · Raster 짝수 내림 / No-upscale · frameDuration Ceiling · SDR Contract Matrix · Cancellation Token Idempotency / 완료 후 취소 / Partial Cleanup Idempotency · Duration 허용 범위 경계 · `.current` 불변조건. **Spike에서 복사하지 않을 설계:** 진행률 UI-state Race(Result가 최종값 전달), Session UUID Identity(안정 Clip / Media Identity), Non-Sendable Converter의 `Task.detached` 캡처, 실패 경로 Cleanup Evidence 누락, 암묵적 Test Storage Directory, 복원 출력의 Classifier 문자열을 Verdict로 사용.

### Pending Technical Gate

실제 Phase 6 Normalization Pipeline 구현 전에 다음 항목을 사용자 승인으로 확정해야 한다(ADR-045 이후 남은 항목).

- ~~Working Media Codec~~ — Resolved by ADR-045(H.264 High 8-bit)
- ~~Working Media Container(출력)~~ — Resolved by ADR-045(QuickTime `.mov`; Source Container Eligibility는 ADR-044)
- ~~정확한 SDR Color Profile / Tagging~~ — Resolved by ADR-045(Rec.709 / 709 / 709 Video Range, HDR 신호 없음)
- ~~Low-resolution Source Upscaling Policy(ADR-045: Scale-down Rule만 확정, Upscale 여부 Pending)~~ — Resolved by ADR-047(2026-09-18): 절대 Upscale하지 않음, `scale = min(1.0, 1080 / width, 1920 / height)`, 짝수 내림
- ~~1080p-class Working Media의 정확한 Raster Dimension Rule~~ — Resolved by ADR-045(1080p-class Bounding Box, 짝수 내림, Crop / Pad 없음)
- ~~5초 이하 전체 Source, Picker Transient 복사본, Staging, Normalization Intermediate / Output, Project-owned Working Media와 Recovery-safe Overlap을 반영한 Import Storage Estimate Formula~~ — **승인 Gate로서 Resolved(2026-11-23 문서 대조):** Formula는 ADR-050 050-A / 050-B / 050-C(2026-10-02)와 050-C 실행 경계 승인(2026-10-06)으로 승인되어 구현 · 연결되었고(`50fc45f` · `f61e66b` · `a38817d`) "Picker Transient 복사본"은 OC-5 Option A(2026-11-23)로 정의되었다; 아래 날짜별 기록의 "연결 없음"은 작성 시점의 상태다. 남은 것은 승인이 아니라 검증(ADR-050 필수 Integration Gate, iPhone 12 Peak Additional Storage 측정)이며 Exit Criteria에서 추적한다. — **ADR-050 부분 승인(2026-10-02):** Import 계산 정책(050-A Output Estimate, 050-B Metadata Estimate, 050-C Volume별 계산 · 256 MiB Import Reserve · Fail-closed)은 Accepted이며 Step 5B 순수 `ImportStorageEstimator`로 구현되었다(연결 없음); 검사 경계 연결, Phase 5 Admission 변경, Integration Gate는 Pending. — 2026-10-06: 050-C 검사 경계(C0 / C0a / C1 / C2 / C3 / CR)와 부족 안내가 Accepted되어 Select Clips · Editor Add / Replace에 연결 구현되었다(`50fc45f` · `f61e66b` · `a38817d`); 선택 흐름의 복사 Admission은 C0 / C0a로 바뀌었고 Phase 5 최종 Guard의 퇴역 시점은 미결이다. Integration Gate는 여전히 Pending이다.
- ~~Photos Import / Normalization에 필요한 Safety Reserve 정책~~ — **승인 Gate로서 Resolved(2026-11-23 문서 대조):** ADR-050 OC-2 — **ADR-050 부분 승인(2026-10-02):** 268,435,456 B(256 MiB) Import 전용 Reserve Accepted(측정되지 않은 위험을 덮는다고 보장하지 않음). Reserve의 합리성 판단은 Exit Criteria의 저장 공간 측정에 남는다.
- ~~Import Durable Operation Identity / Recovery 깊이(ADR-020 Boundary C / E / F 중 Relaunch에서 재개하는 범위)와 ADR-039 STEP 12B Orphan / Workspace Predicate의 확장 방식~~ — Resolved by ADR-047(2026-09-18): Relaunch에서 재개하는 범위 없음(No Resume), Predicate 확장 없음, 기존 Workspace Sweep 재사용
- ~~non-AAC Source Audio 처리(ADR-045 §3은 AAC Passthrough만 정의)~~ — Resolved by ADR-048(2026-09-30): `audioTranscode` → AAC-LC 48 kHz Mono 96 kbps / Stereo 128 kbps; 알 수 없거나 모순된 Audio Facts는 Preflight 거부
- ~~짝수 정렬 후 Portrait이 아닌 Working Raster(근사 정사각형 Portrait Source)~~ — Resolved by ADR-048(2026-09-30): Preflight Working-raster Feasibility 거부(기존 Invalid / Unsupported 범주)
- ~~`minFrameDuration` 부재 시 출력 Frame Duration~~ — Resolved by ADR-048(2026-09-30): Nominal Frame Rate Fallback, 둘 다 없으면 30 fps
- ~~Source Frame Timing이 출력 Grid와 맞지 않을 때의 정규화 Video Sample Timing(실제 iPhone 촬영본의 `21/600` Interval에서 내장 Composition 출력이 Grid 지점 하나를 내보내지 않음)~~ — Resolved by ADR-048 Revision 1(2026-10-01): Cadence Grid와 Frame Hold
- ~~짧은 마지막 Sample로 평균 / Metadata Frame Rate가 30.5를 넘는 정확한 Grid 출력의 유효성과 앞쪽 빈 Video 구간 처리~~ — Resolved by ADR-048 Revision 2(2026-10-02): 정확한 Grid가 권위 있는 증거, 평균 Rate는 진단용; 앞쪽 빈 구간은 Typed Runtime 실패
- ~~정확한 1.0초 / 5.0초 Product 경계에 대한 AVFoundation Duration 비교 정책(현재 5초 상한의 1-frame Quantization 허용치 / Clamp는 구현 세부사항이며 Product 경계를 재정의하지 않는다 — 검증 방식만 결정)~~ — Resolved by ADR-042 + ADR-045 §1 / §11: Source Eligibility는 정확히 `1.0 s ≤ source duration ≤ 5.0 s`(양 끝 포함)이며 정확한 Rational(`MediaTime`) 비교로 판정하고 Frame 기반 허용치를 적용하지 않는다(ADR-045 §7의 출력 Duration 허용 범위 `source <= output <= source + 1/30 s`는 Normalization 출력 Validation 규칙이며 Source Eligibility와 별개다).
- ~~Phase-5-ready 경계를 벗어나는 항목별 Normalization 처리 범위(Portrait Presentation Source에 한함 — Non-portrait(Landscape / Square)은 ADR-043 Revision 1로 Preflight 제외가 확정되어 Re-encode / Transform 보존 Copy 질문이 사라졌다)~~ — **Resolved(2026-11-23 문서 대조):** Fast Path와 Normalization의 경계 · 사유는 ADR-045 §2 / §3, Raster는 ADR-047(+ Revision 1), Audio · Working-raster Feasibility · Cadence와 사유 순서(HDR → Frame Rate → Raster → Audio Transcode)는 ADR-048(+ Revision 1 / 2), 경로 판정(Fast Path / 내장 Compositor / SDR Geometry / Preflight 거부)은 ADR-049(+ Revision 1)가 정했다. 구현은 `75c2cb9`(Step 4A) · `da1f337`(Step 4B)이며 기기 증거는 `HDR-1` 검증(위 상태표), 기록 §13 K1, §16 AF, §22 K2 · A2다. 이 항목에 취소선이 없던 것은 갱신 누락이다.
- Preparation의 구체적 Export Session / Cancellation API 조합, Implementation-specific Aggregate Progress 계산, `다시 시도`의 Source-handle 유지 메커니즘, Filesystem Free-space API와 Race 처리(관찰 가능한 UX / Cleanup / 무변경 보장은 ADR-042 Revision 4로 확정) (2026-10-06 갱신: Aggregate Progress 계산은 ADR-050 050-D D7b 5항으로 결정.) — **2026-11-23 문서 대조: 이 항목을 아래 네 항목으로 나눈다.**
  - ~~Preparation의 Reader / Writer와 Cancellation API 조합~~ — Resolved by ADR-045 §8(Idempotent Cancellation Token, `cancelReading` / `cancelWriting`, 만든 Operation의 Partial Output 즉시 제거); 구현 `da1f337`; 기기 증거 기록 §22.4 CR-K2(취소 뒤 임시 File 제거), §6 D1-3.
  - ~~Aggregate Progress 계산~~ — Resolved by ADR-050 050-D D7b 5항(2026-10-06); 구현 `f61e66b` · `a38817d`; 기기 증거 기록 §17 PS(`1/5` → `2/5`, 측정된 채움 0.200).
  - ~~`다시 시도`의 Source-handle 유지 메커니즘~~ — Resolved by ADR-050 050-D D7a(2026-10-05: Rollback-to-Workspace, 보존 Source로 같은 Set Retry)와 D7b 1항(Retry 거부 안내); 구현 `eb46613` · `d910c68` · `557a08d`, 연결 `f61e66b` · `a38817d`; 기기 증거 기록 §20.7, §21(주입된 실패).
  - **Filesystem Free-space API · 신선도 · Race 처리 — 미결(Pending 유지).** 현재 코드는 `volumeAvailableCapacityForImportantUsage`를 읽는다. ADR-050 050-C는 이 값을 "현재 코드가 읽는 값을 설명할 뿐 용량 API의 선택이나 신선도 보장으로 승인된 것이 아니다"라고 적고, 050-C 실행 경계 승인은 "새 용량 API를 고르지 않으며 그 신선도가 증명되었다고 말하지 않는다"고 적는다. 정해지지 않은 것: (1) 이 API를 Import 용량 읽기로 승인할지, (2) 읽은 값의 신선도와 Purgeable 공간 동작을 어떻게 다룰지, (3) 검사와 쓰기 사이의 Race를 현재의 Runtime 쓰기 실패 처리(R4 §3, OC-6 Option 2)만으로 충분하다고 볼지. 소유자 정책 결정이며 Exit Criteria의 "Phase 6 Technical Gate가 충족"에 걸려 있다. — **2026-11-24: 소유자 결정으로 Resolved(ADR-050 050-C "Capacity Lookup 결정").** 여섯 경계 모두 기존 대상 Volume의 `volumeAvailableCapacityForImportantUsage`를 읽고, 매 조회 직전에 URL의 Cache된 값을 무효화한 뒤 같은 URL에서 읽으며, 읽을 수 없는 값은 계속 거부한다. Race는 따로 막지 않고 기존 Runtime 쓰기 실패 처리(R4 §3, OC-6 Option 2)로 다루며 검사는 공간을 예약하지 않는다. OS의 갱신 주기와 실제 Purgeable 공간 동작은 미검증이다. 실제 기기의 C0a, Runtime Disk Full, 공간 확보 뒤 Retry는 계속 열려 있다. Phase 6은 In Progress / Needs Device Test로 남는다.

이 Gate가 해결되지 않으면 실제 Normalization 구현을 시작하지 않는다. — **명확화(2026-11-23 문서 대조):** 이 문장은 작성 시점(구현 전)의 조건이다. 실제 Normalization은 ADR-045 / ADR-047 / ADR-048 / ADR-049로 위 항목들이 해결된 뒤 구현되었고(`75c2cb9` · `da1f337`) 사용자 흐름에 연결되었다(`f61e66b` · `a38817d`). 지금 남은 미결 항목(Free-space API · 신선도 · Race 처리)은 구현 시작 조건이 아니라 Exit Criteria의 Technical Gate 충족 여부로 추적한다.

Technical Device Spike(2026-09-18, iPhone 12 테스트 기기)의 기기 Gate는 모두 해결되었다(ADR-045): Mid-run Cancellation + Partial File Cleanup PASS, HDR / Dolby Vision → SDR PASS. MP4 → QuickTime Passthrough Remux 기기 Test는 ADR-044로 제거되었고(Spike의 Remux 경로는 일회용 진단 코드로 제거됨), Landscape / Square 변환 Test는 ADR-043으로 요구되지 않는다.

1080p-class를 Project Output Canvas로 미리 Crop하거나 저해상도 Source를 확대한다는 의미로 해석하지 않는다. — **ADR-047(2026-09-18):** Raster Formula는 `scale = min(1.0, 1080 / width, 1920 / height)` + 각 변 짝수 내림이며 Upscale은 절대 하지 않는다(720×1280 → 720×1280, 1080×1440 → 1080×1440, 1080×1920 → 1080×1920, 2160×3840 → 1080×1920).

Working Media Codec / Container는 Phase 9의 Export Codec / Container와 별개의 Decision일 수 있다.

Tone-mapping 구현 방법은 ADR-045로 확정되었다(AVFoundation Compositor의 Rec.709 Working Color Space; 품질은 기기 A/B가 Acceptance Evidence).

Import Storage Estimate는 5초 이하 전체 Source와 승인된 Pipeline이 Operation lifetime에 추가로 요구하는 Peak Storage를 기준으로 한다. System PhotosPicker는 Photos Read 권한 없이 선택 File 전체를 Mellow 임시 영역으로 전송하므로 그 Transient 복사본은 Peak에 포함하되 Commit 이후 보관하지 않는다. — **명확화(2026-11-23, 소유자 승인 — ADR-050 OC-5 Option A, Phase 6 V1):** 이 문서의 "Picker Transient 복사본"은 Mellow 소유 Transfer 복사본(`tmp/ProjectMediaTransfer` → 같은 Volume Rename → Operation Workspace)이며 C0에서 Source Logical 크기로 한 번 계산하고 성공한 Rename 뒤에는 다시 계산하지 않는다. System Provider File의 위치 · Volume · 해제 시점 · Block 공유 · 재Encoding 여부는 관측되지 않은 미지 사항이며 Estimate에 넣지 않는다.

### Re-trim / Source Reference — Resolved by ADR-042

이전의 "Materialized Segment 내부 Re-trim vs Source Reference 유지 원본 전체 범위 Re-trim" Decision Gate는 ADR-042로 해소되었다. Imported Clip의 Re-trim(Phase 7)은 받아들여진 Project-owned Clip Media 범위 안에서만 가능하며 Source Reference를 유지하지 않는다.

### Structural UX Gate for Normalization-required Import — Resolved by ADR-042 Revision 4 (2026-09-17)

Segment Selection Structural UX Gate는 ADR-042로 제거되었고, 남은 Normalization-required Import Presentation은 ADR-042 Revision 4로 모두 확정되어 이 Gate는 **해결**되었다. 승인된 계약(정확한 Copy는 ADR-042 Revision 4 / DESIGN 15절 참조):

- **자동 진입 + Blocking Preparation Sheet:** Accepted Set에 Normalization-required 항목이 있으면 선택 / Filtering 직후 확인 화면 없이 자동 시작, Sheet `영상을 준비하고 있어요` / `잠시만 기다려주세요.`, 가시적 Progress, 다중 항목은 `2/5` 형태의 현재 위치, `취소` Button; 전부 Phase-5-ready이면 Sheet 없음; 성공 시 자동 Dismiss → Project 생성 / Add / Replace 완료 → 사전 제외가 있었다면 통합 제외 안내 1회; 별도 성공 Alert 없음. Select Clips / Add / Replace 세 경로 동일 구조.
- **취소:** Operation 취소, 임시 / 부분 생성 후보 파일 전부 제거, Select Clips 미생성 / Add · Replace 무변경(기존 Clip 보존), 부분 Metadata / Media 없음, 제외 성공 안내 없음, 사전 Operation UI 복귀.
- **Runtime 실패:** Operation 실패(Per-item 제외 아님), Accepted Set Atomicity, 부분 집합 미Commit, 파일 정리, 무변경, `영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` + Primary `다시 시도`(Source Handle이 Live Session에서 유효할 때 같은 Accepted Set 재시도) + Secondary `취소`; Source 접근 무효 시 Mutation 없이 안전 실패, Broad Photos 권한 없음.
- **Storage 부족 Preflight:** Media 생성 전 Estimate + Reserve 검사, 부족하면 Media / Project 무변경(Replace 기존 Clip 보존), `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`; Settings Deep Link 없음(Formula / Reserve / API / Race는 Technical Gate).
- **Preflight 판별 Invalid Media:** Malformed / Unreadable / Unsupported로 신뢰성 있게 분류되는 항목만 Per-item 제외, 나머지 계속, 전부 제외 시 미생성 / 무변경, Replace 후보 거부 시 기존 Clip 보존, `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`; 단일 항목 / Replace 후보는 `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.`(ADR-044 Revision 1); Preparation 중 발견된 실패는 Runtime 실패 정책.
- **통합 안내 우선순위:** 완료된 Operation당 최대 1회 — Duration만 → Revision 3 안내, Invalid만 → `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`, 둘 다 → `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`; 항목 개수 없음; 취소 / 실패가 제외 성공 안내보다 우선.
- 5초 초과 Source 거부 Copy(`영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`)는 유지하며 이 Gate에서 다시 결정하지 않는다.
- 1.0초 미만 Source 거부의 개별 안내 Copy — **Resolved by ADR-042 Revision 2(2026-09-17):** `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`, Above-maximum 안내와 별개, 단일 항목 선택과 Replace에 사용.
- Photos Source Video Codec Eligibility 및 Mellow Capture Codec — **Resolved by ADR-046(2026-09-18):** Import는 H.264 / HEVC Family만(Unknown 포함 그 밖은 Preflight Unsupported, 기존 Invalid / Unsupported Copy), Codec Family는 Normalization 사유 아님, Preflight 순서에 Codec 단계(Container 다음 · Orientation 이전) 삽입; Mellow 촬영은 H.264 QuickTime SDR을 명시 요청하고 불가 시 안전 실패(Fallback 없음).
- Photos Source Container Eligibility — **Resolved by ADR-044(2026-09-18):** 실제 QuickTime Movie Container만 허용(H.264 / HEVC), 확장자 비권위, MP4 / 기타 / Unknown은 기존 Preflight Invalid / Unsupported 범주로 Per-item 제외(`일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`, 복합 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`), Remux / Container 변환 없음.
- 단일 후보 선택 / Replace 후보의 Unsupported-media 안내 — **Resolved by ADR-044 Revision 1(2026-09-18):** 정확히 `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.`(MP4 전용 문구 없음; 다중 선택 통합 안내와 구분), Replace 후보 거부 + 기존 Clip · Media · Metadata · 순서 · Slot 보존, Copy / Materialize / Normalize / Persist / 부분 교체 없음.
- 다중 선택의 Duration-ineligible 항목 처리 — **Resolved by ADR-042 Revision 3(2026-09-17):** Per-item Filtering + 하나의 통합 안내(1.0초 미만만 제외 `짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.`; 5.0초 초과만 제외 `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.`; 둘 다 제외 `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.`), 항목 개수 표현 없음, 전부 Ineligible이면 무변경 + 통합 안내, Select Clips / Add 동일. Duration 외 Invalid Media(Malformed / Unreadable / Unsupported)가 섞인 다중 선택의 처리 / 안내 — **Resolved by ADR-042 Revision 4:** Preflight 판별 항목 Per-item 제외 + `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`, 복합 사유 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`.

- Landscape / Square(Non-portrait Presentation) Photos Source 처리 — **Resolved by ADR-043 + Revision 1(2026-09-18):** `presentationHeight > presentationWidth`만 Eligible, V1 미지원 Non-portrait은 Preflight Per-item 제외 + Portrait 항목 계속, Non-portrait만 제외 시 `일부 영상이 제외되었어요` / `세로 형식이 아닌 영상은 추가할 수 없어요.`, 단일 후보 / Replace 후보 Non-portrait은 `지원하지 않는 영상이에요` / `세로 영상을 선택해주세요.` 거부 + 기존 Clip 보존, 복합 사유는 기존 통합 안내; Square Open Question 없음.

이 Gate는 Full Trim UX를 Phase 6으로 옮기거나 Working Media Technical Pending을 확정하지 않는다.

## Implementation Tasks

1. 기존 PhotosPicker 기반 Video Selection(`PhotosVideoSelector`, Broad Photos Read Permission 없음)을 재사용한다.
2. 선택 항목마다 전체 Source Duration Eligibility(`1.0s <= duration <= 5.0s`, 양 끝 포함)를 먼저 검사한다. 단일 항목 선택과 Replace(단일 후보)에서 5.0초 초과는 기존 `.tooLong` 거부(`영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`)로, 1.0초 미만은 새 Below-minimum 거부(`영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`, ADR-042 Revision 2)로 종료하며(Select Clips / Add / Replace 세 경로 동일 Copy, Materialize / Normalize / Persist / Append / Replace / 부분 Commit 없음) Validation 결과 모델이 최소한 Below-minimum / Above-maximum / Normalization 필요 / Invalid Media를 구분하게 한다. Normalization은 이 검사를 통과한 Source에만 적용한다.
3. Source Video Duration, Display Transform, Resolution, Frame Rate, Color / Dynamic Range를 읽는다.
4. SDR / HDR / Dolby Vision, 4K / High-resolution 및 Project Aspect와 다른 Portrait Presentation Source(5초 이하)를 정상적으로 다룰 수 있게 한다. Non-portrait Presentation Source(Landscape / Square, ADR-043 Revision 1)는 Preflight에서 Per-item 제외하며 어떤 Media Operation도 시작하지 않는다.
5. Duration-eligible이지만 Phase-5-ready가 아닌 Source를 위한 Normalization-required Import 상태를 준비한다(Segment Selection 없음).
6. Add Clip 확정 후 공통 Media Commit Lifecycle을 시작하며 Operation Workspace(Ephemeral UUID, ADR-047: Durable Resumable Operation ID 없음)에서 Source Ownership과 Staging Write 완료 상태를 추적한 뒤 Source / Staged Media를 검증한다.
7. 검증된 Portrait Source / Staged Media 전체에서 승인된 Technical Gate를 적용하여 1080p-class / 30 fps / SDR Working Media를 생성하고 Project Crop을 bake-in하지 않으며 Source Presentation Transform과 Framing 가능 영역을 보존한다. 출력 Raster는 ADR-047의 규칙을 따른다: `scale = min(1.0, 1080 / width, 1920 / height)`, 각 변 짝수 내림, 절대 Upscale 없음(720×1280 / 1080×1440 / 1080×1920은 그대로, 2160×3840 → 1080×1920), HDR / >30 fps 사유로 정규화되는 저해상도 Source도 크기 유지. Render는 ADR-047 Revision 1을 따른다: Source Presentation Frame 전체를 계획된 정확한 짝수 Raster에 담고 Crop · Padding을 하지 않으며, 짝수 정렬 나머지(영향받는 변당 최대 1 출력 Pixel)는 가로 · 세로축 독립 Resample로만 처리한다. 짝수 정렬 후 Portrait이 아닌 Raster는 Preflight의 Working-raster Feasibility에서 이미 제외되어 이 단계에 도달하지 않는다(ADR-048).
8. 30 fps 초과 Source를 포함하여 Working Media를 30 fps 기준으로 정규화하고 Source FPS를 Photos 원본에서 변경하지 않으며 VFR 변환 구현은 승인된 기준을 따른다. 출력 Frame Duration은 ADR-048을 따른다: 유효한 `minFrameDuration` → `max(minFrameDuration, 1/30)`, 없으면 유한하고 0보다 큰 Nominal Frame Rate로 `max(1 / nominalFrameRate, 1/30)`, 둘 다 없으면 `1/30`(24 fps / 29.97 fps는 유지, 59.94 / 60 fps는 30 fps로 제한, 30 fps 초과 출력 없음). 출력 Video Sample Timing은 ADR-048 Revision 1을 따른다: `t_k = k × outputFrameDuration`(`t_k < E`)의 모든 Target에 정확히 한 Frame, 새 Frame이 없는 Target은 가장 최근 Rendering Frame을 유지한다.
9. Photos 원본을 변경하지 않는다.
10. Normalized Output의 SDR 해석, 30 fps, 승인된 1080p-class Target, Orientation 및 Framing 영역 보존, Duration(Working Media가 `0 < effectiveClipDuration <= 5 seconds` Domain Invariant를 만족하고 Source Eligibility 1.0–5.0초와 일관됨; ~~경계 비교 정책은 Technical Gate~~ — Source Eligibility 경계는 ADR-042 + ADR-045 §1 / §11의 정확한 Rational 비교이며 허용치 없음, 출력 Duration은 ADR-045 §7 허용 범위)을 Final Validation하고 명백한 변환 실패를 거부한 뒤 안전한 Materialization 및 Project 유효성 확인 후 Metadata를 Persist하여 Committed Clip만 UI에 추가한다. ADR-048 Revision 2에 따라 30 fps는 정확한 Presentation-time Grid로 검증하며 평균 / Metadata Frame Rate는 거부 조건이 아니다.
11. Import 취소 또는 실패 시 Ownership과 Recovery Classification을 확인하여 Discardable Temporary Artifact만 정리한다.
12. Import 실패 시 Project에 깨진 Clip Metadata를 남기지 않는다.
13. Normalization 실패 시 Live Process 안에서는 Valid Source / Staging을 보존하여 `다시 시도`가 같은 Accepted Set을 재시도할 수 있게 하고 Incomplete Derived Output을 Final Media로 취급하지 않는다(ADR-047: Relaunch 이후에는 아무것도 보존 · 재개하지 않으며 Operation Workspace 전체가 시작 시 Sweep 대상이다).
14. ~~Materialization 이후 Metadata Persistence 실패 시 Recoverable Operation을 보존하여 Relaunch에서 Metadata Commit을 재개한다(ADR-039 STEP 12B Predicate 확장 포함).~~ — **ADR-047(2026-09-18)로 대체:** Materialization 이후 Metadata Persistence가 실패하면 Live Process 안에서 Operation 실패로 Rollback(Materialize된 파일 제거, Project 무변경)하며 Relaunch 재개는 없다. Process 종료로 Row 없이 남은 Project-owned 파일은 기존 STEP 12B Orphan Recovery(Row 없는 Directory / Durable 참조 없는 Media 제거)가 정리하고 Predicate는 확장하지 않는다. — **ADR-050 분류 규칙 승인(2026-10-02)에 따른 개정:** Save가 성공한 뒤의 Read-back 실패 · 불일치는 Commit 전 실패가 아니라 "Commit됨 · 확인 안 됨"이며 참조 가능 Media를 보존하고 Rollback하지 않는다; Save 오류는 다시 읽은 상태로 분류한다(ADR-050 050-D D8.0). 순수 분류기만 구현되었고 현재 Production 코드는 아직 이 문구의 이전 동작이며 연결은 Pending이다.
15. 반복 시작 시 Cleanup이 Idempotent하고(Resume가 없으므로 Duplicate Clip이 생성될 경로가 없음) 삭제되었거나 존재하지 않는 Project에 Late Result를 등록하지 않도록 한다.
16. Import / Normalization / Materialization 중 Project Delete / Replacement가 확정되면 영속적인 Invalid Target 전환과 가능한 작업의 Cancellation을 요청하고 Commit 직전 Validity를 검증한다. — **좁은 개정(2026-11-19, 소유자 승인 — OD-7 Option A, V1 Phase 6 Media Import의 대상 Project 삭제 · 대체에 한정):** 별도의 Invalid Target 전환과 능동 Cancellation 요청 없이 공유 Lifecycle Gate 직렬화와 Gate 안 Target 재확인으로 이 Task를 충족한다. Commit 전에는 Import가 다음 Target 확인에서 원래 Project 부재를 확인하면 Materialize 전에 멈추고, Import가 Commit Section을 잡은 뒤에는 Save가 먼저 끝나고 대기한 삭제가 그다음 적용되며, 대체 Project는 이전 Import의 Clip을 받지 않는다. 진행 중인 정규화가 다음 확인까지 추가로 실행될 수 있고, Commit 뒤 삭제된 Project의 Media는 다음 시작에 회수되며 Row가 0개인 Store에서는 OD-12 보호로 남을 수 있다(세부: `docs/DECISIONS.md` ADR-050 050-D D6 "OD-7 Option A"). 증거는 Simulator Integration Test이며 기기 확인은 보류다. 지원되는 UI 흐름이 Import 도중 삭제 · 대체를 가능하게 하면 능동 Cancellation을 다시 검토한다. Import가 아닌 작업의 Late Result와 새 Project Identity 실패 안내는 미결이다.
17. Cancelled / Late Import의 Operation-owned Working / Temporary Media는 ADR-020 Classification과 Active Usage 해제 이후에만 정리하며 Photos 원본과 다른 Draft를 보호한다. Normalizer의 중간 · 출력 파일은 Operation Workspace Directory 안에서만 생성하고(Project Directory 안에 임시 파일 없음) Fast-path / Normalized 출력의 Materialize는 Accepted Set 전체 준비 완료 뒤에만 시작한다(ADR-047).
18. Preparation Sheet(`영상을 준비하고 있어요` / `잠시만 기다려주세요.`, Progress, `2/5`, `취소`), 실패 / Retry Alert, Storage 부족 Alert, 통합 제외 안내에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준(Label, VoiceOver Announcement, Dynamic Type, Contrast, Reduce Motion)을 처음부터 적용한다.
19. Source Materialization이나 Normalization을 시작하기 직전에 작업 대상 Volume의 현재 Usable Capacity를 확인하고 5초 이하 전체 Source, Picker Transient 복사본, Staging, 승인된 Normalization Intermediate / Output, Project-owned Working Media, Recovery-safe Overlap과 Safety Reserve를 반영한 Required Free Space를 계산한다. — **구현 상태(2026-10-02):** 계산은 ADR-050 050-A / 050-B / 050-C(계산 정책)의 순수 `ImportStorageEstimator`로 구현되었고(Step 5B) 이 Task가 요구하는 검사 시점 연결은 미구현이다.
20. Import Storage Preflight가 실패하면 Materialization / Normalization Operation이나 Operation-owned Artifact를 시작하지 않고 Photos 원본과 기존 Project Media를 유지하며 Import Working Media Quality를 조용히 낮추지 않는다.
21. Preflight 통과 후 Materialization / Normalization / Metadata Persistence 중 Disk Full이 발생하면 Incomplete Output을 정상 Clip으로 Commit하지 않고 Photos 원본, 기존 Project Media와 Recovery Candidate를 보호하며 안전하게 분류된 Disposable Artifact만 정리한다.
22. 사용자가 공간을 확보한 뒤 Import를 재시도할 수 있게 하며 반복 Recovery / Cleanup이 중복 Clip이나 다른 Draft 손상을 만들지 않게 한다.
23. Select Clips / Add / Replace 세 경로가 같은 Eligibility → Phase-5-ready Pass-through 또는 Normalization → Commit 경로를 공유하도록 하며 Phase 5의 Accepted Set Atomicity / Undo · Redo / Cleanup / Unavailable 계약을 바꾸지 않는다.
24. 다중 선택(Select Clips / Editor Add)에 ADR-042 Revision 3의 Per-item Duration Filtering과 ADR-043 Revision 1의 Per-item Non-portrait 제외를 구현한다(`presentationHeight > presentationWidth` Presentation Geometry 판정, Landscape / Square 공용; Non-portrait만 제외 시 `일부 영상이 제외되었어요` / `세로 형식이 아닌 영상은 추가할 수 없어요.`, 단일 후보 / Replace 후보 Non-portrait은 `지원하지 않는 영상이에요` / `세로 영상을 선택해주세요.` + 기존 Clip 보존, 복합 사유는 기존 통합 안내; Validation 결과는 Duration / Invalid / Orientation을 독립 분류; 현재 Phase 5 `.orientation` 전체 거부 경로를 대체): 모든 항목의 전체 Duration 검사 → Duration-ineligible(1.0초 미만 / 5.0초 초과) 항목만 제외(Materialize / Normalize / Persist / Append 없음, Photos 원본 불변) → 남은 Accepted Set(Phase-5-ready + Normalization-required 혼재 가능)만 Workspace / Validate / Admission / Materialize / Persist Transaction에 투입 → 하나의 통합 안내(`짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.` / `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.` / `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.`)를 항목별 반복 Alert 대신 한 번 표시 → 전부 Ineligible이면 Select Clips는 Project 미생성, Add는 기존 Project 무변경. Accepted Set 안의 어떤 실패도 부분 Project Mutation을 남기지 않는다. Replace는 단일 후보이므로 Filtering 대상이 아니며 Ineligible 후보는 개별 안내로 거부하고 기존 Clip / Media를 보존한다. 현재 Phase 5 구현(첫 Non-ready 항목에서 전체 거부)을 이 정책으로 교체한다.
25. ADR-042 Revision 4의 Preparation Presentation을 구현한다: Accepted Set에 Normalization-required 항목이 있으면 확인 화면 없이 자동으로 Preparation을 시작하고 Blocking Preparation Sheet(`영상을 준비하고 있어요` / `잠시만 기다려주세요.`, 가시적 Progress, 다중 항목 `2/5` 위치, `취소`)를 표시하며, 전부 Phase-5-ready이면 Sheet를 표시하지 않고, 완전 성공 시 Sheet를 자동으로 닫고 Project 생성 / Add / Replace를 완료한 뒤 사전 제외가 있었다면 통합 제외 안내를 한 번 표시한다(별도 성공 Alert 없음).
26. `취소` 취소를 구현한다: Operation 취소 → 그 Operation의 임시 / 부분 생성 Project-owned 후보 파일 전부 제거 → Select Clips 미생성 / Add · Replace 무변경(기존 Clip 보존) → 부분 Metadata / Media 없음 → 제외 성공 안내 없이 사전 Operation UI로 복귀. 저수준 취소 메커니즘은 Technical Gate.
27. Runtime Preparation / Normalization 실패를 Operation 실패로 구현한다: Accepted Set Atomicity 유지(성공 부분 집합 미Commit), 임시 / 부분 파일 제거, 무변경(Select Clips 미생성, Replace 기존 Clip 보존), `영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` + `다시 시도`(Source Handle이 Live Session에서 유효할 때 같은 Accepted Set 재시도) + `취소`(Cleanup 후 종료); Source 접근 무효 시 Mutation 없이 안전 실패, Broad Photos 권한 미도입. Runtime 실패를 Per-item 제외로 바꾸지 않는다.
28. Storage 부족 Preflight Presentation을 구현한다: Materialization / Normalization 전 Estimate + Reserve 검사 → 부족 시 Media 미생성 / Project 무변경(Replace 기존 Clip 보존) → `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`(Settings Deep Link 없음). 현재 Phase 5 Message `공간을 확보한 뒤 다시 시도해 주세요.`를 승인 Message로 교체한다.
29. Preflight에서 신뢰성 있게 판별되는 Malformed / Unreadable / Unsupported 항목(ADR-044: 실제 Container Inspection으로 판별된 MP4 / ISO BMFF / 기타 / Unknown Container 포함 — 확장자만으로 판정하지 않으며 Remux / Container 변환 경로 없음)의 Per-item 제외를 구현한다: 해당 항목만 제외, 나머지 계속, 전부 제외 시 Select Clips 미생성 / Add 무변경, Replace 후보 거부 시 기존 Clip 보존, `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`; 단일 항목 / Replace 후보 거부는 정확히 `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.`(ADR-044 Revision 1; 기존 Clip · Media · Metadata · 순서 · Slot 보존, 부분 교체 없음). 모든 Corruption을 Preflight에서 발견한다고 가정하지 않는다.
29a. (ADR-046) Preflight Codec Family 판정을 구현한다: Video Track Format Description Media Subtype(필요 시 `avcC` / `hvcC`)으로 H.264(`avc1` / `avc3`) / HEVC(`hvc1` / `hev1`) Family를 식별하고 ProRes / ProRes RAW / MJPEG / 기타 / Unknown은 Container 판정 다음 · Orientation 판정 이전에 Unsupported로 거부한다(기존 Invalid / Unsupported 범주 · Copy 재사용, 새 안내 문구 없음, Fast Path / Normalization 진입 없음, Media Operation / Project 변경 없음). 파일 확장자 · 파일명 · Container Brand는 Codec 판정에 쓰지 않는다.
29b. (ADR-046, 별도의 좁은 Production 변경) Direct-camera H.264 Enforcement: `CameraSessionWorker`가 Session 구성 시 Video Connection의 `availableVideoCodecTypes`에서 H.264를 요구하고 `setOutputSettings([AVVideoCodecKey: .h264], for:)`를 명시 적용한 뒤 Recording 전 검증하며, 불가 시 기존 Typed Failure로 안전 실패한다(HEVC / ProRes Fallback 없음, Unknown / Default Codec Recording 없음); SDR Capture Format을 보장하고 QuickTime `.mov` 출력 · 1080p 30 fps · 선택적 Audio · Duration / Orientation / Permission / Interruption / Staging / Photos Save / Cleanup / Media Safety 동작을 회귀 Test로 보존한다. Codec 설정 UI는 만들지 않는다.
29c. (ADR-048) Preflight에 Orientation 다음 · Normalization 사유 이전의 Working-raster Feasibility(ADR-047 알고리즘 결과 `outputHeight > outputWidth` 요구, 1080×1081 거부)와 Audio Facts 신뢰성(Audio Track이 있으면 Format / Sample Rate / Channel을 신뢰성 있게 검사, 모순 Facts 거부) 단계를 추가하고 두 거부를 기존 Invalid / Unsupported Exclusion 범주 · Copy로 매핑한다(새 안내 없음, Accepted Set · Plan Builder 미도달, Replace 기존 Clip 보존).
29d. (ADR-048) Normalization 사유에 `audioTranscode`(신뢰성 있게 식별된 non-AAC Audio)를 추가하고 Canonical 순서를 HDR → Frame Rate → Raster → Audio Transcode로 한다; Normalizer는 Audio 없음 → 출력 Audio 없음(무음 합성 없음), AAC → Passthrough, non-AAC → AAC-LC 48 kHz(Mono 96 kbps, 2채널 이상 Stereo 128 kbps, 2채널 초과 명시적 Stereo Downmix)를 적용하며 `audioTranscode`만 있는 항목도 ADR-045 §3 출력 계약 전체를 만족한다(Audio-only Remux 없음). Decoder / Writer Runtime 실패는 Accepted Set Atomicity를 따르는 Operation 실패다.
29e. (ADR-049) Inspector에 Encoded Raster · Clean-aperture 사각형 · Pixel Aspect · Full / Non-full Aperture Facts를 추가하고(Extension 부재 = Full, 표현 오차만 흡수하는 0.001 Sample 이하 허용 오차, Filename / 확장자 / Photos Metadata 비권위), Classifier에 Normalization 사유 다음의 Aperture / Tone-map 경로 판정을 추가하며 Case D(사유 + Non-full + HDR / Wide-color / SDR 미증명 또는 신뢰할 수 없는 Aperture 증거)를 기존 Invalid / Unsupported Exclusion 범주 · Copy로 매핑한다(새 안내 없음, Accepted Set · Plan Builder 미도달, Replace 기존 Clip 보존). Step 4A Plan은 `fastPathCopy` / `normalizeBuiltInToneMap` / `normalizeSDRApertureGeometry` 의미의 준비 경로를 결정적으로 담거나 유도하고(Step 4A Raster 계산이 유일한 크기 권위), Step 4B Normalizer는 Full-aperture 정규화에 ADR-045 §4 내장 Compositor를, Non-full SDR Rec.709 정규화에 Tone-mapping 없는 Geometry 전용 Rendering을 사용하며 Plan / Source 불일치를 거부한다; 두 경로의 출력 Validation은 동일하다.
29f. (ADR-049 Revision 1) Inspector가 선택된 Video Track의 모든 관련 Video Format Description에서 Aperture / 색 Facts를 수집하고, Classifier Step 8은 사유가 있는 항목에 한해 경로 선택 전에 Description 합의(신뢰성 있는 Aperture 증거, 같은 Full / Non-full 상태, 하나의 Plan과 호환되는 Geometry, Geometry 전용 경로에서는 Description마다 긍정적 SDR Rec.709)와 Normalization Transform Eligibility(Translation · 1/4 회전 · Mirroring · 유한하고 0이 아닌 축 정렬 Scale, 가역 · 유한; Shear · 임의 각도 회전 거부)를 요구하며 실패를 기존 Invalid / Unsupported 범주로 매핑한다(새 안내 없음). 내장 경로는 축 정렬 Scale을 Bake하도록 허용하고, Runtime Normalizer는 Reader / Writer 전에 같은 합의와 Transform Eligibility를 다시 확인한다(Preflight / Runtime 불일치 검사). 수치 허용 오차는 구현 세부사항이며 경계 양쪽에서 테스트한다.
29g. (ADR-048 Revision 1) Step 4B Normalizer에 순수 Cadence Scheduler를 추가한다: `d = plan.outputFrameDuration`, `k = 0`부터 정확한 Session 종료 `E` 미만의 Target `t_k = k × d`마다 Presentation Time이 `t_k` 이하인 가장 최근 Rendering 결과 Frame(내장 경로는 승인된 Tone-mapping Composition, Geometry 전용 경로는 승인된 Geometry Renderer의 출력)을 정확한 Grid Presentation Time으로 정확히 한 번 Append하고, 새 Frame이 없으면 이전 Frame을 유지하며, 미래 Frame 선택 · 보간 · Blend · 움직임 합성을 하지 않는다; 첫 Target 이하에 Frame이 없으면 Typed 실패로 끝내고 검은 Lead-in을 만들지 않는다. Writer Session은 `E`에서 끝내고(마지막 Sample은 `d`보다 짧을 수 있음) Audio는 바꾸지 않으며 Cadence Validator는 완화하지 않는다.
29h. (ADR-048 Revision 2) Output Validator가 출력 Cadence를 정확한 Rational Presentation-time Grid로만 판정하도록 한다: 빈 Target · 중복 Timestamp · Grid 밖 Timestamp · `d`가 아닌 간격 · 미래 Frame 선택 · Duration 위반은 거부하고, `nominalFrameRate` / `sampleCount / duration` 같은 평균 Rate가 30 또는 30.5를 넘는다는 이유만으로는 거부하지 않는다(진단 기록은 허용). 마지막 Target을 건너뛰거나 Session 종료를 앞당기는 우회를 하지 않으며, 0 이하에 실제 Frame이 없는 Source의 Typed Runtime 실패(검은 Lead-in · 미래 Frame 당김 없음)를 유지한다.
30. 통합 제외 안내 우선순위를 구현한다: 완료된 Operation당 최대 1회, Duration만 → Revision 3 안내, Invalid만 → `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`, 둘 다 → `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`, 항목 개수 없음, 취소 / 실패 시 제외 성공 안내 미표시.

복구를 위한 Valid Source 보존은 진행 중이거나 복구 가능한 Operation에 대한 계약이며 Commit 이후 원본 Source Reference는 유지하지 않는다(ADR-042).

## Unit Tests

- Import State(Normalization-required, Segment Selection 없음)
- 전체 Source Duration Eligibility Validation: 정확히 1.0초 허용, 1.3초 / 2.7초 / 4.5초 허용, 정확히 5.0초 허용, 0.4초 / 0.8초 등 1.0초 미만 Below-minimum 거부, 5.0초 초과 Above-maximum 거부, 0 이하 / 읽을 수 없음 Invalid; Verdict 모델이 네 경우를 구분
- 1.0초 미만 / 5.0초 초과 거부 시 Materialize / Normalize / Persist / Append / Replace 미호출과 Project 무변경
- Below-minimum 안내 Copy가 정확히 `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`이고 Above-maximum Copy(`영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`)와 구분되며 세 경로가 같은 Copy Source를 사용
- 다중 선택 Per-item Duration Filtering(Revision 3): 짧은 항목만 제외 → `짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.`; 긴 항목만 제외 → `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.`; 둘 다 제외 → `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.`; 통합 안내는 선택당 1회이며 항목별 반복 Alert 없음; 제외 항목은 Accepted Set에 포함되지 않음; 전부 Ineligible이면 빈 Accepted Set + 통합 안내; Normalization-required 항목은 Accepted Set에 남음; Replace 후보 Ineligible은 개별 안내로 거부되고 기존 Clip 불변
- Select Clips / Add / Replace 세 경로가 같은 Eligibility Verdict와 Copy를 사용
- Codec Family Eligibility(ADR-046, 결정적): `avc1` / `avc3` → H.264 지원 Family; `hvc1` / `hev1` → HEVC 지원 Family; SDR Ready H.264 → Fast Path; SDR Ready HEVC → Fast Path; HDR / High Bit Depth H.264 또는 HEVC → Normalize; 30 fps 초과 / 1080p-class 초과 H.264 또는 HEVC → Normalize; ProRes 계열 → Unsupported; ProRes RAW 계열 → Unsupported; MJPEG → Unsupported; 기타 / Unknown Codec → Unsupported; Unsupported Codec은 Orientation 및 Normalization 사유보다 우선(문서화된 Preflight 순서 위치); Unsupported Codec은 Media Operation / Project 변경을 만들지 않음; Unsupported Codec은 절대 Normalization에 도달하지 않음; 새 거부 Copy가 도입되지 않음
- Direct-camera Codec(ADR-046): H.264가 가능하면 명시 요청됨; Default Codec에 의존하지 않음; H.264 불가 → 안전한 Setup 실패; HEVC / ProRes로 조용히 Fallback하지 않음; QuickTime `.mov` 출력; 기존 Capture Duration / Orientation / Audio / Photos Save / Cleanup 동작 보존
- Container Eligibility(ADR-044, 결정적): 실제 QuickTime Brand → Container-eligible(H.264와 HEVC 모두); MP4 / ISO BMFF Brand → Unsupported; Unknown / non-ISO → Unsupported; `.mov` 확장자 + MP4 Brand → Unsupported; `.mp4` 확장자 + QuickTime Brand → Eligible; Unsupported-container 항목은 Copy / Remux / Normalize / Persist / Append / Replace 미호출; Container-eligible이라도 Duration / Orientation / Invalid 규칙은 독립 적용; Container 제외만 → `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`; Duration 또는 Non-portrait와 복합 → `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`
- Source Metadata Mapping
- Imported Clip SourceKind와 Metadata(`trimStart = 0`, `trimDuration = sourceDuration`, `framing = nil`)
- 승인된 Working Media Profile과 Raster Policy(ADR-047)의 Source Metadata Mapping: 720×1280 → 720×1280, 1080×1440 → 1080×1440, 1080×1920 → 1080×1920(변경 없음), 2160×3840 → 1080×1920 / 1620×2160 → 1080×1440(비율 보존 축소), 홀수 출력 변은 짝수로 내림(1080×1919 → 1080×1918), 어떤 입력에도 출력 > Source Presentation이 되지 않음, 저해상도 + HDR 또는 저해상도 + >30 fps는 크기 유지 정규화
- Render Geometry(ADR-047 Revision 1): 1080×1919 → 1080×1918(세로만 홀수), 2160×3842 → 1078×1920(가로만 홀수), 719×1279 → 718×1278(두 변 홀수)에서 정렬 손실이 영향받는 변당 최대 1 출력 Pixel; Render 변환이 Source Presentation Frame 전체를 출력 Raster 경계에 정확히 매핑(Crop · Padding 없음); 정렬 나머지가 없는 Source는 균일 축척(예: 1620×2160 → 1080×1440, 2160×3840 → 1080×1920)
- Interrupted-Normalization Recovery 분류(ADR-047): Process 종료 후 Operation Workspace 전체가 Discardable, Resumable Operation Record 부재, Ephemeral Workspace UUID가 Durable 계약이 아님
- Normalization Audio(ADR-048): Audio 없음 → 출력 Audio 없음(무음 합성 없음); AAC Source → Passthrough, Normalization 사유 아님; LPCM / ALAC / APAC와 그 밖의 알려진 non-AAC Format → `audioTranscode` 추가; non-AAC만 있는 Source → `audioTranscode` 단독 Normalization; non-AAC + HDR / Frame Rate / Raster → 순서 HDR → Frame Rate → Raster → Audio Transcode 유지; Mono → AAC-LC 48 kHz 96 kbps Mono; 2채널 → AAC-LC 48 kHz 128 kbps Stereo; 2채널 초과 → 명시적 Stereo Downmix; 알 수 없거나 모순된 Audio Facts → Accepted Set 이전 Preflight 거부(기존 Invalid / Unsupported 범주, 새 Copy 없음)
- Working-raster Feasibility(ADR-048): 1080×1081(ADR-043 Portrait, 정렬 후 1080×1080) → Preflight 거부(기존 Invalid / Unsupported 범주, Non-portrait 아님); 1081×1082 / 2160×2162 → 거부; 1080×1082 → 1080×1082, 1079×1080 → 1078×1080, 2160×2164 → 1080×1082 허용; Crop / Pad / 늘리기 / Upscale 우회 없음; 거부 항목은 Plan Builder에 도달하지 않음
- 출력 Frame Duration 유도(ADR-048): 유효한 `minFrameDuration`이 Nominal Frame Rate보다 우선; `minFrameDuration` 부재 시 Nominal 24 fps → 1/24, 29.97 fps → 약 1/29.97, 60 fps → 1/30; 둘 다 부재 → 1/30; 어떤 입력에도 30 fps 초과 출력 없음; Fallback은 Normalization / 거부 사유를 만들지 않음
- 순수 Cadence Scheduler(ADR-048 Revision 1): 완전히 정렬된 Source Cadence; Jitter로 빠진 Target 하나; 빠진 Target 여러 개; Target 사이의 여러 입력 Frame(Target을 넘지 않는 가장 늦은 Frame, 대체된 Frame 생략); 0의 첫 Frame; 0 이하에 Frame이 없으면 Typed 실패; 정확한 Rational Timescale; 24 / 25 / 29.97 / 30 fps Plan; 마지막 부분 Frame Duration; 정확한 Session 종료 시각 이상에는 Target 없음; 미래 Frame 선택 없음; Scheduling과 무관한 결정적 결과
- 정확한 Cadence Validation(ADR-048 Revision 2): 짧은 마지막 Sample 때문에 평균 / Metadata Rate가 30.5를 넘지만 Grid가 정확한 출력 → 통과; 정확한 Grid에 `2d` 간격 → 실패; 중복 · Grid 밖 Timestamp → 실패; 평균 Rate 단독으로 거부하지 않음
- ADR-048 거부 · 변환 도입 후에도 Accepted Set Atomicity와 Replace 기존 Clip 보존 유지
- Aperture / Tone-map 경로(ADR-049): Full Aperture(Extension 부재 포함), 중앙 소수 원점 홀수 Aperture, 정수 Offset Aperture, 형식 오류 / 얻을 수 없는 Aperture; 사유 없는 Non-full → Fast Path; 사유 있는 Full-aperture HDR / SDR → 내장 경로; 사유 있는 Non-full SDR Rec.709 → Geometry 전용 경로; 사유 있는 Non-full HLG / PQ / Rec.2020 / Dolby Vision / Unknown 색 → 거부; 긍정적 709 Facts의 Non-full 10-bit SDR → Eligible; 단계 우선순위(앞선 거부 우선, 이 거부는 어떤 사유로도 뒤집히지 않음); Step 3 Invalid / Unsupported 매핑과 단일 / 다중 / Replace 동작; 새 안내 범주 없음
- 여러 Description / Normalization Transform(ADR-049 Revision 1): Description 하나; 일치하는 여러 Description; 뒤 Description의 Full ↔ Non-full 변경; 뒤 Description의 SDR ↔ HLG / PQ / Rec.2020 / Dolby Vision 변경; 없거나 신뢰할 수 없는 뒤 Description; 축 정렬이 아닌 Transform을 가진 Case A의 Fast-path 유지; Identity / 1/4 회전 / Mirror / Translation 정규화; 유한한 축 정렬 Scale 정규화; 허용 오차 안의 미세 Metadata 오차; 허용 오차 밖의 Shear / 회전 거부; 비유한 / 비가역 Transform 거부; 거부 항목의 기존 Step 3 안내 / 범주
- 5초 이하 전체 Source와 승인된 Normalization Pipeline 기반 Import Estimated Peak Additional Storage 및 Safety Reserve 입력 적용
- Import Storage Preflight 실패 시 Materialization / Normalization Operation 미시작
- Storage 부족 시 Working Media Quality Silent Downgrade 금지
- Runtime Disk Full과 Metadata Persistence 실패의 Failure State 및 Recovery Candidate 분류
- Preparation Presentation 판정: Accepted Set 전부 Phase-5-ready → Sheet 없음; Normalization-required 항목 1개 이상 → Sheet 자동 표시; `current/total` 계산(`2/5`)
- 취소 / Runtime 실패 / Storage 부족 / Preflight Invalid의 State 전이와 결과 분류(Preflight 제외 vs Runtime 실패 구분)
- 통합 제외 안내 선택: Duration만 / Invalid만 / 둘 다 → 정확한 Copy; 취소 · 실패 시 제외 성공 안내 억제
- Retry가 같은 Accepted Set을 대상으로 하며 Source Handle 무효 시 안전 실패

## Integration Tests

- Unsupported Container Source(ADR-044): Select Clips / Add에서 MP4 항목 Per-item 제외 + QuickTime 항목 계속 + `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`; 전부 MP4면 Project 미생성 / 무변경; 단일 선택 / Replace 후보 MP4면 `영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상이에요. 다른 영상을 선택해주세요.` 거부 + 기존 Clip · Media · Metadata · 순서 · Slot 보존(ADR-044 Revision 1); 제외 항목의 임시 / Project-owned Media 0; MP4 → QuickTime Remux 경로 없음
- 720p Source(5초 이하)
- 1080p Source(5초 이하)
- 4K Source(5초 이하)
- Portrait Source
- Orientation Eligibility(ADR-043 Revision 1, Presentation Geometry 기반 결정적 Unit / Integration Test):
  1. `presentationHeight > presentationWidth` → Orientation-eligible
  2. `presentationHeight < presentationWidth`(Landscape) → Media 작업 전에 제외
  3. `presentationHeight == presentationWidth`(Square) → Media 작업 전에 제외
  4. 자연 크기 `1920×1080` + 90° preferredTransform → Portrait-eligible
  5. 자연 크기 `1080×1920` + Identity Transform → Portrait-eligible
  6. Mirrored Portrait Presentation → Orientation-eligible 유지
  7. Portrait + Landscape + Square 혼합 선택 → Portrait 후보만 계속
  8. 모든 후보가 Non-portrait → Select Clips Project 미생성 / Add 무변경
  9. Replace 후보가 Landscape 또는 Square → 기존 Clip · Media · Metadata · Slot 보존
  10. Non-portrait만 제외 시 통합 안내가 정확히 `일부 영상이 제외되었어요` / `세로 형식이 아닌 영상은 추가할 수 없어요.`
  11. 복합 사유 통합 안내가 정확히 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`
  12. 제외된 후보는 임시 / Project-owned Media를 만들지 않음
  13. 제외 후 Accepted Set Transaction의 Atomicity 유지
- 단일 후보 선택 / Replace 후보 Non-portrait → `지원하지 않는 영상이에요` / `세로 영상을 선택해주세요.`; 어떤 경우에도 Workspace 밖 Media Operation 없음
- 60 fps Source(5초 이하)
- 1.0초 이상 5.0초 미만 Source(전체 사용, 비정수 포함)
- 정확히 1.0초 Source(허용, 전체 사용)
- 정확히 5.0초 Source(허용, 전체 사용; ~~경계 비교 정책은 Technical Gate 결정에 따라 검증~~ — ADR-042 + ADR-045 §1 / §11: 정확한 Rational 비교로 허용, Frame 기반 허용치 없음; 5.0초보다 한 Timescale 단위 긴 Source는 Above-maximum 거부)
- 1.0초 미만 Source(예: 0.4초 / 0.8초): Select Clips / Add / Replace 각각에서 Below-minimum 거부(`영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`), Project-owned Media / Clip Metadata / 부분 Project Mutation 없음, Photos 원본 불변, Normalization 미시작
- 5.0초 초과 Source: Select Clips / Add / Replace 각각에서 `.tooLong` 거부, Project-owned Media / Clip Metadata / 부분 Project Mutation 없음, Photos 원본 불변, Normalization 미시작
- 다중 선택 Per-item Duration Filtering(ADR-042 Revision 3, Select Clips와 Editor Add 각각): 1.0초 미만 항목만 섞인 선택 → 해당 항목 제외 + `짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.` + 나머지 계속; 5.0초 초과 항목만 섞인 선택 → 제외 + `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.` + 나머지 계속; 둘 다 섞인 선택 → 제외 + `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.` + 나머지 계속; 유효 항목이 제외 뒤에도 Commit됨(재선택 강요 없음); 전부 Ineligible → Select Clips는 Project 미생성, Add는 기존 Project 무변경 + 통합 안내; Phase-5-ready와 Normalization-required 항목이 함께 Accepted Set으로 Commit됨; 제외 항목의 Project-owned Media / Clip Metadata 부재; 통합 안내 1회(반복 Alert 없음)와 정확한 Copy
- Accepted Set Atomicity: Accepted Set 안의 한 항목이 Normalization / Materialize / Persist에 실패하면 부분 Project Mutation 없이 전체 미변경(제외 항목과 무관)
- Replace 후보가 1.0초 미만 / 5.0초 초과이면 개별 안내(`영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.` / `영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.`)로 거부되고 기존 Clip / Media / 위치가 그대로 보존됨(제거 / 교체 표현 없음)
- SDR / HDR / Dolby Vision Source 각각의 SDR Working Media 생성
- 4K / High-resolution → 1080p-class / 30 fps / SDR Working Media
- 30 fps 초과 Source의 Working Media Frame Rate 확인
- ADR-047 Raster Rule 적용: 720×1280 / 1080×1440 / 1080×1920 Source의 정규화 출력이 같은 크기, 초과 Portrait Source가 비율을 보존하며 1080×1920 안으로 축소, 홀수 치수가 짝수로 내림, 저해상도 + HDR / >30 fps 정규화가 확대 없이 완료
- ADR-047 Revision 1 Render Geometry: 홀수 변 Fixture(예: 1080×1919, 2160×3842)의 정규화 출력이 정확한 짝수 Raster이고 Source 네 가장자리 Marker가 모두 출력 가장자리에 남아 Crop이 없으며 검은 테두리가 없어 Padding · Letterbox · Pillarbox가 없음
- ADR-048 Audio / Raster / Cadence 적용: Audio 없는 Source의 정규화 출력에 Audio Track 없음; AAC Source Audio Passthrough; LPCM / ALAC Fixture의 AAC-LC 48 kHz 변환(Mono 96 kbps / Stereo 128 kbps), 2채널 초과 Fixture의 Stereo Downmix; 1080×1081 Fixture의 Preflight 거부와 Media Operation 없음; `minFrameDuration` 없는 Fixture의 Nominal Frame Rate 기반 Cadence와 30 fps 이하 출력; 실패 주입 시 Accepted Set / Replace Atomicity
- ADR-049 경로: 내장 Compositor가 Full-aperture 경계를 보존; Custom SDR Geometry 경로가 홀수 / Offset Clean Aperture를 Crop · Padding · 검은 행 · Aperture 밖 번짐 없이 보존; Full-aperture HLG / PQ는 승인된 내장 경로 유지; Non-full HDR Fixture는 AVFoundation Media Operation 전에 거부되고 출력이 없음; 성공한 두 정규화 경로의 출력 계약 동일; Source 불변
- ADR-049 Revision 1: 여러 Description을 가진 Fixture에서 뒤 Description의 Aperture / 색 변경이 Media Operation 전에 거부됨; 축 정렬 Scale을 가진 Source가 내장 경로로 정규화되어 같은 출력 계약을 만족; Shear / 임의 각도 Transform Source가 Media Operation 없이 거부됨; Plan과 실제 Source의 Description / Transform 불일치가 Reader / Writer 전에 거부됨
- ADR-048 Revision 1 Cadence Grid: 실제 또는 그와 같은 Jitter를 가진 Source의 내장 HDR 경로와 SDR Geometry 경로 정규화; 유지된 Frame이 같은 Image 내용과 인접한 정확한 Grid Presentation Time을 가진 서로 다른 두 Sample; 모든 Target이 Writer에 받아들여짐; Audio 불변; 엄격한 Cadence Validator 통과; 실패 / 취소 시 Owned-output Cleanup 유지; H.264 SDR Rec.709 출력 계약 유지
- ADR-048 Revision 2: Grid 지점 바로 뒤에서 끝나 평균 / Metadata Rate가 30.5를 넘는 짧은 실제 출력이 정확한 Grid로 통과; `2d` 간격 출력의 실패; 첫 실제 Frame이 0 이후인 Source가 성공적인 Publish 전에 Typed Error로 실패하고 출력이 남지 않음; 어떤 우회도 마지막 Target을 건너뛰거나 Session 종료를 앞당기지 않음
- Portrait Source(회전 / Mirror Transform 포함)의 Presentation Transform 보존과 비율 불일치(예: 4:3 Portrait) 시 Project Crop bake-in 없이 Phase 7 Framing에 필요한 Source 영역 보존(ADR-043: 16:9 Landscape Source 시나리오는 제거)
- 심각한 Highlight Clipping / 잘못된 색 변환 / Orientation 손상 등 명백한 변환 실패를 Final Validation에서 정상 Media로 등록하지 않음
- Phase-5-ready Source는 Normalization 없이 기존 Pass-through 경로를 유지
- Import / Normalization 성공·실패·취소 후 Photos Source 불변
- Source / Staged Media와 Normalized Output의 각각의 Validation
- Normalization 도중 실패 후 Valid Source 보존과 Incomplete Derived Output 분류
- 중단 시나리오(ADR-047, 각각 Relaunch 후): 출력 생성 전 중단, 부분 출력 생성 후 중단, Accepted Set 중 한 항목 완료 후 전체 Commit 전 중단 → Project 무변경 · Clip 없음 · Workspace / 부분 출력이 시작 시 Sweep으로 제거 · Resume 없음; Replace 중단 → 기존 Clip · Media · 순서 · Slot 보존
- Materialization 후 Metadata Persistence 실패 → Live Process 안에서 Rollback(파일 제거, Project 무변경); Metadata Save 성공 후 UI Update 전 중단 → Relaunch에서 Persisted Row가 Source of Truth이며 중복 없음 — **ADR-050 분류 규칙 승인(2026-10-02)에 따른 개정:** Save가 성공한 뒤의 Read-back 실패 · 불일치는 Commit 전 실패가 아니라 "Commit됨 · 확인 안 됨"이며 참조 가능 Media를 보존하고 Rollback하지 않는다; Save 오류는 다시 읽은 상태로 분류한다(ADR-050 050-D D8.0). 순수 분류기만 구현되었고 현재 Production 코드는 아직 이 문구의 이전 동작이며 연결은 Pending이다.
- 시작 시 Cleanup Idempotency: 두 번째 실행 무작업, Committed Media와 Photos 원본 미삭제, Missing 파일 안전 처리, Workspace 밖 · Root 밖 · Symlink · Traversal 경로 미삭제(기존 STEP 12B 보호 그대로)
- Cancel / Failure 후 Discardable Temporary Artifact Cleanup과 Recoverable Media 보존
- 반복 Recovery / Cleanup의 Idempotency 및 Invalid Project Late Result의 Commit 차단
- Import / Normalization / Materialization 각각에서 Project Delete / Replacement를 경합시켜 Metadata Commit과 Resurrection 차단
- Cancellation 요청 직후 아직 Media를 사용하는 Operation의 Cleanup 지연과 Release 이후 안전한 정리
- 4K / HDR / Dolby Vision 5초 이하 Source의 Staging + Normalization Peak Additional Storage Estimate
- Import Storage Preflight 실패 시 Source Materialization / Normalization 미시작과 기존 Project Media 보존
- Materialization / Normalization / Metadata Persistence 중 Runtime Disk Full에서 Partial Output 미등록, Photos 원본 불변과 Recovery Candidate 보호
- Storage Failure Cleanup이 Safe Classification 이후에만 실행되고 공간 확보 후 Retry가 중복 Clip을 만들지 않음
- Preparation Sheet: 전부 Phase-5-ready Accepted Set에서 Sheet 미표시; Normalization-required 항목 포함 시 자동 표시, 정확히 `영상을 준비하고 있어요` / `잠시만 기다려주세요.`, 다중 항목 `2/5` Progress; 성공 시 자동 Dismiss 후 Commit, 사전 제외가 있었다면 통합 안내 1회
- 취소: `취소` 후 임시 / 부분 파일 0, Project 무변경 / 미생성, Replace 기존 Clip 보존, 제외 성공 안내 없음
- Runtime 실패(Accepted Set 중 하나 실패 주입): 부분 집합 미Commit, 파일 정리, `영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` / `다시 시도` / `취소`; Retry 성공 시 전체 Commit, Retry 재실패 시 동일 정리, Source Handle 무효 시 안전 실패
- Storage Preflight가 어떤 Media 생성보다 먼저 실행되고 부족 시 `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`와 무변경
- Preflight 판별 Unreadable / Unsupported 항목 Per-item 제외와 나머지 계속, 전부 제외, `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`; Duration + Invalid 복합 시 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`; 통합 안내 1회
- Select Clips / Editor Add / Replace 각각에서 위 시나리오; Replace는 거부 / 취소 / Storage 부족 / Runtime 실패 모두에서 기존 Clip · Media · 위치 보존
- Ready + Normalization-required 혼합 Accepted Set의 Atomic Commit

## Physical Device Test

iPhone 12에서 실제 Photos Library를 이용하여 검증한다.

5초 이하의 SDR, HDR, Dolby Vision 및 4K / High-resolution Source를 실제로 Import하여 1080p-class / 30 fps / SDR Working Media 생성과 Source / Project Aspect Mismatch의 Framing 영역 보존을 검증한다.

5.0초 초과 Source를 System PhotosPicker에서 실제로 탭하여 Select Clips / Add / Replace 세 경로 모두에서 `영상이 너무 길어요` 거부, Project-owned Media / Clip Metadata 미생성, Photos 원본 불변을 확인한다. 1.0초 미만 Source(예: 0.4초 / 0.8초)를 실제로 탭하여 같은 세 경로에서 정확히 `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.` 안내로 거부되고 Project-owned Media / Clip Metadata 미생성, Photos 원본 불변임을 확인하고, 정확히 1.0초와 정확히 5.0초 Source가 Import되는지 확인한다.

다중 선택(Select Clips와 Editor Add 각각)에서 유효 항목과 1.0초 미만 항목, 유효 항목과 5.0초 초과 항목, 세 종류가 섞인 선택, 전부 Ineligible인 선택을 실제 Photos Library로 검증하여 각각 정확히 `짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.` / `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.` / `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.` 통합 안내가 한 번만 표시되고 유효 항목만 Project에 들어가며 제외 항목의 Project-owned Media가 없고 전부 Ineligible이면 Project가 생성 / 변경되지 않음을 확인한다. Replace에서 Ineligible 후보를 골랐을 때 기존 Clip이 그대로 남는지 확인한다.

특히 HDR / Dolby Vision Source의 SDR 변환 결과와 Portrait Source Orientation을 확인하며 Test Asset 확보 방식은 별도 준비 과정에서 결정한다. Orientation Eligibility는 Presentation Geometry 기반 결정적 Unit / Integration Test로 검증하며 Landscape / Square Device Normalization 또는 Device 변환 Test는 ADR-043 Revision 1에 따라 요구되지 않는다. Container Eligibility(ADR-044)도 결정적 Unit / Integration Test로 검증하며 MP4 → QuickTime Remux 기기 Test는 요구되지 않는다; 남은 Technical Device Spike Gate는 Mid-run Cancellation Cleanup과 HDR / Dolby Vision → SDR 검증이다.

Normalization 도중 강제 종료(출력 생성 전 / 부분 출력 후 / 한 항목 완료 후)와 Materialization 후 Metadata Save 실패를 주입한 뒤 Relaunch하여 Project 무변경, 버려진 Workspace / 부분 출력의 시작 시 정리, Resume 없음, Duplicate Clip 없음, Replace의 기존 Clip 보존을 확인한다(ADR-047).

ADR-049: 최종 Step 4B 통합 후 Full-aperture HDR Source의 기존 내장 Compositor HDR → SDR 검증을 iPhone 12 테스트 기기에서 반복한다. Dolby Vision A/B는 진짜 승인된 Fixture가 확보될 때까지 Pending이며 합성 Dolby Vision 증명을 주장하지 않는다. — **검증 상태(2026-10-02):** 실제 iPhone 촬영본 `HDR-1`(HEVC Main10 HLG / Rec.2020, Dolby Vision `dvvC` Profile 8 · Compatibility ID 4, Full Aperture)의 정규화 출력은 H.264 High SDR Rec.709이고 Sample 137개가 `0 … 2720/600`의 정확한 `20/600` Grid에 있으며 `720/600`에서 Frame을 유지하고 Video / Session은 `2722/600`, Audio는 `2721/600`에 끝나며 엄격한 Validator를 통과했다. 소유자 기기 시각 판정은 `PASS — HDR to SDR appearance is acceptable.`이며 이 판정은 이 Source · 현재 Step 4B 구현(`da1f337`) · iPhone 12 테스트 기기 · 승인된 내장 Full-aperture 경로에만 해당하고 일반 Dolby Vision 인증이나 모든 HDR Source · 모든 기기에 대한 증명이 아니다. **Fixture 조건 해소(2026-10-02):** 위 "진짜 승인된 Fixture" 조건은 진짜 `dvvC` Profile 8 · Compatibility ID 4 신호를 가진 `HDR-1`로 충족되어(구조 검증 통과, 소유자 시각 A/B 통과) 이 Dolby Vision A/B 항목은 더 이상 Pending이 아니다. 이 해소는 이 Source · 현재 Step 4B 구현(`da1f337`) · iPhone 12 테스트 기기 · 승인된 내장 Full-aperture Tone-mapping 경로에 한정되며 일반 Dolby Vision 지원 · 인증이나 모든 HDR Source · 기기 · 정규화 경로에 대한 증명이 아니다.

ADR-048 Revision 1: Cadence Scheduler 구현 후 실제 iPhone 촬영본 `HDR-1`(HEVC Main10 HLG / Rec.2020, Dolby Vision `dvvC` Profile 8 · Compatibility ID 4, Duration `2722/600`)를 iPhone 12 테스트 기기에서 다시 정규화하여 출력 Frame 137개, Grid 지점 36의 유지 Frame 하나, 정확한 `1/30` Cadence, Duration `2722/600`, 기존 출력 계약 전체를 확인한 뒤 Pending인 실제 HDR Tone-mapping Evidence / 시각 A/B를 이어간다. 이 Source로 진짜 Dolby Vision 신호는 구조적으로 실행되었지만(Classification · Plan · 내장 경로) Dolby Vision 시각 품질 승인은 출력 시각 Evidence가 완료될 때까지 Pending이며 통과로 주장하지 않는다. — **결과(2026-10-02):** Cadence Scheduler 구현(`da1f337`) 후 위 재검증을 완료했고 시각 A/B의 소유자 판정은 `PASS — HDR to SDR appearance is acceptable.`이다(범위는 이 Source · 현재 구현 · iPhone 12 테스트 기기 · 내장 경로로 한정, 일반 Dolby Vision 인증 아님).

ADR-048 Revision 2: `HDR-1`는 계속 실제 기기 Cadence Evidence다(Sample 137개, Presentation Time `0 … 2720/600`, 간격 `20/600`, 정확한 종료 `2722/600`). Validator 수정 후에도 이 결과가 유지되어야 하며 실제 HDR 시각 A/B는 Pending이고 통과로 주장하지 않는다. — **결과(2026-10-02):** 위 문장은 작성 시점의 상태다. Validator 수정 후 위 결과가 유지되었고 실제 HDR 시각 A/B는 이후 통과했다: 소유자 판정 `PASS — HDR to SDR appearance is acceptable.`. 이 결과는 `HDR-1` · 현재 Step 4B 구현(`da1f337`) · iPhone 12 테스트 기기 · 승인된 내장 Full-aperture Tone-mapping 경로에 한정되며 일반 Dolby Vision 지원 · 인증이나 모든 HDR Source · 기기 · 정규화 경로에 대한 증명이 아니다.

Import 중 Project Delete / Replacement와 늦은 Completion을 검증하여 삭제된 Project가 다시 나타나지 않고 Photos 원본이 보존되는지 확인한다.

4K SDR 및 4K HDR / Dolby Vision 5초 이하 Source로 실제 Import Peak Additional Storage(Picker Transient 복사본 포함)와 Preflight Estimate의 합리성을 측정한다. — **명확화(2026-11-23, 소유자 승인 — ADR-050 OC-5 Option A):** 여기의 "Picker Transient 복사본"은 Mellow 소유 Transfer 복사본이다(System Provider File은 포함하지 않으며 그 동작은 미지 사항으로 기록). 이 확인은 그대로 필수이며 완료되지 않았다: 기존 M08 · K2 실행(비공개 기기 증거 기록 §22.6)은 관측한 Folder 안의 Logical File 증가를 Sample한 것이어서 Transfer Folder에 머문 시간, 실제 순간 Peak, 물리 Disk 증가를 알 수 없고 Estimate의 합리성은 판정되지 않았다.

Storage Preflight 부족과 Normalization 중 Runtime Disk Full을 검증하여 Photos 원본과 기존 Project Media가 유지되고 Partial Output이 등록되지 않으며 공간 확보 후 안전하게 재시도되는지 확인한다.

실기기에서 Preparation Sheet(`영상을 준비하고 있어요` / `잠시만 기다려주세요.`, `2/5` Progress, `취소`)의 자동 표시 / 자동 Dismiss, 전부 Phase-5-ready 선택에서의 Sheet 미표시, 취소 후 임시 파일 0과 Project 무변경, Runtime 실패 주입 후 `영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` / `다시 시도` / `취소`과 Retry 성공 · 실패, Storage 부족 시 `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`, Unreadable / Unsupported Fixture의 Per-item 제외와 `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.` / `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.` 통합 안내 1회, Replace의 모든 비성공 결과에서 기존 Clip 보존, VoiceOver Label / Announcement를 확인한다.

### Import / Normalization Baseline Measurement Evidence

Phase 6는 Physical iPhone 12에서 1080p SDR, 4K SDR, HDR / Dolby Vision, Portrait Aspect Mismatch를 포함한 5초 이하 전체 Portrait Source의 재현 가능한 Import / Normalization Baseline Measurement Evidence를 남긴다.

Evidence에는 Scenario, Build / Commit, Test Asset Identity(Source Duration 포함)와 Project Shape, Elapsed Normalization Observation, Memory, Peak Additional Storage, Thermal과 Operation Success / Failure를 기록하고 Preparation Sheet의 Progress 갱신과 `취소` 이후 Cleanup 완료까지의 Cancellation Responsiveness를 관찰한다.

이 Baseline Measurement는 ADR-022와 ADR-024의 기존 SDR Normalization / Storage Safety Contract를 변경하지 않으며 Phase 13 Performance Acceptance Profile의 Input으로 사용하고 Final Numeric Performance Threshold를 이 Phase에서 요구하거나 임의로 만들지 않는다.

## UI Accessibility Verification

Preparation Sheet(`영상을 준비하고 있어요` / `잠시만 기다려주세요.`, Progress / `2/5`, `취소`), 실패 / Retry Alert(`영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.`), Storage 부족 Alert(`저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.`), Duration 거부 안내(`영상이 너무 길어요` / `영상이 너무 짧아요`)와 통합 제외 안내(`짧은 영상이 제외되었어요` / `긴 영상이 제외되었어요` / `일부 영상이 제외되었어요` / `일부 영상을 추가할 수 없어요`)에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- 전체 길이가 1.0초 이상 5.0초 이하(양 끝 포함)인 Photos Video만 Project에 들어가며 Project에 들어가는 Clip은 최대 5초다. 정확히 1.0초와 5.0초, 1.3초 / 2.7초 / 4.5초 같은 비정수 길이는 허용된다.
- 5.0초 초과 Photos Source는 Select Clips / Add / Replace 어느 경로에서도 Import되지 않고 기존 `영상이 너무 길어요` / `5초 이하의 영상을 선택해주세요.` 안내를 받으며 Project-owned Media, Clip Metadata, 부분 Project Mutation이 발생하지 않는다.
- 1.0초 미만 Photos Source(예: 0.4초 / 0.8초)는 Select Clips / Add / Replace 어느 경로에서도 Import되지 않고 정확히 `영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.` 안내를 받으며 Project-owned Media, Clip Metadata, 부분 Project Mutation이 발생하지 않는다.
- Validation 결과는 최소한 Below-minimum / Above-maximum / Normalization 필요 / Invalid Media를 구분한다.
- 다중 선택(Select Clips / Editor Add)에서는 Duration-ineligible 항목만 제외되고 유효 항목은 재선택 없이 계속 Commit되며, 정확히 `짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.` / `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.` / `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.` 중 해당 통합 안내가 한 번 표시된다(반복 Alert 없음). 전부 Ineligible이면 Project가 생성 / 변경되지 않는다. Normalization-required 항목은 제외되지 않는다.
- Accepted Set의 Commit은 Atomic이며 제외 항목의 Project-owned Media / Clip Metadata는 존재하지 않는다.
- Replace 후보가 Duration-ineligible이면 개별 안내로 거부되고 기존 Clip과 Media는 그대로 보존된다.
- Segment Selection UI, Source Reference, 원본 범위 Re-trim이 존재하지 않는다. (2026-12-21 대조: Segment Selection UI 부분은 2026-12-18 ADR-058 구간 선택으로 대체되었다; ADR-058에서도 원본 경로는 저장하지 않고 Re-trim은 가져온 구간 안에서만 가능하므로 Source Reference 없음과 원본 범위 Re-trim 없음은 그대로다.)
- SDR / HDR / Dolby Vision Source와 4K / High-resolution Source를 허용하고 승인된 1080p-class / 30 fps / SDR Working Pipeline을 사용한다.
- Normalization은 전체 Source Duration Eligibility 검사 이후에만 시작한다.
- Working Media Raster는 ADR-047을 따른다: 절대 Upscale하지 않으며 `scale = min(1.0, 1080 / width, 1920 / height)`로 축소만 하고 각 변을 짝수로 내림한다(720×1280 / 1080×1440 / 1080×1920은 그대로, 초과 Source는 비율 보존 축소); 최소 출력 크기 · 해상도 선택 · Upscale 옵션은 없다.
- ADR-047 Revision 1을 따른다: 정규화 출력은 Source Presentation Frame 전체를 정확한 짝수 Raster에 담고 Crop · Padding · Letterbox · Pillarbox가 없으며, 짝수 정렬 나머지는 영향받는 변당 최대 1 출력 Pixel의 가로 · 세로축 독립 Resample로만 처리된다(일반 Stretch 정책 · 사용자 Fill / Fit / Stretch 옵션 없음).
- ADR-048을 따른다: 짝수 정렬 후 Portrait이 아닌 Raster(예: 1080×1081)는 Preflight에서 기존 Invalid / Unsupported 범주로 제외되고 Crop / Pad / 늘리기 / Upscale로 우회하지 않는다; Audio 없는 Source는 Audio 없이, AAC는 Passthrough로, 알려진 non-AAC는 AAC-LC 48 kHz(Mono 96 kbps / Stereo 128 kbps, 2채널 초과 Downmix)로 정규화되며 알 수 없거나 모순된 Audio Facts는 Preflight에서 제외된다; 출력 Frame Duration은 `minFrameDuration` → Nominal Frame Rate → 30 fps 순서로 유도되고 30 fps를 초과하지 않는다.
- ADR-049를 따른다: Normalization 사유가 없으면 Aperture와 무관하게 Fast-path Copy이고, 사유가 있으면 Full-aperture Source는 ADR-045 §4 내장 Compositor로, 신뢰성 있는 SDR Rec.709 Non-full Clean Aperture Source는 Clean Aperture 전체를 Crop · Padding · Aperture 밖 번짐 없이 매핑하는 Geometry 전용 경로로 정규화되며, Non-full HDR / Wide-color / SDR 미증명 Source는 Preflight에서 기존 Invalid / Unsupported 범주로 제외되어 어떤 Media Operation도 받지 않는다(새 안내 없음, Replace 기존 Clip 보존); 두 정규화 경로의 출력은 같은 Validation을 통과한다.
- ADR-049 Revision 1을 따른다: Normalization이 필요한 항목은 모든 관련 Video Format Description이 합의하고 Preferred Transform이 축 정렬(Translation · 1/4 회전 · Mirroring · 유한하고 0이 아닌 Scale)일 때만 정규화되며, 그렇지 않으면 기존 Invalid / Unsupported 범주로 제외되어 어떤 Media Operation도 받지 않는다; 축 정렬 Scale은 거부 사유가 아니고, 사유 없는 Fast-path 항목은 이 조건으로 새로 거부되지 않는다.
- ADR-048 Revision 1을 따른다: 정규화 Video 출력은 `outputFrameDuration` Grid의 모든 Target(`t_k < E`)에 정확히 한 Frame을 가지며 인접 Presentation Time 차이는 모두 정확히 그 Frame Duration이다; Source Timing Jitter로 새 Frame이 없는 Target은 가장 최근 Rendering Frame을 유지하고 보간 · 미래 Frame · Audio 재타이밍이 없으며, Cadence Validator는 완화되지 않는다; 실제 iPhone 촬영본 `HDR-1`의 iPhone 12 테스트 기기 재검증이 통과해야 한다.
- ADR-048 Revision 2를 따른다: 출력 Cadence 유효성은 정확한 Presentation-time Grid로만 판정되며, 짧은 마지막 Sample 때문에 평균 / Metadata Frame Rate가 30 또는 30.5를 넘어도 Grid가 정확하면 거부되지 않고, `2d` 간격 · 빠진 Target · Grid 밖 Timestamp는 거부된다; 마지막 Target 생략이나 Session 종료 단축 우회가 없다; 0 이하에 실제 Frame이 없는 Source는 Typed Runtime 실패로 끝나고 검은 Lead-in이나 미래 Frame이 쓰이지 않는다.
- Project Crop이 Working File에 bake-in되지 않고 Phase 7에서 Framing할 Source의 유효 영역과 Presentation Aspect Ratio / Orientation이 보존된다.
- Video Codec이 H.264 / HEVC Family가 아닌 QuickTime Source(ProRes / ProRes RAW / MJPEG / 기타 / Unknown, ADR-046)는 Preflight에서 Per-item 제외되어 Fast Path / Normalization / Materialize / Persist / Append / Replace 어느 것에도 들어가지 않으며 기존 Invalid / Unsupported 안내만 사용한다(Codec별 문구 없음); Mellow 직접 촬영은 H.264 QuickTime SDR을 명시 요청하며 Default / HEVC / ProRes로 기록되지 않는다.
- 실제 Container가 QuickTime Movie가 아닌 Source(MP4 / ISO BMFF / 기타 / Unknown, ADR-044)는 확장자와 무관하게 Preflight에서 Per-item 제외되고 어떤 Media Operation(Copy / Remux / Normalize / Persist / Append / Replace)도 받지 않으며, 남은 QuickTime 후보로 계속하고 전부 제외 시 Project가 생성 / 변경되지 않고 Replace 후보 거부 시 기존 Clip이 보존된다; 안내는 기존 Invalid / Unsupported 범주(`일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.` / 복합 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`)이며 MP4 전용 Alert가 없다. QuickTime Source의 H.264 / HEVC는 모두 Container-eligible이다.
- Non-portrait Presentation Source(Landscape / Square, ADR-043 Revision 1)는 Select Clips / Add에서 Per-item 제외되고 Portrait 항목은 계속 진행되며 Non-portrait만 제외 시 정확히 `일부 영상이 제외되었어요` / `세로 형식이 아닌 영상은 추가할 수 없어요.`가 1회 표시된다; 전부 Non-portrait이면 Project가 생성 / 변경되지 않는다; 단일 후보 / Replace 후보가 Non-portrait이면 `지원하지 않는 영상이에요` / `세로 영상을 선택해주세요.`로 거부되고 기존 Clip이 보존된다; 어떤 Non-portrait 항목에도 Media Operation이 없다. Eligibility는 `presentationHeight > presentationWidth`만 사용하며 자연 크기 기준으로 세로 영상을 오분류하지 않는다.
- Normalization Output Validation을 통과한 Media만 등록하며 명백한 색 변환 실패나 Orientation 손상을 정상 Clip으로 취급하지 않는다.
- Import / Normalization은 Photos 원본을 수정하거나 삭제하지 않는다.
- Photos 원본 삭제가 Project-owned Media에 영향을 주지 않는다.
- Import 취소 또는 실패 시 Project가 손상되지 않는다.
- Normalization 실패가 Valid Source / Staging Media를 파괴하지 않는다.
- Materialization 이후 Metadata Persistence 실패는 Live Process 안에서 Rollback되고 Commit 완료 전 Clip을 정상 UI에 표시하지 않는다.
- Normalization 도중 Process 종료 후 Import는 재개되지 않으며(ADR-047) Project · Clip · Metadata가 변경되지 않고 Replace의 기존 Clip이 보존되며 버려진 Workspace / 부분 출력은 다음 시작의 Idempotent Sweep이 정리한다(Committed Media · Photos 원본 미삭제, Resumable Job / Checkpoint / Background Continuation 없음).
- Cancel / Failure Cleanup은 확인된 Discardable Artifact에만 적용되며 반복 수행해도 정상 Media와 Recovery Candidate를 훼손하지 않는다.
- Project Delete / Replacement 이후 Cancelled / Late Import가 Metadata를 등록하거나 Project를 재생성하지 않는다.
- Import Operation이 사용하는 Media는 Cancellation 요청만으로 삭제되지 않으며 Release와 Safe Classification 이후 정리된다.
- Import 시작 전 Operation-aware Storage Preflight가 5초 이하 전체 Source와 승인된 Pipeline의 Estimate 및 Safety Reserve를 적용하고 부족하면 Materialization / Normalization을 시작하지 않는다.
- Runtime Disk Full 또는 Storage로 인한 Metadata Persistence 실패를 성공으로 표시하지 않고 Photos 원본, 기존 Project Media와 Recovery Candidate를 보호한다.
- Storage 부족 때문에 승인된 1080p-class / 30 fps / SDR Working Media 방향을 자동으로 낮추지 않는다.
- 공간 확보 후 Import를 안전하게 재시도할 수 있다.
- Accepted Set에 Normalization-required 항목이 있으면 확인 화면 없이 Preparation이 자동 시작되고 Blocking Sheet가 정확히 `영상을 준비하고 있어요` / `잠시만 기다려주세요.`와 가시적 Progress(다중 항목 `2/5`)와 `취소`를 보이며, 전부 Phase-5-ready이면 Sheet가 나타나지 않고, 성공 시 Sheet가 자동으로 닫히고 Operation이 완료되며 별도 성공 Alert가 없다.
- `취소` 취소는 임시 / 부분 생성 파일을 모두 제거하고 Project를 만들거나 바꾸지 않으며(Replace 기존 Clip 보존) 제외 성공 안내를 보이지 않는다.
- Runtime Preparation 실패는 Accepted Set 전체의 실패로 처리되어 부분 집합이 Commit되지 않고 파일이 정리되며 정확히 `영상을 준비하지 못했어요` / `프로젝트에 변경사항이 저장되지 않았어요. 다시 시도해주세요.` + `다시 시도` + `취소`를 보이고, Retry는 같은 Accepted Set을 재시도하며 Source 접근 무효 시 Mutation 없이 실패한다.
- Storage Preflight는 어떤 Media 생성보다 먼저 실행되고 부족 시 정확히 `저장 공간이 부족해요` / `영상을 추가하려면 기기의 저장 공간을 확보한 후 다시 시도해주세요.` / `확인`를 보이며 Project / Media를 변경하지 않는다.
- Preflight에서 판별된 Unreadable / Unsupported 항목은 Per-item 제외되고 나머지는 계속되며 정확히 `일부 영상을 추가할 수 없어요` / `읽을 수 없거나 지원하지 않는 영상은 제외되었어요.`(Duration 사유와 복합이면 `일부 영상이 제외되었어요` / `길이 조건에 맞지 않거나 사용할 수 없는 영상은 추가할 수 없어요.`)가 완료된 Operation당 한 번만 표시되고, 취소 / 실패 시에는 제외 성공 안내가 표시되지 않는다.
- Replace는 거부 / 취소 / Storage 부족 / Runtime 실패 어느 경우에도 기존 Clip과 Media를 보존하고 완전 성공 시에만 Atomic하게 교체한다.
- Phase 5의 Phase-5-ready Pass-through, Accepted Set Atomicity, Undo / Redo, Cleanup, Unavailable / Replace 동작이 회귀하지 않는다.
- iPhone 12 Import / Normalization Baseline Measurement Evidence가 재현 가능한 Scenario와 Environment를 식별하며 Phase 13 Profile Approval의 Input으로 보존된다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

촬영 Clip과 Imported Clip이 동일한 Project에서 함께 관리되어야 한다.

Import Production Pipeline이 공통 Media Commit 계약을 따르고 Failure Recovery Integration Test 및 iPhone 12 검증이 완료되어야 한다.

ADR-042의 전체 Source Duration Eligibility(1.0초 미만 거부 / 정확히 1.0초 허용 / 정확히 5.0초 허용 / 5.0초 초과 거부)와 ADR-043 Revision 1의 Non-portrait(Landscape / Square) Preflight 제외, ADR-044의 QuickTime-only Container Preflight 제외(MP4 Import / Remux 없음), ADR-046의 Codec Family Preflight 제외(Unsupported Codec의 Normalization 미도달)와 Direct-camera H.264 Enforcement 회귀가 세 경로에서 검증되고, Revision 3의 다중 선택 Per-item Filtering / 통합 안내 / Accepted Set Atomicity / Replace 보존이 Select Clips · Add · Replace에서 검증되고, ADR-022의 SDR / 30 fps / 1080p-class 및 Framing 보존 계약과 Phase 6 Technical Gate가 충족되어야 하며 HDR / Dolby Vision Import의 iPhone 12 검증 결과 없이 완료로 처리하지 않는다. ADR-049의 경로 판정(Fast Path / 내장 Compositor / SDR Geometry / Preflight 거부)이 Unit · Integration Test로 검증되고 Full-aperture HDR 기기 검증이 최종 Step 4B 통합 후 반복되어야 한다(Dolby Vision A/B는 진짜 Fixture 확보 전까지 Pending으로 명시). — **검증 상태(2026-10-02):** 이 Exit Criterion의 진짜 Fixture 조건은 진짜 `dvvC` Profile 8 · Compatibility ID 4 신호를 가진 `HDR-1`로 충족되었고 소유자 시각 판정은 `PASS — HDR to SDR appearance is acceptable.`이다. 이 결과는 이 Source · 현재 Step 4B 구현(`da1f337`) · iPhone 12 테스트 기기 · 승인된 내장 Full-aperture 정규화 경로에 한정되며 일반 Dolby Vision 인증이 아니고 모든 Dolby Vision Profile · Metadata 변형 · 기기 · Aperture · Rendering 경로 · Source를 보장하지 않는다. 이 Fixture 한정 항목만 충족되었으며 나머지 Phase 6 Exit Criteria, 사용자 Import 흐름 통합, Phase 6 전체는 완료되지 않았다.

ADR-024의 Import Estimate Formula와 Safety Reserve Gate가 구현 전에 승인되고 Preflight / Runtime Disk Full / Recovery-safe Cleanup / Retry Integration Test 및 iPhone 12 Peak Additional Storage 측정이 완료되어야 한다.

Import / Normalization Baseline Measurement는 `ROADMAP.md` 3.14절의 Evidence Contract에 따라 기록되어야 하지만 Final Performance Acceptance Threshold는 Phase 13 Gate에서 승인한다.

해당 화면의 Structural UX Gate는 ADR-042 Revision 4로 구현 전에 승인되었으며, 승인된 Preparation Sheet / 취소 / Retry / Storage 부족 / Invalid Filtering / 통합 안내 계약의 Unit / Integration / UI Test와 기존 Accessibility 검증 결과 및 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 7 — Trim and Framing

ADR-030의 사용자 승인에 따라 가벼운 Clip Text 입력 / 수정은 이 Editing Phase에 포함하고 Text의 Preview / Export 반영은 Phase 8–9가 소유한다.

선택한 Clip에 대해 명시적인 `T` Tool을 사용하며 일반 Tap으로 Text Entry를 열지 않는다.

Font / Position / Size / Duration / Animation 정책과 Metadata / Persistence 및 Shared Composition 연결 계약은 Phase 7 구현 전에 승인하며 복잡한 Text Effect System은 추가하지 않는다.

Text 검증은 Clip 선택 대상의 정확성, 명시적 T 진입, 수정 / Relaunch Persistence, Accessibility와 기존 Clip 관리 동작 보존을 포함한다.

ADR-029 / ADR-042에 따라 Photos Source는 전체 Duration이 `1.0s <= duration <= 5.0s`일 때만 Project에 들어오며(Segment Selection 없음) Camera 정수 Preset은 Import / Trim에 적용하지 않는다. (2026-12-21 대조: 이 문장은 ADR-042 당시 기록이다; 2026-12-18 ADR-058로 5.0초를 넘는 Source는 사용자가 고른 1.0–5.0초 구간으로 가져오며, Re-trim은 가져온 구간 안에서만 가능하다.) 이 Phase의 Trim은 Recorded / Imported Clip 모두 Project-owned Clip Media 범위 안의 비파괴 Metadata Trim(`0 < trimDuration <= 5 seconds`, `trimStart + trimDuration <= sourceDuration`)이며 원본 Source 전체 범위 Re-trim이나 Source Reference는 존재하지 않는다.

Trim은 1.3초 / 2.7초 / 4.5초 / 5.0초 같은 비정수 결과를 허용하고 0 이하 / 5초 초과 Trim 결과를 거부한다(Domain Invariant `0 < effectiveClipDuration <= 5 seconds`; Photos Source Eligibility의 1.0초 최소는 Import 시점 규칙이며 Trim 결과 하한을 별도로 정하지 않는다).

## Goal

모든 Clip의 사용 구간을 조정하고 Imported Video의 Framing을 Project Orientation에 맞게 조정할 수 있게 한다.

## Included

- Lightweight Clip Text 입력 / 수정 (`T`)와 승인된 Persistence 계약

- Recorded Clip Trim
- Imported Clip Trim
- Maximum 5-second Rule
- Thumbnail Filmstrip 또는 단순 Trim UI
- Fill + Crop
- Drag Framing
- Non-destructive Metadata
- Portrait / Landscape Canvas
- Trim Preview
- Individual Clip Effective Edited-result Preview
- Representative Thumbnail Edited-appearance Invalidation

## Explicitly Excluded

- Split
- Duplicate
- Multi-cut
- Fit Layout
- Background Blur
- Professional Timeline
- Advanced Zoom unless separately approved
- Full Project Sequence Preview

## Decision Gate Before Implementation

다음 Open Design Decision을 이 Phase 전에 확정한다.

- Trim과 Crop을 한 화면에서 처리할지
- 두 단계로 분리할지
- Pinch to Zoom을 MVP에 포함할지

### Remaining Structural UX Before Phase 7

- Primary Trim Interaction과 Thumbnail Filmstrip / Scrubbing 구조 및 Time Precision 표현
- 이미 확정된 Drag / Position Framing의 상세 Interaction 구조
- Crop Reset 필요 여부와 Crop UI 구조
- Portrait / Landscape Project에서의 Editing Control 배치

ADR-042에 따라 Phase 6은 Segment Selection 구조를 만들지 않으므로 이 Phase가 Trim Interaction 구조 전체를 소유하며 남은 구조적 선택지는 사용자 승인 전까지 Pending으로 유지한다.

Pinch 포함 여부를 임의로 선택하지 않으며 ADR-022의 Project Crop bake-in 금지와 Metadata 기반 비파괴 Framing 계약을 유지한다.

**2026-12-15 갱신 — Trim만 시작(소유자 지시):** Trim Gate 항목(Primary Trim Interaction, Thumbnail Filmstrip / Scrubbing 구조, Time Precision)은 ADR-053 B안으로 해결되었다(소유자 승인 Mockup).

- 해결: Dock `편집` → Clip Edit Mode(`취소` / `클립 n / N` / `완료`), Filmstrip과 주황 Handle, Clip 자신의 Frame 경계, 표시 0.1초, 최소 0.1초, 선택 구간만 재생, `완료` 한 번 Commit · Undo 한 단계, `취소`는 초안 전체 폐기, 초안이 있으면 `삭제` 비활성, Unavailable Clip은 `삭제`만.
- 저장 구조 감사 결과 Normalized Import의 `sourceDuration`(Working File 길이, Padding 포함)으로는 Re-trim 뒤 받아들여진 범위를 알 수 없어 선택적 `editableEnd`를 추가했다(SwiftData Lightweight Migration, 값이 없으면 첫 Trim이 미Trim 범위를 기록, 줄어든 범위에서 추론하지 않음, `sourceDuration` 의미 불변).
- 아직 Pending(이 갱신이 결정하지 않음): Trim / Crop 화면 구성, Pinch to Zoom, Drag / Position Framing 세부 구조, Crop Reset, Portrait / Landscape Editing Control 배치, ADR-030 Clip Text 정책.
- Phase 7은 Trim만 In Progress이며 Framing · Clip Text가 남아 있으므로 Phase 7 Exit은 아직 아니다; Phase 6과 Phase 8도 닫지 않는다.
- 소유자 iPhone 12 확인(2026-12-16, Phase 7 Trim Debug Build, 덮어쓰기 설치, 기존 Project와 미디어 보존 확인): Trim Handle 조작과 선택 구간 재생은 정상이고 현재 편집 화면 구성은 만족스럽다(저장 없는 Part A 확인).
  - 아직 결과가 없는 Part A 항목(Filmstrip 로딩 속도, 삭제 비활성, 최소 0.1초, 취소 후 복귀, 24 fps Clip의 Handle 단위, 백그라운드 · 오디오 중단)은 열려 있다; 수동 VoiceOver 확인은 계속 보류한다.
  - 2026-12-16 갱신: 위 남은 Part A 항목도 소유자 iPhone 12 확인으로 PASS이다 — Filmstrip Thumbnail이 매우 빨리 뜨고, Trim 초안이 바뀌면 `삭제`가 비활성이며, 최소 선택은 표시 0.1초에서 멈추고, `취소`는 원래 Clip 길이를 유지하며, 24 fps Clip에서 Handle 조작이 자연스럽고, 재생 중단 처리가 정상이다.
  - 수동 VoiceOver 확인은 ADR-054에 따라 Excluded(소유자 결정)이다 — 통과나 보류가 아니다.
- 소유자 iPhone 12 Part B 확인(2026-12-16, 승인된 9-Clip 기기 Project의 Clip 5, 소유자가 직접 조작): PASS.
  - Trim 저장: 시작 · 끝 · 길이가 모두 30 fps Frame 경계에 저장되었고(약 0.5–3.2초, 표시 2.7초), `editableEnd`는 줄어든 범위가 아니라 원래 받아들여진 전체 범위로 기록되었으며 Project 길이와 Thumbnail이 함께 바뀌었다.
  - Undo / Redo가 각각 저장되었고, 전체 재생에서 줄어든 Clip 5가 앞 · 뒤 경계 모두 검은 Frame이나 소리 끊김 없이 재생되었으며, 앱을 완전히 종료하고 다시 열어도 값이 유지되었다.
  - 다시 Trim해 원래 범위로 되돌리자 시작과 길이가 원래 값과 유리수로 정확히 같아졌고(저장 표현의 분모만 다름) Project 길이도 원래와 같아졌다; 끝 Handle은 `editableEnd`를 넘지 못했다.
  - 모든 단계에서 미디어 파일은 바이트 단위로 같았고 다른 Project의 기록은 바뀌지 않았다(비공개 기기 증거 기록); 실제 Normalization 여백이 있는 Clip의 Re-trim 경계는 Simulator Test로만 확인했다.
- **Trim 기기 검증 완료(2026-12-16, 소유자 확인):** Trim Interaction의 iPhone 12 Part A · Part B 항목이 모두 PASS이고 마지막 기기 데이터는 복원 직후 상태와 바이트 단위로 같다.
  - 증거 범위: 24 fps Clip은 소유자의 조작 감각 확인이며, 정확한 1/24초 Frame 단위 이동과 24 fps Clip에 저장된 Trim 값은 기기에서 측정하지 않았다(Unit Test로 확인).
  - 증거 범위: 기기의 Re-trim 경계 확인은 여백 기록이 없는 기존 Clip(`editableEnd`가 첫 Trim에서 원래 범위로 기록됨)에서만 했고, 실제 Normalization 여백이 있는 Clip은 Simulator Test로만 확인했다.
  - Phase 7 전체는 닫지 않는다 — Framing, Pinch, Crop Reset, Control 배치, Clip Text가 Pending으로 남는다; Phase 6과 Phase 8도 닫지 않는다.

**2026-12-16 갱신 — Framing 구현(소유자 승인 Option C-1, ADR-055):** Trim / Crop 화면 구성, Pinch to Zoom, Drag / Position Framing 세부 구조, Crop Reset, Portrait Editing Control 배치가 ADR-055로 해결되었다.

- 구현: 같은 Clip Edit Mode의 `길이 조절 | 구도 조절 | 삭제`, 원본 전체 위 9:16 Crop 사각형(이동 · 네 모서리 크기 조절 · 연속 Pinch), 조작 중 3분할 Grid와 민트 가운데 Guide, `초기화`, 재생 시 실제 Crop 결과, Trim과 Framing을 한 번에 저장하는 `완료`(Undo 한 단계), Framing이 있는 Clip만 Crop한 Thumbnail.
- 저장 Schema 변경 없음(기존 `ClipFraming` Metadata 사용); 기술적 최소 Crop 폭은 Source Pixel 180이다.
- 상태: Simulator 자동 검증 완료, **Needs Device Test** — iPhone 12에서 제스처 감각, 모서리 조작, Pinch · 이동, 가운데 Guide, 3:4 · 9:16 원본, 초기화, Trim과 Framing 동시 편집, Preview · Thumbnail 일치, 저장 · Undo / Redo, 미디어 무결성과 복원을 확인해야 한다; 수동 VoiceOver 확인은 ADR-054에 따라 Excluded다.
- 2026-12-16 iPhone 12 Part A(저장 없음, 소유자 확인 PASS): 9:16 원본에서 이동, 네 모서리 크기 조절(최대 배율 포함), Pinch와 한 손가락 ↔ 두 손가락 전환, 4pt 가운데 맞춤과 Guide, 조작 후 미리보기 반영, 실제 Crop 재생, Trim ↔ Framing 전환, `초기화`의 Trim 초안 유지, `취소`의 저장값 보존이 모두 자연스럽게 동작했다.
  - 현재 Pinch 방향(벌리면 결과 확대 · 사각형 축소)을 소유자가 승인했다.
  - Part A 전후 기기 Snapshot은 모든 Project · Clip 열과 미디어 35개가 같아 저장된 편집 변경이 없다.
  - 3:4 원본 기기 확인은 열려 있다: V1 화면이 노출하는 가장 최근 Project의 Clip은 모두 9:16이며 3:4 Clip은 다른 Project에만 있다.
  - 수동 VoiceOver 확인은 ADR-054에 따라 Excluded다.
- 2026-12-16 iPhone 12 Part B(저장, 기존 9:16 Clip 하나, 소유자 확인 PASS):
  - Framing만 저장: Timeline Thumbnail과 Editor Preview가 바로 Crop 구도로 바뀌고, 전체 재생에서 그 Clip에만 Crop이 적용되며, Clip · Project 길이 · Trim · `editableEnd`는 바뀌지 않았다.
  - Undo / Redo와 실제 Process 재실행 뒤 저장된 Crop이 정확히 유지되었다(앱 전환기 종료로는 Process가 끝나지 않아 재실행은 새 Process로 확인했다).
  - Trim과 Framing을 도구를 오가며 함께 바꾼 뒤 `완료` 한 번으로 한 번에 저장되고, Undo 한 번과 Redo 한 번이 둘을 함께 되돌리고 다시 적용했으며, 재실행 뒤에도 유지되었다.
  - 일반 조작(Trim Handle을 끝까지, `초기화`, `완료`)으로 복원하자 모든 Project · Clip 내용 열이 Part B 이전과 같아졌다(Trim 값과 `editableEnd` 동일, Framing은 기본값을 따로 저장하지 않고 비어 있는 상태로 돌아감).
  - 남은 차이는 SwiftData 내부 버전 기록과 Project 수정 시각뿐이며, 미디어 35개와 다른 Project는 모든 단계에서 바이트 단위로 같았다.
  - 3:4 원본은 소유자가 촬영한 실제 3:4 세로 영상(HEVC, 회전 Metadata 포함)을 일반 Photos 가져오기로 추가해 확인했다(새 DEBUG 경로 없음).
- 2026-12-16 iPhone 12 3:4 Part A(저장 없음):
  - 가져오기는 기존 규칙대로 1080×1440 바로 선 H.264 SDR 30fps Working Media로 정규화되었고, 새 Clip은 구도 없음(기본 가운데 9:16)으로 저장되었으며 기존 Clip과 미디어는 바뀌지 않았다.
  - 소유자는 3:4 원본 위 9:16 사각형의 좌우 이동, 크기 조절, 범위 제한, 가운데 Guide, Crop 재생, `취소` 확인 순서를 마쳤다고 보고했으나 항목별 결과는 따로 보고하지 않았다; 확인 전후 기기 Snapshot은 모든 열과 파일이 같았다.
- 2026-12-16 iPhone 12 3:4 Part B(저장, 가져온 3:4 Clip, 소유자 항목별 확인 PASS):
  - 기본 크기(전체 높이, 확대 없음)의 9:16 사각형을 원본 왼쪽 끝으로 옮겨 저장했다; 화면과 저장 값이 같은 쪽이었고(좌우 반전 없음), Thumbnail과 Preview · 재생이 같은 구도이며 검은 테두리 · 늘어남이 없고 소리와 길이가 정상이었다.
  - Undo는 가운데 기본 구도로, Redo는 왼쪽 끝 구도로 저장되었고, 실제 Process 재실행 뒤에도 유지되었다.
  - `초기화` 후 `완료`로 가운데 기본 구도로 돌아왔고, 모든 Project · Clip 내용 열이 시작 전과 같았다(구도는 비어 있는 상태로 저장, Trim · 길이 · `editableEnd` 동일); 남은 차이는 SwiftData 내부 버전 기록과 Project 수정 시각뿐이며 미디어는 모든 단계에서 바이트 단위로 같았다.
  - 확인한 3:4 Clip은 Project에 남겨 두었다.
- Framing은 9:16과 3:4 모두 iPhone 12 소유자 검증을 마쳤다; Phase 7은 Clip Text가 남아 열려 있다.
- 아직 Pending: ADR-030 Clip Text 정책과 UI, Landscape Editing Control 배치(Landscape는 V1 범위 밖).
- Phase 7은 Clip Text가 남아 Exit이 아니다; Phase 6과 Phase 8도 닫지 않는다.

**2026-12-16 갱신 — Simple Clip Text 구현(소유자 승인 B-1, ADR-056):** ADR-030 Clip Text 정책과 UI가 ADR-056으로 해결되었다.

- 구현: Clip Edit Mode의 `길이 조절 | 구도 조절 | 자막 | 클립 삭제`, Clip별 자막 목록(개수 제한 없음, 삭제 확인), 같은 화면 안의 자막 편집(다섯 스타일 분류, 빈 글자 거부, 끌어 옮기기와 부드러운 Guide 맞춤, 빠른 위치), `이전 클립 자막 복사`, 길이 · 구도 · 자막을 한 번에 저장하는 `완료`(Undo 한 단계), 편집 Preview와 전체 재생의 자막 표시.
- 저장: Clip에 선택 속성 하나(버전이 있는 자막 Data)를 추가했다; 기존 Project는 Lightweight Migration으로 자막 없음이 되며, 손상된 자막 Data는 빈 목록으로 바뀌지 않는다.
- 미디어 · Thumbnail · Filmstrip은 바뀌지 않으며, Export Burn-in은 Phase 9에 남는다.
- 상태: Simulator 자동 검증, **Needs Device Test** — iPhone 12에서 입력 · 키보드, 스타일, 끌어 옮기기와 Guide, 복사, 전체 재생 자막 전환, 저장 · Undo / Redo · 재실행 · 복원을 확인해야 한다; 수동 VoiceOver 확인은 ADR-054에 따라 Excluded다.
- 아직 Pending: Landscape Editing Control 배치(V1 범위 밖).
- 2026-12-16 iPhone 12 설치(`e7af0bd`, 저장 없음): 앱 삭제 없이 업데이트했고, 첫 실행의 Lightweight Migration 뒤 모든 기존 Project · Clip 열과 미디어가 같았으며 기존 Clip은 모두 자막 없음이었다.
  - 소유자 확인: 글꼴을 바꾸면 영어만 바뀌고 한글 · 일본어는 그대로였다(시스템 글꼴 대체가 원인); 이 세션은 Part A 전체 통과가 아니다.
- 2026-12-16 다국어 번들 글꼴(ADR-056 Revision 1, 소유자 승인): 다섯 스타일마다 한글 · 라틴 · 숫자용과 일본어용 원본 글꼴 한 쌍(OFL 1.1, 10개 TTF와 OFL 고지 8개)을 넣고, 한 자막 안에서 글자 묶음마다 글꼴을 고르며, 목록 견본은 `가` / `Aa` / `あ` / `12`로 바뀐다.
  - 자동 검증: 19개 합성 예시 × 다섯 스타일에서 Core Text가 실제로 고른 글꼴 이름 확인, 의도적으로 틀린 연결을 잡아내는 음성 대조, 글자별 실제 픽셀 차이, 윤곽선 · Guide · 재사용 확인.
  - Release Bundle 증가: +33,728,972 bytes (12,305,302 → 46,034,274; 글꼴·고지 33,570,156 bytes, 실행 파일 +158,256 bytes); zip -9 압축 기준 약 3.5 MB → 약 18.1 MB(App Store 실제 다운로드 크기는 미측정).
  - 상태: **Needs Device Test** — iPhone 12에서 실제 글꼴 모양, 광학 크기 · 기준선, 윤곽선, 입력기 조합, 재생 성능을 다시 확인해야 한다.
- 2026-12-16 iPhone 12 글꼴 Build Part A(소유자 수행, 이 Build에서 다시 설치 · 데이터 보존 확인):
  - 소유자 확인 PASS: 다섯 스타일 모두 한글 · 일본어 · 영어 · 숫자가 실제로 바뀜, 글꼴 크기와 시각 균형(Dongle 포함) 수용, 글자색 · 윤곽선 즉시 반영과 두께 차이, 끌기와 화면 안 유지, 가운데 십자 Guide와 놓을 때 사라짐, 여러 자막의 겹치지 않는 시작 위치, 목록 Scroll과 자동 견본, 구도 변경 후 자막 위치 유지, 여러 언어와 이모지 혼합, 자막 다섯 개 재생, 빈 글자 거부, 개별 편집 취소, 자막 삭제 확인, 3:4 Clip의 9:16 결과 안 자막 표시.
  - 해결(소유자 기기 재확인 PASS): 처음에 보고된 가장자리 Guide 미표시는 잘못된 확인 안내(화면 테두리 쪽으로 옮기라고 안내함) 때문이었다; 올바른 안내로 다시 확인한 결과 가로로 끌 때 세로 Guide 세 개(상자 왼쪽 끝 · 가운데 · 오른쪽 끝), 세로로 끌 때 가로 Guide 세 개(위 끝 · 가운데 · 아래 끝)가 모두 나타나고 여섯 정렬 위치가 모두 동작했다; 정렬 로직은 바꾸지 않는다.
  - 개별 결과를 보고받지 않은 항목(통과로 기록하지 않음): 키보드 자동 표시 · 선택지 칸 접힘, 한글 · 일본어 조합 입력 중 표시, 자막 편집 중 바깥 `완료` 비활성, 자막 초안이 있을 때 `클립 삭제` 비활성.
  - Part A 중 소유자가 확인한 저장 두 번(정정 2026-12-17): Part A는 저장 없는 확인으로 계획했으나 소유자가 두 Clip에서 `완료`를 눌러 9:16 Clip 하나에 구도와 자막 네 개, 3:4 Clip에 자막 한 개를 저장했다; 소유자가 이를 확인했고 이 편집을 보존한 기기 상태(T40)를 Part B의 승인된 기준으로 정했다; 다른 Clip · Project, Trim, 길이, 미디어는 그대로다; Guide 재확인 뒤 Snapshot은 T40과 같아 추가 저장이 없다.
- 2026-12-16 iPhone 12 Part B(저장, 글꼴 Build, 소유자 수행 · 기기 Snapshot 검증): 기준 상태는 Part A에서 소유자가 저장한 두 편집(9:16 Clip의 구도와 자막 네 개, 3:4 Clip의 자막 한 개)을 보존한 상태다.
  - B1 PASS: 한 Clip에 자막 두 개(굵은 고딕 · 크게, 고딕 · 작게 · 검정 얇은 윤곽선 · 정중앙)를 한 번의 저장으로 기록; 글꼴 · 크기 · 위치 · 윤곽선이 저장값과 일치한다.
  - B2 PASS: 이전 자막 복사 후 시간만 수정한 두 Clip은 자막마다 새 ID를 갖고 스타일 · 위치가 같으며 글자만 다르다; Clip마다 한 번 저장; 전체 재생에서 자막이 Clip과 함께 깜빡임 · 지연 없이 바뀌고 30 → 24 fps 경계를 포함해 끊김이 없다.
  - B3 PASS: 실행 취소 · 다시 실행이 각각 한 번씩 저장되고 결과가 원래 저장값과 같다; 새 Process로 실제 재실행한 뒤 자막 · 견본(`Aa` / `12`) · 스타일이 유지되고 편집을 열었다 취소해도 저장되지 않는다.
  - B4 PASS: 한 Clip에서 Trim · 구도 · 자막을 함께 바꾸고 `완료` 한 번 = 저장 한 번; `editableEnd`는 원래 받아들여진 끝으로 기록된다; 실행 취소 한 번으로 세 가지가 함께 되돌아가고 다시 실행 한 번으로 함께 돌아온다; 재실행 후 유지되며 끝 Handle은 원래 끝에서 멈춘다.
  - B5 PASS: 앱 조작만으로 Part B 편집을 모두 되돌렸다(소유자가 처음에 두 Clip의 자막 삭제를 빠뜨려 다시 진행했으며 저장 오류는 아니었다); 최종 Snapshot은 기준 상태와 내용 열이 모두 같고, 남은 차이는 B4 Clip의 `editableEnd`(ADR-053의 의도된 잔존)와 SwiftData 내부 버전 · 수정 시각뿐이며, 미디어 36개는 바이트 단위로 같다.
  - 개별 결과를 보고받지 않은 항목(통과로 기록하지 않음): B4 Clip의 실제 재생 구간(약 0.5초 → 3.2초)을 눈으로 확인한 결과; 복원 후 보존 Clip 두 개의 화면 확인(데이터는 같음을 확인).
  - 관찰(기존 Trim 동작, 자막과 무관, 변경 없음): 마지막 Frame 하나만 짧은(19/600초) 작업 미디어에서는 `minFrameDuration`이 Trim 이동 단위가 되어 저장된 시작 · 끝이 실제 1/30초 Frame 시각과 최대 약 5ms 어긋날 수 있다.
  - 상태: Clip Text(B-1)와 다국어 글꼴(Revision 1)의 iPhone 12 Part A · Part B 소유자 수행 검증 완료; Phase 7은 Exit 판정 전이며 Phase 6과 Phase 8도 닫지 않는다; 수동 VoiceOver 확인은 ADR-054에 따라 Excluded다.
- 후속(소유자 요청, 아직 구현하지 않음): 화면 안전 여백(Canvas Safe Margin) 맞춤 Guide(디자인 검토 대기); 둥근 글꼴 견본 칸의 이름표 세로 위치를 다른 네 칸과 맞춤; 자막 테스트가 끝난 뒤 글자색 탭 아래 자막별 불투명도 조절 추가; 마지막 Frame이 짧은 미디어에서 Trim 이동 단위가 실제 Frame 시각과 어긋나는 문제 검토(ADR-053).
- 2026-12-17 자막별 불투명도와 글꼴 선택지 정렬(ADR-056 Revision 2, 소유자 승인): 위 후속 중 불투명도와 둥근 고딕 이름표 정렬을 구현했다.
  - `글자색` 탭 안 Slider(10–100 %, 1 % 단위, 기본 100 %), 자막마다 따로, 자막 전체를 하나로 합성해 한 번 옅게 함, 100 %는 이전과 같은 출력, 크기 · 위치 · 맞춤 · 누를 수 있는 영역 불변.
  - 데이터: SwiftData Schema 변경 없음; 모두 100 %이면 기존 `version 1` 바이트 그대로, 옅은 자막이 있으면 `version 2`(이전 Build는 조용히 값을 잃지 않고 읽기를 거부); 기존 Project는 열기만으로 다시 쓰지 않는다.
  - 글꼴 선택지: 견본은 고정 높이 영역의 잉크 가운데, 이름표는 고정 높이 줄; 글꼴 · 광학 비율 · OFL 고지는 그대로다.
  - 편차: 앱 화면 언어가 한국어 · 영어뿐이라 일본어 이름표 `不透明度`는 넣지 않았다(일본어 화면 지원은 별도 제품 결정).
  - 상태: Simulator 자동 검증 후 iPhone 12 Part A · B 기기 검증 PASS(2026-12-17, 아래); 수동 VoiceOver 확인은 ADR-054에 따라 Excluded다.
  - 기기 설치(2026-12-17): T53(설치 전)은 T52와 같고, 앱 데이터 전체 백업을 확인한 뒤 Debug Build를 삭제 · 초기화 없이 그대로 설치했다; 설치 직후와 첫 일반 실행 뒤 Snapshot에서 모든 Project · Clip 내용, Trim, editableEnd, 구도, 미디어 36개가 같고 Schema 변경이 없다; 기존 자막 데이터는 `version 1` 바이트 그대로이며 다시 쓰이지 않았다.
  - Part A(저장 없음, 소유자가 직접 확인한 항목 모두 PASS): 기존 자막이 100 %로 예전과 같게 보임, 글꼴 선택지 이름표 다섯 개가 한 줄로 정렬, 불투명도가 즉시 반영, 끄는 동안 선택 테두리가 숨었다가 놓으면 돌아옴, 다른 자막은 영향 없음, 굵은 검은 윤곽선의 큰 글자가 30 %에서 합성 흔적 없이 자연스러움, 재생 중 불투명도 유지(깜빡임 · 밝기 튐 · 영상 끊김 · 소리 끊김 없음), 편집 도구를 바꿔도 초안 설정 유지, 안쪽 취소가 적용된 30 % 초안으로 되돌림(80 % 변경 취소), 바깥 취소가 원래 100 % · 크기 · 윤곽선 · 다른 자막을 복원; 이후 Snapshot은 설치 직후 첫 실행 상태와 같아 저장된 변경이 없다.
  - Part B(저장, 모두 PASS): 자막 하나를 40 %로 저장하면 한 번 저장되고 그 Clip만 `version 2`가 되며 그 자막에만 불투명도가 기록됨; 실행 취소 · 다시 실행이 각각 한 번 저장되고 실행 취소는 원래 `version 1` 바이트를 그대로 씀(쓰기 기록으로 확인, 실행 취소 순간의 Snapshot은 없음); 실제 재실행(새 Process) 뒤에도 40 %가 편집 화면 · 미리보기 · 재생에서 유지되고 재실행 · 확인 · 취소는 아무것도 쓰지 않음; 이전 자막 복사가 새 ID로 불투명도와 다른 스타일 · 위치 · 시간을 그대로 복사; 값을 바꿨다가 저장된 값으로 되돌린 뒤 완료하면 저장하지 않음; 앱 조작으로 복원한 최종 상태는 Part B 이전과 같다(해당 Clip 자막 데이터가 원래 `version 1` 바이트와 같고 불투명도 항목이 하나도 없으며, 내부 버전 번호와 수정 시각 외 모든 편집 데이터와 미디어 36개가 같음).
  - 기기에서 검증하지 않은 항목: 10 %에서의 탭 · 끌기 · 맞춤 Guide, 이모지가 함께 옅어지는지, Trim · 구도 재생 화면과 Thumbnail · Filmstrip에 자막이 없는지, 영어 화면(`Opacity`), 이전 Build가 `version 2`를 거부하는지(Unit Test로만 확인), Release Build 기기 실행, Instruments 성능 측정(재생 부드러움은 소유자 관찰), Export(Phase 9 미구현).
  - 남은 후속: 화면 안전 여백 Guide(디자인 검토 대기), Trim Frame 경계 오차 검토(ADR-053).
- 2026-12-17 Landscape 자막 크기(ADR-056 Revision 3, 소유자 승인 · 향후 구현용): 1920 × 1080 Canvas, 짧은 변 기준 크기, 글자 비율을 유지하고 윤곽선 포함 가로 또는 세로 경계에서 멈추는 최대 크기를 기록만 했다; Landscape Rendering · 크기 계산 · UI · Project 생성 · 촬영 · 자동 Test는 구현하지 않으며, 현재 개발은 9:16 Portrait Workflow로 한정하고 ADR-032는 바뀌지 않는다; Landscape 구현은 이후 Phase에서 소유자가 명시적으로 승인할 때까지 Deferred다.
- 2026-12-17 연속 글자 크기 Slider(ADR-056 Revision 4, 소유자 승인 Prototype): `크기` 탭의 세 칸을 0–1000 연속 Slider와 누를 수 있는 기준 눈금 `작게 / 보통 / 크게 / 최대`로 바꾸고, 결과 화면에서 실제로 차지하는 `화면 너비` / `화면 높이` 비율을 표시한다; 9:16 Portrait Workflow만 해당하며 Landscape는 Revision 3대로 Deferred다.
  - 기준 세 크기는 이전 코드로 기록한 다섯 글꼴 × 일곱 문구 × 세 윤곽선 × 세 위치 × 두 화면 크기(1,890개 배치)와 차이 0으로 같다(일회성 비교, Test에는 그중 90개 값을 고정).
  - `최대`는 `크게`의 줄 구성을 유지한 채 잉크 + 윤곽선이 1080 × 1920 너비 또는 높이에 먼저 닿는 크기이며(선택 상자 · 여백 제외), 렌더링 Pixel Test로 화면 밖에 칠해진 점이 없고 제한 축의 양쪽 가장자리에 닿는 것을 확인한다; 컬러 이모지로 시작하는 자막은 글자 상자로 재므로 그쪽에 4 % 이내 여백이 남을 수 있다.
  - 저장: 기준 눈금은 기존 `size` Key(`version 1` / `2` 바이트 그대로), 사이 값과 `최대`만 `sizeLevel`과 `version 3`; 이전 Build는 `version 3`을 거부한다; 열기 · 취소로 다시 쓰지 않는다.
  - 상태: Simulator 자동 검증 후 iPhone 12 Part A · B 기기 검증 PASS(2026-12-17, 아래); 수동 VoiceOver 확인은 ADR-054에 따라 Excluded다.
  - 기기 설치(2026-12-17): 설치 전 Snapshot은 이전 검증 종료 상태와 같고, 앱 데이터 전체 백업을 확인한 뒤 깨끗한 작업 트리에서 새로 만든 Debug Build를 삭제 · 초기화 없이 그대로 설치했다; 설치 직후와 첫 일반 실행 뒤 Snapshot에서 모든 Project · Clip 내용, Trim, editableEnd, 구도, 미디어 36개가 같고, 기존 자막 데이터는 `version 1` 바이트 그대로이며 `sizeLevel` · 불투명도 항목이 생기지 않았다.
  - Part A(저장 없음, 소유자가 직접 확인한 항목 모두 PASS): Slider와 기준 눈금 네 개가 보이고 눈금 사이를 자유롭게 조절(기존 자막 `작게` = `화면 너비 11%`, 사이 값 97 % 확인), 눈금을 누르면 미리보기 즉시 반영, `작게`로 돌아가면 원래 크기 · 위치; `최대`는 `화면 너비 100%`로 양쪽 가장자리에 닿고 가로 가운데 · 원래 세로 위치 유지, 끄는 동안 선택 테두리가 숨었다가 놓으면 돌아옴, 빠른 반복 조절도 부드러움; 세 줄 자막은 `최대`에서 `화면 높이 100%`로 높이를 채우고 줄 구성 유지; 가장자리 근처 자막이 `최대`에서 가운데로 갔다가 `작게`에서 정확히 원래 위치로 돌아오고, `크게` · `보통`은 필요한 만큼만 안쪽으로 제한; 다섯 글꼴 × 가장 굵은 윤곽선의 `최대`에서 글자 · 윤곽선이 잘리지 않고 글꼴을 바꾸면 다시 맞춤, 한국어 · 영어 · 일본어 · 이모지 표시 정상; 불투명도 30 %가 크기 · 위치를 바꾸지 않고 탭 전환 뒤에도 크기 · 불투명도 유지, 안쪽 취소는 적용된 초안으로, 바깥 취소는 원래 상태로 복원; 서로 다른 크기 자막 두 개의 반복 재생에서 흔들림 · 깜빡임 · 영상 · 소리 끊김 없음.
  - 재분류: 위 재생 확인의 마지막은 바깥 취소가 아니라 소유자가 의도적으로 누른 `완료`였고, 그 저장을 Part B 첫 저장 증거로 사용했다.
  - Part B(저장, 모두 PASS): 첫 저장은 한 번이고 그 Clip만 `version 3`이 되며 바꾼 두 자막에만 `sizeLevel`(1000, 672)이 기록되고 나머지 두 자막은 바이트 그대로; 실행 취소는 원래 `version 1` 바이트를, 다시 실행은 첫 저장 바이트를 각각 한 번의 저장으로 그대로 씀(각 순간의 Snapshot으로 확인); 실제 재실행(새 Process) 뒤에도 크기 · 불투명도 · 위치가 미리보기와 편집 화면에서 유지되고 열기 · 취소는 아무것도 쓰지 않음; 이전 자막 복사가 새 ID로 `sizeLevel` · 불투명도 · 다른 스타일 · 위치를 그대로 복사(저장 한 번); 값을 바꿨다가 저장된 값으로 되돌린 뒤 완료하면 DB 파일이 바이트 그대로(저장 없음); 앱 조작으로 복원한 최종 상태는 설치 직후 첫 실행 상태와 내용이 같다(해당 Clip 자막 데이터 바이트 동일, `sizeLevel` · 불투명도 항목 없음, 미디어 36개 동일).
  - 기기에서 검증하지 않은 항목: `최대`에서 이모지 쪽 가장자리 여백(확인한 화면에서는 이모지가 둘째 줄에 있어 판단 불가), 재실행 뒤 사이 값 자막의 정확한 비율 숫자, 첫 저장 직후의 화면 상태(데이터로만 확인), 영어 화면(`Font Size`), 이전 Build가 `version 3`을 거부하는지(Unit Test로만 확인), Release Build 기기 실행, Instruments 성능 측정(부드러움은 소유자 관찰), Export(Phase 9 미구현), Landscape(Deferred).
- 2026-12-17 Clip 원본 소리 음량과 Background Music(ADR-057, 소유자 승인 제품 방향 — 구현 전): Post-MVP였던 Music을 V1로 옮기는 Level 3 변경이며 4.4절에 따라 PRODUCT · FEATURES · DESIGN · ARCHITECTURE · DECISIONS · ROADMAP을 함께 갱신했다.
  - 승인: Clip마다 음량 0–100 %(기본 100 %, 0 %는 무음, Reorder에 함께 이동), Project당 번들 BGM 하나(처음 10곡, Offline), BGM 음량 0–100 %, Clip 경계에서 끊기지 않는 재생, Project 길이에 맞춘 자동 반복 · Fade와 길이 변경 시 재계산, 원곡 전체 Asset 보존, Project 길이 무제한 유지; 10곡 권리는 소유자 확인(Suno Pro 구독, 상업적 사용 확인)으로 기록했다.
  - Proposed(승인 대기): AAC-LC 192 kbps · 48 kHz Stereo `.m4a`, Fade-in 1초 · Fade-out 2초와 짧은 Project의 비례 축소, 반복 Crossfade, 기본 BGM 음량, Gain 여유 기반 Clipping 방지, 화면 배치(`소리` 도구와 Dock `음악` Action).
  - 제안 개발 순서(소유자 승인 전 시작하지 않음): (1) 화면 배치 Mockup과 기술 Parameter 승인 → (2) 번들 Asset 변환 · Catalog 고정 Key · 원본 보존 확인 → (3) Clip 음량: Data · `소리` 도구 · 초안 · 단일 저장 / Undo(Phase 7 Clip Edit Mode) → (4) Preview Audio Mix의 Clip 구간 음량(Phase 8 공유 Builder) → (5) BGM: Data · `음악` 화면 · Project 단위 단일 저장 / Undo → (6) Preview BGM 반복 · Fade · Mixing(Phase 8) → (7) iPhone 12 기기 검증 → (8) Phase 9 Export가 같은 Audio Mix 정의를 사용하고 Preview와의 일치를 검증.
  - 필요한 자동 검증: 음량 범위와 기본값, Lightweight Migration과 기존 Row 무변경, Reorder · 복사되지 않는 Project 설정, Undo / Redo · 변경 없는 `완료` / `적용`의 무저장, 짧은(1 Frame) · 60초 근처 · 곡보다 긴 Project의 반복 · Fade 계산, Offline Render로 구간 음량 · 무음 Clip · 반복 이음매 · Peak ≤ 0 dBFS, Preview와 Export PCM 비교, Bundle에 10곡 존재와 Release 크기 측정, UI · 자동 접근성 · 한국어 / 영어.
  - 기기 검증(iPhone 12): Clip 음량과 BGM 음량 청취, 반복 이음매 · Fade, 무음 스위치 · 중단 · Background, 재생 · Timeline · 자막 동기화 유지, Trim / 삭제 / Reorder 뒤 재계산, 재실행 지속, 성능; 수동 VoiceOver는 ADR-054에 따라 Excluded.
- 2026-12-17 통합 `소리` 화면 구현(ADR-057 Revision 1, Mellow Audio V2 Prototype 승인): 상태 Needs Device Test.
  - 구현: Dock `편집` 옆 `소리` 하나; `원본 소리`(현재 Clip) · `배경음악`(전체 영상) Slider 동시 표시, 음소거 · 복원, Clip 화살표, `현재 클립 반복`(기본 켜짐, 저장 안 됨), 음악 목록(`음악 없음` + 10곡, 미리 듣기, 선택 표시), 재생 중 즉시 반영, 한 번의 `적용` = 저장 한 번 · Undo 한 단계, `취소` 전부 버림, 변경 없는 `적용`은 무저장.
  - 수치: Gain = (음량 ÷ 100)², 음악 처음 40 %, Fade 1초 / 2초(6초 미만 비례), 곡보다 긴 Project만 2초 Crossfade 반복, 음악이 들릴 때만 Mix 전체 상수 Headroom; 번들 AAC-LC 192 kbps 48 kHz Stereo 10곡(약 22.8 MB, Git 밖에서 준비 후 Build 때 포함).
  - Simulator 자동 검증: Unit 전체 1355개(1개 Skip) 실패 0; 402pt UI 전체 118개 중 Dock 변경에 따른 3개 실패를 수정(배치 Test를 새 `소리` 위치에 맞춤, DEBUG 진단 Overlay를 하단 안전 영역으로 이동)한 뒤 영향받은 14개 재실행 모두 통과; 390pt Editor · 소리 · Clip · Trim · Framing · 자막 UI 56개 모두 통과(첫 시도는 자막 Test에서 알려진 Simulator idle 정지로 중단되어 Simulator 재부팅 뒤 Test별 시간 제한으로 재실행); 기기용 Debug · Release Build 성공(새 경고 없음).
  - Release 크기: 이전 Clip Text Build 대비 약 +24.0 MB(번들 음악 10곡 AAC 약 22.8 MB, 나머지 Code); 원본 WAV는 Bundle에 포함되지 않는다.
  - 기기 청취 · 성능 · 실제 데이터 Migration은 미검증.
  - iPhone 12 계획(설치 전 소유자 승인 필요): T75 Snapshot을 T74와 비교 → 앱 데이터 전체 백업 B75 확인(음악 Asset 포함 Build) → 삭제 · 초기화 없는 설치 → 첫 실행 전 T76, 일반 실행 뒤 T77에서 모든 Project · Clip 내용, Trim, editableEnd, 구도, 자막, 미디어 36개가 같고 새 Column은 비어 있으며 기존 Row를 다시 쓰지 않았는지 확인 → Part A(저장 없음: Dock `소리`, 두 Slider 실시간 청취, 음소거 · 복원, Clip 화살표, 경계를 넘는 Slider 조작, 반복 켬 / 끔, 음악 목록 · 미리 듣기 · 겹침 없음, 무음 스위치, Background · 중단, 40 % 기본값 청취, Fade · 반복 이음매 청취, 소리 없는 Clip, 취소) → T78 무변경 확인 → Part B(저장: 한 번의 `적용`, Undo / Redo, 실제 재실행, Trim · Reorder 뒤 음악 재계산 청취, 변경 없는 `적용`, 원래 상태로 복원) → 각 단계 Snapshot으로 저장 횟수 · 값 확인 → 최종 Snapshot을 T74와 비교. 수동 VoiceOver는 ADR-054에 따라 Excluded.
- 2026-12-18 긴 영상 구간 선택(ADR-058, 소유자 승인 Prototype `Mellow-Range`; ADR-042의 5.0초 상한을 대체하는 Level 3 변경 — PRODUCT · FEATURES(F-MVP-019A) · DESIGN · ARCHITECTURE · DECISIONS · AGENTS · RULES · ROADMAP 갱신): 상태 Needs Device Test. Sound 기기 검증보다 먼저 구현하기로 소유자가 정했다.
  - 구현: 1.0초 미만 거부, 1.0–5.0초 전체, 5.0초 초과는 `구간 선택`(Select Clips · Editor Add · 사용할 수 없는 Clip Replace 공통); 화면은 Prototype 배치(원본 미리보기, 시간 · `선택 x.x초`, 초당 43 pt Filmstrip과 주황 Handle, 원본 전체 Overview, `‹ 이전` · `1초에서 5초까지 선택` · `건너뛰기`); 여러 영상은 Picker 순서 유지 · 초안 유지 · 여러 영상일 때만 건너뛰기; `취소`는 선택 전체를 버리고 Replace 취소는 기존 Clip 보존; 고른 구간만 Re-encode(앞 1초부터 읽어 Keyframe이 아닌 위치도 정확히, Audio는 구간만 AAC-LC로); 새 Clip의 Editable End = 구간 길이; Schema 변경 없음.
  - Simulator 자동 검증: Unit 전체 1,387개(1개 Skip) 실패 0 — 실제 파일로 구간을 잘라 Frame 번호와 소리 신호 위치를 확인하는 9개(30초 중간 12–17초, 24 / 60 fps 소수 초, 처음 · 끝 구간, 가변 Frame Rate, AAC, 무음, 회전, HLG → SDR, 126초 원본 121–126초) 포함; 섞인 선택 30 + 4 + 126초 → 12–17초 · 4초 · 121–126초 3개 Clip 순서 · 14초 확인; UI 402pt 전체 107개 실패 0(첫 실행에서 자막 Test 2개가 기존 Simulator 멈춤으로 5분 시간 초과 → 단독 재실행 2개 통과), 390pt 구간 선택 UI Test 5개 통과 · 가져오기 관련 26개 중 25개 통과(1개는 병렬 부하 중 시간 문제로 실패, 단독 3회 연속 통과 · 402pt 전체에서도 통과); 한국어 · 영어 화면 Screenshot은 Git 밖에 보관.
  - Release 크기: 이전 Build(06798ed) 대비 약 +0.9 MB(Code만).
  - 기기에서 검증하지 않은 항목: 실제 긴 여행 영상(4K · HDR · 가변 Frame Rate · 수 분 길이), Filmstrip 반응 속도, 구간 재생 소리, 저장 공간 사용, iPhone 12 성능.
  - iPhone 12 계획(설치 전 소유자 승인 필요): 최신 증거는 T77이다 → T78 Snapshot을 T77과 비교 → 앱 데이터 전체 백업 B78 확인 → 삭제 · 초기화 없는 설치 → 첫 실행 전 T79, 일반 실행 뒤 T80에서 기존 Project · Clip · 자막 · 구도 · Trim · editableEnd · 미디어 36개가 그대로인지 확인(Schema 변경 없음) → 소유자가 자기 여행 영상으로 새 Project를 직접 만든다(기존 36.9초 Project가 대체된다는 소유자 결정, 새 Project는 자동 삭제 · 복원하지 않음) → 구간 선택 기기 확인 → 그 Project를 Sound Part A 기준 Snapshot으로 삼아 Sound 검증을 이어간다.
- 2026-12-18 세 단계 편집 Workflow(ADR-059, 소유자 승인 Prototype `Mellow-Flow-V3`; ADR-057 Revision 1의 진입 · `취소` / `적용` · 반복 기본값을 대체하는 Level 3 변경 — PRODUCT · FEATURES(F-MVP-046) · DESIGN 23b · ARCHITECTURE · DECISIONS · AGENTS · ROADMAP 갱신): 상태 Needs Device Test.
  - 구현: `영상 편집`(Undo / Redo · 제목과 `클립 n / N` · `다음`, 도구 줄 `길이 · 구도 · 자막 · 순서 · 삭제`, Strip 오른쪽 `+`, Dock `소리` 제거) → `소리 편집`(`이전` / `다음`, ADR-057 Panel, 반복 기본 꺼짐, 음악 선택 사항) → `최종 확인`(처음부터 재생, 도구 · Timeline 없음, 크게 보기, `영상 저장` / `공유` 비활성 + 준비 중 안내). `순서` Panel(칸 선택 · `앞으로` / `뒤로` · `완료` = Reorder 한 번), Dock `삭제` 확인 Alert.
  - 저장 규칙: 이동만으로는 쓰지 않음; `소리 편집` 방문 한 번 = 바뀌었을 때만 저장 한 번 · Undo 한 단계; 저장 실패 시 단계와 초안 유지; Schema 변경 없음.
  - Phase 9로 미룸: 실제 Encoding, Photos 저장, 공유 Sheet — `최종 확인`의 두 버튼은 그때까지 비활성이다.
  - Simulator 자동 검증: Unit 전체 1,394개(1개 Skip) 실패 0(새 `EditorStageTests` 7개 포함). 402pt UI 전체 123개 중 116개 통과 · 7개 실패 → 원인 수정(준비 Sheet 아래에서 제목 옆 Clip 번호가 접근성으로 노출되던 문제, 사용할 수 없는 Clip 도구 Test를 새 Dock 기준으로, 삭제 확인 Helper, 한국어 시간 표기 기대값, 비활성 `뒤로` 대비) 뒤 7개 재실행 모두 통과. 390pt 관련 UI 59개 중 55개 통과 · 4개 실패 → 자막 Test 2개는 기존 Simulator 멈춤(5분 초과)으로 단독 재실행 통과, 제목 가운데 허용치(390pt에서 Back + Undo / Redo 때문에 24.5pt 오른쪽)와 Timeline 따라가기 기대값(아래 참고)을 고친 뒤 통과. 한국어 · 영어 배치와 자동 접근성 검사(대비 · 터치 영역 · 설명) 통과; 시스템 삭제 확인 Alert는 Screenshot만 남긴다. 기기용 Debug / Release Build 성공(새 경고 없음); Release 크기 d19a003 대비 약 +0.4 MB.
  - 동작 변화(기기 확인 필요): `+`가 Strip 밖 오른쪽에 고정되어 Strip이 약 50pt 좁아졌다; 390pt(iPhone 12)에서 9개 Clip Fixture의 Clip 7은 이제 가운데 대신 오른쪽 끝에 맞춰진다(가운데 맞춤 규칙은 그대로, Clip 4–6은 가운데).
  - 기기에서 검증하지 않은 항목: 세 단계 이동과 상태 보존, Undo / Redo, `최종 확인` 재생과 크게 보기, 단계 전환 시 소리 겹침 없음, 실제 여행 영상과 소리 균형(ADR-057 청취), 남은 ADR-058 항목.
  - iPhone 12 계획(설치 전 소유자 승인 필요): 최신 증거 T80 → T81 Snapshot 비교 → 전체 백업 B81 → 삭제 · 초기화 없는 설치 → T82(실행 전) / T83(일반 실행) → 기존 36.9초 Project에서 저장 없는 세 단계 확인 → 남은 ADR-058 확인 → 소유자가 Project 대체를 확인한 뒤 직접 여행 Project 생성 → 새 기준 Snapshot → 세 단계 · 소리 · 저장 / Undo · `최종 확인` 확인.
- 2026-12-18 iPhone 12 깨끗한 설치 검증(소유자 승인): 백업 B81 확인 뒤 앱을 지우고 Debug 3517f3c를 새로 설치했다(B81은 복원하지 않고 복구용으로만 보관); 기존 Project 4개 · 미디어 37개는 기기에서 사라졌다(소유자 확인). 기존 설치 위 갱신(Upgrade) 검증과는 따로 기록한다.
  - 소유자 확인 PASS: C1 새 앱 아이콘과 새 실행 화면, C2 권한 안내 · 권한 허용 · 카메라 미리보기와 버튼.
  - 첫 실행 뒤 앱 데이터 3.7 MB(빈 DB, 미디어 · 임시 파일 · 이전 데이터 없음).
  - C3(소유자 여행 영상으로 Project 만들기와 구간 선택)은 소유자가 멈췄다 — PASS가 아니다.
- 2026-12-18 구간 선택 Filmstrip 결함과 미리보기 반응(ADR-058 후속, C3에서 소유자 발견, 소유자 승인 수정 A · B · C): 상태 Needs Device Test, C3는 계속 멈춤.
  - 소유자 관찰: 긴 영상 3 / 5, 4 / 5에서 선택 구간의 Filmstrip이 비어 있고 기다려도 채워지지 않음; 구간을 바꾼 뒤 재생 반응이 늦음; 영상과 소리 재생은 정상. 원본은 다른 iPhone(최신 기종)으로 찍은 1080×1920 HEVC Main 10 · HLG(Dolby Vision 8.4) · 약 30 fps 가변 · Keyframe 약 0.91초 간격이다.
  - 확인된 원인(Simulator 재현): 다음 영상으로 넘어갈 때 칸 요청이 원본 전환보다 먼저 시작되어 이전 영상의 같은 칸 이미지를 받거나 버려졌고 다시 요청하지 않아 영구히 비었다(하드웨어와 무관). 재생 지연의 원인은 기기 측정 전까지 가설이다(끌 때마다 정확한 Seek, Thumbnail 14개 동시 Decode와 경합, 재생 전 Seek 대기).
  - 수정: Filmstrip은 원본 ID와 칸 번호로 묶어 요청 · 저장하고, 다른 원본의 늦은 결과는 버리며, 보이는 칸이 바뀌면 다시 요청한다; 선택 구간 안 · 가운데 가까운 칸부터, 동시에 최대 2개(재생 중 1개, 끄는 중 0개); 칸 시간 범위 안의 Frame만 받아들이고 벗어나면 정확한 Frame으로 다시 뽑는다; 실패는 최대 3번 다시 시도하고 멈춘 뒤 다시 채운다; 빈 칸은 성공으로 세지 않는다; 최대 80장 유지는 그대로.
  - 미리보기: 끄는 동안 구간 안쪽으로만 0.5초 허용 오차의 빠른 Seek(최신 요청만 처리), 손을 떼면 정확한 Frame 한 번; 같은 정확한 위치면 재생 전에 다시 Seek하지 않는다; 이전 영상의 늦은 Seek 완료는 무시한다. `automaticallyWaitsToMinimizeStalling`은 기본값 그대로이며 DEBUG 비교 스위치(`-rangeStallWait=off`)만 있다.
  - 바뀌지 않은 것: 구간 자르기 정확도, 원본 · Working Media 품질, Normalization · HDR 규칙, 소리 동기, 1–5초 규칙, Editor 재생, 최소 기기.
  - DEBUG 측정(`-rangePerfTrace`, Release 제외): 끌기 → 화면 Frame, 손 뗀 뒤 정확한 Frame, 재생 → 첫 재생 Frame(표시 주기 기준 간접 측정), 대기 상태와 이유, 첫 칸 · 보이는 칸 전체, 실패 · 취소 · 재시도, 동시 요청 수, 최대 메모리. 수정 전 기준 Build는 `78581b2`이다.
  - 임시 목표(iPhone 12): 끌기 반응 100 ms, 정확한 위치 200 ms, 재생 시작 300 ms, 첫 칸 300 ms, 보이는 칸 전체 1초, 영구 빈 칸 0, 다른 영상 이미지 0 — 기기 측정 전에는 달성 여부를 말하지 않는다.
  - 자동 검증(2026-12-18, Simulator): 전체 Unit 1,412 통과 · 1 건너뜀 · 1 시간 초과(손대지 않은 Normalizer Test, 단독 3회 반복 모두 통과); 전체 402 pt UI 125개 모두 통과(새 긴 영상 5개 왕복 · 이동 · 크기 조절 직후 재생 포함); 390 pt 구간 선택 UI 5개 통과; 기기용 Debug · Release Build 성공(새 경고 없음), 음악 10개 포함 · WAV 0개, Release에 DEBUG 측정 문자열 없음, Release 크기 약 70.2 MB(이전 약 70.0 MB). 실제 HEVC Main 10 · HLG Test 파일로 칸 채움을 확인했다.
  - 열린 접근성 발견: 색이 강한 Test 영상 위에서 `다음` / `완료` 유리 Toolbar 버튼의 대비 감사가 실패한다(새 5개 영상 Test는 감사 없이 화면만 기록); 기존 구간 Test의 감사는 통과한다. 기기 화면에서 따로 확인한다.
  - 기기 측정 · 수정 · 소유자 결정(2026-12-20): 구간 화면과 미리보기 반응은 소유자 확인 완료; 고른 구간의 가져오기 확정 · 4K 긴 원본은 Needs Device Test.
    - 새 결함(iPhone 12 Release에서 소유자 발견, 재현으로 확인): 긴 영상을 고르면 구간 화면이 약 1–2초 안에 저절로 닫히고 취소로 처리되었다(가져온 것 없음, Project 변경 없음). Photos Picker가 닫히는 동안 잠깐 다시 붙으면서 SwiftUI가 구간 화면 내용을 버리고 다시 만들었고, 버려진 화면의 `onDisappear`가 Session을 취소해 작업 사본이 지워졌으며, 다시 만든 화면은 파일을 찾지 못해 닫혔다(시스템 Log 순서로 확인).
    - 수정(`c414953`, Test `c583564`): `onDisappear`는 그 화면의 Player와 Filmstrip만 정리하고 Session을 끝내지 않는다; Session은 자기 버튼, 시스템의 화면 닫힘, 시작한 화면이 사라질 때만 끝난다. 시간 기반 우회와 길이 제한은 없다. 실제 구간 화면을 세 번 다시 만드는 Test는 수정 전 실패하고 수정 후 통과한다; iPhone 12 자동 선택 18회(긴 영상 하나 · 둘 · 셋, 29초–3분 19초)가 모두 열린 채 유지된 뒤 취소로 끝났고, 홈으로 나갔다 돌아오기와 열기 · 취소 10회도 정상이었다.
    - 미리보기 반응(`2f3d1a7`): 가장 느린 경우는 끄는 동안의 빠른 Seek가 최대 약 2초 걸리고 손을 뗀 뒤의 정확한 Seek가 그것을 기다린 것이었다. 이제 정확한 요청은 진행 중인 빠른 Seek를 대체해 바로 보내며, 진행 중인 정확한 Seek는 끊지 않고, 허용 오차 0을 유지하며, 늦은 완료는 무시한다. iPhone 12 Debug에서 같은 절차로 비교했다(이동 156회씩, 그중 큰 끌기 36회씩, 손을 뗀 시점부터 정확한 Frame까지): 큰 끌기 중앙값 1.05초 그대로, 상위 10 % 1.82 → 1.34초, 최대 2.11 → 1.74초. 남은 시간은 긴 GOP 10비트 HEVC의 정확한 Frame Decode 자체다. 측정 원본은 모두 1080p HEVC 10비트 HLG였고 4K · SDR 긴 원본은 측정하지 않았다; Frame 시각은 간접 측정이다.
    - 소유자 확인과 결정(2026-12-20, iPhone 12 Release `2f3d1a7`): 긴 영상 하나와 여러 개, 작은 · 큰 이동, 손을 뗀 뒤 반응, 영상 · 소리 재생, 취소 뒤 Project 변경 없음을 확인했다(성공). 두 개선을 승인하고 현재 구간 미리보기 반응을 V1에서 받아들이며 추가 최적화는 하지 않는다. 기기의 저장 Project와 미디어는 모든 설치 · 측정 전후에 같았다.
    - 남은 것: 고른 구간을 실제로 가져오는 확정(`완료`)과 가져온 구간의 소리, 4K 긴 원본. iPhone 12의 하나뿐인 Project를 바꾸지 않도록 별도 기기와 Project에서 확인하며, 기기 배정 예외는 소유자 승인 사항이다. (2026-12-21 대조: 기기 배정 예외는 2026-12-20 소유자 승인으로 Phase 8에 기록되었고, 확정 · 가져온 구간 소리 · 4K 긴 원본의 정확성은 iPhone 14 Pro P1 · P2a · P2b에서 통과했다; iPhone 12의 4K 긴 원본 성능은 측정하지 않았다 — 아래 "증거 대조 — 2026-12-21".)
- 2026-12-18 소리 편집 Slider 실시간 왜곡(ADR-057 Revision 2, 소유자 iPhone 12 발견, 소유자 승인 방안 A): 상태 Needs Device Test.
  - 소유자 관찰(Build `3f4063d`): 재생 중 원본 소리 또는 배경음악 Slider를 움직이면 지직거림 · 끊김 · 먹먹함; 손을 떼면 바로 깨끗함; 손대지 않은 재생은 깨끗함.
  - 분리 시험(실험 Branch `experiment/live-audio-gain`, DEBUG 전용, 기기 데이터 변경 없음): 지금 방식은 간헐적으로 깨짐; Slider 화면만 움직이면 깨끗함; 같은 값의 Mix를 40 ms마다 225회 교체해도 깨끗함; Slider 없이 음악 값을 바꿔 교체하면 계단식(914회) · 80 ms 경사(823회) 모두 원본 소리가 들리는 Clip에서 깨짐; 유지형 Tap은 깨짐 없이 바로 따라옴(소유자 청취). 결론: 값이 바뀐 Mix로 교체하는 것이 원인이며 경사를 부드럽게 해도 해결되지 않는다.
  - 수정: Composition마다 Mix를 한 번만 설치하고(고정 곡선 + 유지형 Tap) Slider 값은 절대 Gain으로 Tap에 보낸다; 15 ms 선형 Glide, Clip 경계 · Seek에서는 바로 그 값; 구간 단위 vDSP 처리, 실시간 Thread에서 할당 · 대기 Lock 없음; Trim Preview는 그대로(Build 때 한 번 적용).
  - 바뀌지 않은 것: 화면과 조작, 음량 곡선, Clip별 음량 · 0 % 음소거 · 복원, Fade · 반복 · Crossfade, Headroom, Undo · Redo · 저장, Export 계약(값이 자리 잡으면 저장 Mix와 같음 — Test로 확인).
  - 기기에서 아직 확인하지 않은 것: Release Build CPU, 실제 체감 반응 지연, 빠른 왕복의 연속성, 저장값 0 % 원본을 올렸을 때 들리는지(시제품 Trace에서 Gain은 0.98까지 올랐으나 소유자에게는 들리지 않았다 — 그 Clip의 원본은 평균 −32.5 dB, 음악 100 %는 −17.3 dB라 가려졌을 가능성, 미확인).
  - 자동 검증(`1479fcb` · `fd6f9c8`): 전체 Unit 1,426개 통과(1개 기존 Skip); 전체 UI(402pt) 125개 중 124개 통과, `testCaptionCancelLevelsAndRowDeleteConfirmation` 1개가 "앱 애니메이션 완료 알림"을 60초씩 기다리다 시간 초과 — 단독 재실행 3회 모두 통과(약 57초, 이전 실행과 같음), 일시적 현상으로 기록; 기기용 Debug · Release Build 성공(새 경고 없음), Release 70,224 KB, Release에 시험 전용 문자열 없음. Tap 처리 비용은 Simulator Debug에서 4,096 Frame Stereo Buffer당 약 6 µs(기기 Release 측정 전).
  - iPhone 12 Release 검증(`bfb787a`, 앱 삭제 없이 덮어 설치, 소유자 청취 · 조작): 설치 전후 Project · 미디어 5개 동일; 재생만 할 때 깨끗함, 배경음악 · 원본 Slider를 15초씩 빠르게 왕복해도 지직거림 · 먹먹함 · 끊김 없음, 소리가 바로 따라옴(PASS); 저장값 0 %인 Clip 원본을 0 → 100 → 0 %로 움직이면 0 %에서 사라지고 100 %에서 잘 들림 — 배경음악 100 %에서도 들림을 소유자가 확인(PASS); 음악 Fade-in · Clip 전환 · Seek 직후 · Fade-out에서 Slider를 움직여도 깨짐 · 튐 · 끊김 · 급변 없음(PASS); 실행 취소 · 다시 실행이 각각 저장 1회, 앱 재실행 후 저장값 유지(PASS); 마지막에 설치 전 내용으로 복원.
  - 직접 측정(Release, Instruments Time Profiler, 앱 Process만 — 시스템 오디오 Process 제외): 탭 Callback이 오디오 처리 Thread에서 72번 Sample되어 탭 경로가 동작함을 확인, 음량 계산 자체는 Core 하나의 약 0.01 %; Mix 교체 함수는 Sample되지 않음(Inline 가능성이 있어 간접 증거); 재생 · Slider 조작 중 CPU 5초 구간 중간값 약 21 %, 상위 5 % 약 35 %, 최대 36 %(대부분 화면 갱신). 이전 Debug 수치는 참고값이며 비교하지 않는다.
  - 남은 기기 확인: 음악 반복 · Crossfade 구간(더 긴 별도 Project 필요 — 현재 여행 Project는 바꾸지 않음). 소유자 관찰: 소리 Slider 손잡이가 손가락보다 약 3 % 늦게 따라옴(iOS 기본 Slider, 이번 변경과 무관, 별도 관찰 항목).
- 2026-12-18 별도 추적(ADR-057 Revision 2와 무관): 소리 편집에서 `현재 클립 반복`을 켰는데 재생이 다음 Clip으로 넘어가는 현상(소유자 관찰, 실험 Build Trace에서 처음으로 되돌아간 반복과 끝까지 재생이 함께 보임). 상태 Needs Device Test(수정 `db77834`, Test `02dc384`).
  - 원인(재현으로 확인): Editor는 재생 중 활성 Clip을 선택으로 따라가고(`onActiveClipChange` → `select`), 반복 대상은 선택한 Clip이다(`soundLoopClipID` → `setLoopClip`). 반복 Clip의 끝 시각에서 Player가 보고하는 위치(끝 시각에서 멈춘 시간 보고, 화면 갱신의 표시 시각 예측)는 다음 Clip의 시작과 같은 시각이라 다음 Clip이 활성이 되었고, 선택과 반복 대상이 그 Clip으로 옮겨져 재생이 그 Clip으로 Seek했다. 실제 재생이 끝을 넘은 것이 아니라 선택이 잘못 바뀐 것이 재생 이동을 일으켰다(둘 다 일어남). 끝 알림보다 이런 보고가 먼저 오는지에 따라 간헐적이다.
  - 재현: Controller Test(화면 연결을 그대로 흉내 냄)에서 7개 모두 실패; Simulator 실제 재생 UI Test(`testSoundRepeatStaysOnTheSelectedClipDuringPlayback`)가 수정 전 3회 모두 "클립 1 → 클립 2"로 실패, 수정 후 통과.
  - 수정: 반복 중에는 반복 Clip 구간 밖의 재생 보고가 활성 Clip을 바꾸지 않는다; 끝 알림이 Clip 시작으로 되돌리고 재생을 이어 간다. 사용자 이동(Clip 화살표 · Thumbnail · Scrub)은 그대로 반복 대상을 바꾼다; 반복 끄기는 연속 재생으로 돌아간다. 유지형 Tap · 음량 · 음악 정의 · 화면은 바뀌지 않는다.
  - 기기에서 아직 확인하지 않은 것: iPhone 12에서 여러 번의 반복 주기, 첫 · 마지막 Clip, 반복 중 Slider와 Clip 이동.
  - 자동 검증(2026-12-19, `8b1841d`): 전체 Unit 1,434개 통과(1 Skip, 반복 7 + 단계 1 추가), 전체 UI 126개 통과(402pt, 새 반복 재생 Test 포함), 기기용 Debug · Release Build 성공(새 경고 없음; Release 경고 3개는 기존 Camera 경고), Release Binary에 Test 문자열 없음, `git diff --check` 통과. 기기 설치는 하지 않았다.
  - iPhone 12 설치(2026-12-19, 소유자 승인): Release `9849efe`를 앱 삭제 없이 덮어 설치하고 일반 실행했다; 설치 전 백업을 검증했고 설치 · 실행 후 저장된 Project · Clip · 미디어가 설치 전과 같다.
  - iPhone 12 소유자 확인(2026-12-19, Release `9849efe`), 소유자가 직접 확인한 항목만 기록한다:
    - 첫 Clip 30초 이상 반복: 계속 첫 Clip, 다음 Clip 영상이 보이지 않음, 소리 섞임 없음, 반복 중 멈춤 · 끊김 없음 → PASS.
    - 중간 Clip 30초 이상 반복: 계속 같은 Clip, 다음 Clip 영상이 보이지 않음, 소리 섞임 없음 → PASS.
    - 마지막 Clip 30초 이상 반복: 다른 Clip 소리 섞임 없음, Project 끝에서 멈추지 않고 반복 → PASS. Clip 번호 유지와 다른 Clip 영상 노출 여부는 따로 보고되지 않아 미검증.
    - 반복 중 Clip 화살표로 Clip 변경: 반복 대상이 바뀐 Clip으로 옮겨짐, 앞뒤 Clip 영상이 보이지 않음, 소리 튐 · 이전 Clip 소리 남음 없음 → PASS.
    - 반복 끄기: Clip이 차례로 이어지고 Clip 번호가 따라 바뀜, Project 끝에서 멈춤 → PASS.
    - 반복 중 배경음악 · 원본 음량 Slider: 지직거림 · 먹먹함 · 끊김 없음(이전 왜곡이 재발하지 않음), 반복 대상이 바뀌지 않음 → PASS. 소리가 손 움직임을 약 0.1초 뒤에 따라온다(소유자 추정, 관찰).
    - 저장: Slider 확인 뒤 `이전`에서 저장이 일어나지 않았다(저장 기록 · 값 · 미디어가 설치 전과 같고 실행 취소가 켜지지 않음); 마지막 Slider 위치는 보고되지 않았으므로 원래 값에서 끝났을 것으로 추정한다. 기기 내용은 설치 전과 같아 복원이 필요 없다.
  - 열린 관찰(새 결함 후보, 아직 수정하지 않음): 반복이 Clip 처음으로 돌아갈 때마다 약 0.2–0.3초 멈췄다가 재생된다(소유자 추정, 첫 · 중간 · 마지막 Clip과 직접 바꾼 Clip 모두 같음); 반복을 끈 연속 재생의 Clip 전환에서는 멈춤이 없다. 반복 이음매는 끝 지점에서 Player가 멈춘 뒤 처음으로 Seek해 다시 재생하는 방식(`54dbee7`부터 같음, 이번 수정과 무관)이라 Seek 시간이 그대로 들리는 것으로 보인다(가설, 측정 전). 개선은 별도 승인 후 진행한다.
  - 측정과 결정(2026-12-20, 소유자 결정): 반복 이음매는 240 fps 촬영으로 약 0.58–0.67초 멈추고 그동안 소리가 끊긴다(위 0.2–0.3초 추정의 약 두 배). 그중 약 0.3초는 Player의 끝 알림 → Seek → 재시작 자체이고, 약 0.33초는 실시간 음량을 위한 유지형 Audio Tap이 재시작에 더하는 지연이다(Tap을 뺀 DEBUG 비교에서 약 0.32초로 줄었고 화면 · 소리 · 동기화 문제는 없었다; `playImmediately`는 효과가 없었다). 소유자 결정(2026-12-20): 이 멈춤은 V1에서 받아들이는 알려진 Preview 성능 특성이며 출시를 막는 결함이 아니다; 끊김 없는 Clip 반복은 V1 요구사항이 아니고 추가 조사나 구현은 하지 않는다. 증거는 사용자 의견에 따른 향후 최적화를 위해 보존하며 실시간 음량 동작, 15 ms 전환과 검증된 재생 정확성은 바꾸지 않는다. DEBUG 전용 진단 Commit `128fb99` · `155fe26`은 Push하지 않고 로컬에 보존한다. iPhone 12는 Release `b62904e`(Code는 `9849efe`와 같음)로 앱 삭제 없이 복원했고 저장된 Project · 미디어는 설치 전과 같다. 원본 증거는 공개 Repository 밖에 비공개로 보관한다.
- 이후 계획(소유자 원칙 승인, 별도 승인 전 실행하지 않음): 자막 검증이 끝난 뒤 백업 · 복원 준비를 갖추고 앱을 새로 설치하여 새로 촬영한 미디어로 첫 사용자 경험 전체를 확인한다.
- 검증 기기(2026-12-19 소유자 결정): iPhone 14 Pro를 향후 실기기 검증 대상에 추가할 예정이다. 최소 지원 기기와 공식 품질 기준은 iPhone 12로 유지한다.
- Phase 7은 Clip Text 기기 검증 전까지 Exit이 아니다; Phase 6과 Phase 8도 닫지 않는다. (2026-12-21 대조: 이 문장은 작성 시점의 상태다 — Clip Text 기기 검증은 2026-12-16 / 17 iPhone 12 Part A · B로 끝났다; Phase 7은 지금 ADR-057 · ADR-058 · ADR-059의 남은 항목과 아래 "증거 대조 — 2026-12-21"의 미해결 항목 때문에 Exit 전이다.)

### 증거 대조 — 2026-12-21 (문서 · 증거 대조, 새 기기 실행 없음)

이 절은 Phase 6 "증거 대조 — 2026-12-21"과 같은 근거 · 분류로 Phase 7(ADR-057 · ADR-058 · ADR-059 V1 추가 포함)의 남은 항목을 대조한 것이며 어떤 Gate도 닫지 않는다.
"검증 완료(소유자 관찰)"는 소유자의 기기 관찰이 긍정으로 기록되어 더 시험할 것이 없다는 뜻이며 항목 종료는 소유자 확인을 기다린다.

(2026-12-21 G-0 갱신: 아래 표의 분류는 소유자 G-0 결정에 따라 여섯 분류로 바꾸었다 — **검증 완료 (증거)**, **소유자 수용 (조건부)**, **기기 확인 대기**, **마일스톤 예외 (연기)**, **문서 정리 완료**, **미해결**; 결정과 남은 조건은 Phase 8 "G-0 결정 (2026-12-21, 내부 RC 마일스톤)"을 따르며 이 분류는 어떤 Gate도 닫지 않는다.)

| # | 요구 | 분류 | 증거 | 남은 것 |
| --- | --- | --- | --- | --- |
| 7-1 | ADR-058 구간 가져오기 | 마일스톤 예외 (연기) | iPhone 12 Release `2f3d1a7`: 구간 화면 유지 · 이동 · 반응 · 재생 · 취소(소유자 확인, 자동 선택 18회, 위); S1 Block 5: Filmstrip 빈 칸 재발 없음; iPhone 14 Pro P1(1080p H.264 90초): 확정 2.6초, 저장 Clip 1080×1920 H.264 30 fps AAC 5.000초, 시작 위치가 화면 구간과 일치, A/V 차이 1 Frame 미만; P2a(4K HEVC 10비트 HLG) · P2b(4K HEVC SDR): 1080×1920 SDR 30 fps 5.000초, A/V 차이 1 Frame 미만; P5: 4개 혼합 선택이 구간 단계 한 번으로 처리 | iPhone 12의 4K 긴 원본 성능은 측정하지 않았다(iPhone 12 Library에 4K 긴 영상이 없음; iPhone 14 Pro 결과는 iPhone 12 성능 근거를 대신하지 않는다); 가져온 구간 소리의 소유자 청취 기록 없음(A/V 차이는 자동 측정); 사용할 수 없는 Clip Replace 경로의 구간 확정은 기기 기록 없음 — G-0(2026-12-21) A9: iPhone 12 4K 긴 원본 성능만 내부 RC 마일스톤에 한해 연기; 정확성 요구는 필수로 남는다(아래 7-1a) |
| 7-1a | 7-1의 G-0 밖 남은 정확성 항목: 가져온 구간 소리, 사용할 수 없는 Clip Replace 경로의 구간 확정 | 미해결 | 7-1의 A/V 자동 측정 | G-0 결정에 포함되지 않았다 — 소유자 청취 기록 · Replace 경로 기기 기록이 없다; 처리 결정 필요 |
| — | 구간 미리보기 반응 | 소유자 수용 (조건부) | 소유자 결정(2026-12-20, 위): V1에서 받아들이고 추가 최적화 없음 | V1 범위에서 수용(2026-12-20); G-0 항목 아님 |
| — | 구간 화면 `다음` / `완료` 유리 Toolbar 대비 감사 실패(위 2026-12-18) | 마일스톤 예외 (연기) | Simulator 감사 | 판정 · 수정 결정 — G-0(2026-12-21) A10: 내부 RC 마일스톤에 한해 연기; 감사 실패는 열린 채 남는다 |
| 7-2 | ADR-057 소리 남은 항목: 음악 목록과 미리 듣기 겹침, `음악 없음`, 음소거 · 복원, 무음 스위치, 중단 · Background, 소리 없는 Clip, Trim · Reorder 뒤 재계산, 40 % 기본값 청취 | 미해결 | Unit Test; iPhone 14 Pro 소유자 세션 자동 준비(음악 · 기본 40 % 설정, 청취 위치 확인)만 됨; 실시간 음량 Revision 2의 iPhone 12 Release PASS(2026-12-18, 위)는 별도 완료 항목 | 소유자 청취 세션(iPhone 14 Pro, `소리 편집`에는 취소가 없으므로 iPhone 12 제외) — G-0(2026-12-21) A11: 승인된 300 ms 원본 소리 끝 Fade가 회귀 Test와 기기 청취를 통과한 뒤에만 종료한다; 다른 청취 항목은 7-2b에서 통과(무음 스위치는 7-2a); 2026-12-21 청취 기록에는 중단 · Background와 Trim · Reorder 뒤 재계산의 별도 항목이 없다(Unit Test만) |
| 7-2a | 무음 스위치를 켠 상태의 소리 편집 재생 | 검증 완료 (증거) | iPhone 14 Pro OS-1 Block 3(2026-12-21): 무음 스위치를 켜도 소리가 계속 났다 — ADR-052 Audio 규칙("미리보기 소리는 iPhone 무음 스위치와 관계없이 재생", `.playback`)과 일치하며 iPhone 12(2026-12-15) PASS와 같다; 소유자도 의도한 미리보기는 무음 모드에서도 들리는 동작을 선호 | 결함 아님 |
| 7-2b | 2026-12-21 청취 확인(음악 첫 선택 50 % 빌드 `a447a59`, iPhone 14 Pro 별도 Test Project, 항목마다 소유자 판정) | 검증 완료 (증거) 7개 · 미해결 1개 | Crossfade 1 · 2 PASS(이음매를 느끼지 못함); 무음 Clip 동안 음악만 · 30 → 24 fps 전환 끊김 없음 PASS; 원본 · 음악 음소거 · 복원 PASS; 미리 듣기 전환 겹침 없음 PASS(저장값 변화 없음); `음악 없음` 원본만 PASS; 50 % 균형 "적당함" PASS; 끝 Fade-out: 음악 자체는 자연스럽게 작아짐 PASS(마지막 Clip 원본 음소거 진단), 그러나 마지막 Clip 원본 소리는 Fade 없이 Project 끝에서 끊겨 소유자 FAIL 판정 — ADR-057 사양 동작이므로 결함이 아니라 열린 결정 | 끝 Fade-out의 열린 결정은 2026-12-21 소유자가 300 ms 원본 소리 끝 Fade 제안을 승인하여 7-2(A11)로 넘어갔다 — 구현 · 회귀 Test · 기기 청취 전까지 미해결; 앞선 40 % 청취 블록은 판정 없음으로 근거에서 제외 |
| 7-3 | 음악 반복 2초 Crossfade | 검증 완료 (증거) | Crossfade · 반복 Unit Test; iPhone 14 Pro Test Project 187.6초 준비; 7-2b Crossfade 1 · 2 소유자 청취 PASS(2026-12-21) | G-0(2026-12-21) A12: 종료 |
| 7-4 | ADR-059 세 단계 | 검증 완료 (증거) | iPhone 12 S1 Block 2(Release `b62904e`): 선택 Clip 유지, 단계 전환 시 소리 겹침 없음, `최종 확인` 0:00 시작, 크게 보기, `영상 저장` / `공유` 비활성 안내, 복귀 뒤 선택 유지 · Undo 비활성 모두 긍정; 순서 · 삭제는 iPhone 14 Pro P6 | G-0(2026-12-21) A13: 종료 |
| — | 390 pt 9개 Clip Strip 배치(위 ADR-059 동작 변화) | 검증 완료 (증거) | Simulator만(390 pt UI Subset) | G-0(2026-12-21) A14: 배치 검증에 한해 종료(Simulator 증거 수용을 이 문서에 기록); 기기 Dynamic Type 등은 A5 |
| 7-5 | Representative Thumbnail 갱신(Physical Device Test) | 소유자 수용 (조건부) | iPhone 14 Pro P7: 같은 Session 안 Trim 뒤 Undo → Projects 화면 이미지 동일(거리 0.0), Trim 유지 → 바뀌고 유지(1.95); Unit · UI Test | G-0(2026-12-21) A15: Phase 8 기기 배정 예외에 7-5를 추가 승인 — iPhone 14 Pro 결과는 정확성 근거이며 iPhone 12 성능 근거를 대신하지 않는다 |
| 7-6 | 마지막 Clip 반복 이음매 | 검증 완료 (증거) | S1 Block 3: `5 / 5` 유지, 다른 Clip Frame 없음, 반복 끄면 끝에서 멈춤 | G-0(2026-12-21) A16: 종료 |
| — | 반복 이음매 약 0.6초 멈춤 | 소유자 수용 (조건부) | 소유자 결정(2026-12-20, 위) | V1 Preview 성능 특성으로 수용(2026-12-20); G-0 항목 아님 |
| 7-7 | 자막 남은 항목 | 마일스톤 예외 (연기) | S1 Block 4(Release `b62904e`, 저장 없음): 10 %에서 탭 · 끌기 · 가운데 Guide, 이모지가 글자와 함께 옅어짐, `길이` · `구도` 재생과 Filmstrip에 자막 없음 모두 긍정 — 위 2026-12-17 불투명도 "기기에서 검증하지 않은 항목" 중 이 항목들과 Release 기기 실행이 채워졌다 | 영어 화면은 자동 Test만, Thumbnail의 자막 없음은 따로 보고되지 않음; 위 크기 Revision 4 "기기에서 검증하지 않은 항목"(`최대`의 이모지 쪽 여백, 재실행 뒤 사이 값 등)은 기록 없음; 항목 종료 소유자 확인 — G-0(2026-12-21) A17: 남은 확인은 자막 내용 · Export 정확성에 영향이 없는 조건으로 내부 RC 마일스톤에 한해 연기; 기기에서 긍정인 핵심 동작은 증거로 남는다 |
| — | Trim · Framing(9:16 · 3:4) · Clip Text B-1 · 글꼴 · 불투명도 · 크기 Part A · B | 검증 완료 (증거) | 2026-12-16 / 17 iPhone 12(위) | 없음 |
| — | Physical Device Test의 "16:9 Project" | 문서 정리 완료 | ADR-032로 시험할 수 없음 | G-0(2026-12-21) A18: ADR-032에 따라 V1 적용 제외로 기록(Physical Device Test 항목에 날짜 주석) |
| — | 수동 VoiceOver | 소유자 수용 (조건부) | ADR-054 | ADR-054 범위; G-0 항목 아님 |
| — | Dynamic Type · Reduce Motion 기기 확인 | 마일스톤 예외 (연기) | Phase 6 6-5와 같음 | G-0(2026-12-21) A5: 내부 RC 마일스톤에 한해 연기 |
| — | 7-1 확정의 기기 배정 | 소유자 수용 (조건부) | Phase 8 "기기 배정 예외(2026-12-20)" | iPhone 12 성능 근거는 별도 |

소유자 결정이 필요한 것:

1. 7-1: iPhone 12 4K 긴 원본 성능을 확인할지(예: 합성 4K 파일을 iPhone 12 Photos에 넣고 구간 단계를 `취소`까지만 — Photos Library에 파일이 추가되므로 별도 승인) 또는 미측정을 기록한 채 받아들일지; 가져온 구간 소리 청취를 7-2 세션에 넣을지.
2. 7-2 · 7-3: iPhone 14 Pro 청취 세션 실행과 40 % 기본값 판정.
3. 7-4 · 7-6 · 7-7: 소유자 관찰 긍정 항목의 종료 확인과 7-7 크기 Revision 4 잔여 항목의 처리.
4. 7-5: iPhone 14 Pro 결과를 근거로 쓰는 기기 배정 예외 추가 여부.
5. 390 pt 9개 Clip 배치의 Simulator 증거 수용을 이 문서에 기록할지.
6. "16:9 Project" 기기 항목의 V1 적용 제외 여부.
7. 구간 화면 유리 Toolbar 대비 감사 실패의 판정.
8. Phase 7 종료 또는 남는 항목의 Exception and Replanning 기록 — 이 대조는 종료를 판정하지 않는다.

(2026-12-21 G-0: 위 결정 요청은 Phase 8 "G-0 결정 (2026-12-21, 내부 RC 마일스톤)"에서 항목별로 처리되었다; 남은 조건은 그 절을 따르며 Phase 7은 닫히지 않았다.)

## Implementation Tasks

1. `trimStart`와 `trimDuration` Editing State를 구현한다.
2. Trim 범위가 5초를 초과하지 않도록 한다.
3. Recorded Clip Re-trim을 구현한다.
4. Imported Clip Re-trim을 ADR-042에 따라 Project-owned Clip Media 범위 안에서만 구현한다(원본 Source 범위 Re-trim 없음).
5. Framing Metadata를 Normalized Coordinate로 저장한다.
6. Phase 6 Working Media에 보존된 Source 영역을 사용하여 Fill + Crop Transform을 Metadata 기반으로 구현하고 Crop Region / Position / Scale을 Working File에 bake-in하지 않는다.
7. Source `preferredTransform`을 고려한다.
8. Portrait Presentation Source(회전 / Mirror Transform 포함)를 올바르게 처리한다(ADR-043 Revision 1: Landscape / Square Source는 V1 Import 대상이 아니다).
9. Trim과 Framing 변경사항을 Interaction 종료 시 Autosave한다.
10. Preview 중 원본 Media를 수정하지 않는다.
11. Individual Clip Preview가 Full Project Sequence를 만들지 않아도 current effective Trim, Framing / Scale / Position, applicable Transform, Project Orientation, Front Mirroring, SDR과 Audio를 Shared Composition Semantics로 반영하게 한다.
12. Trim, Framing 또는 Transform 변경 뒤에는 기존 Individual Preview Composition을 Stale로 처리하고 다음 유효 Preview가 최신 Effective Edit State를 사용하게 한다.
13. Capture-time Rear Zoom을 Editing Framing과 혼동하지 않는다.
14. Trim / Framing Controls와 선택 구간 표시에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
15. Representative Clip의 Trim, Framing 또는 Transform 변경이 current effective edited appearance를 바꾸면 Derived Thumbnail을 Invalidate하고 regeneration 뒤 Project Orientation, Framing, Transform, Front Mirror Semantics와 SDR Interpretation을 반영할 수 있게 한다.
16. Exact Thumbnail Frame Selection, Cache Key / Revision과 Invalidation Implementation은 별도 Technical / UX Detail로 유지하고 이 Phase에서 임의로 확정하지 않는다.

## Unit Tests

- Trim Start / End Validation
- Maximum 5 seconds
- CMTime Conversion
- Normalized Framing
- Aspect Fill Calculation
- Portrait Source → 9:16 Canvas Aspect Fill Crop(예: 4:3 Portrait; ADR-043 Revision 1: Landscape / Square Source Crop 항목은 V1 Import 대상이 아니므로 제거)

## Integration Tests

- Recorded Clip Trim
- Imported 4K Clip Trim
- Portrait Aspect Mismatch(예: 4:3 Portrait) → 9:16(ADR-043: Landscape → 9:16 시나리오 제거; Portrait → 16:9는 Landscape Project 복원 이후)
- Audio Sync 유지
- Phase 6 Normalization에서 미리 Crop되지 않은 Source 영역을 사용한 좌우 / 상하 Framing 변경
- HDR / Dolby Vision에서 생성한 SDR Working Media의 Trim / Framing Metadata 적용과 비파괴성
- Trim 또는 Framing 변경 뒤 Individual Clip Preview의 current effective edited result 반영
- Direct-recorded Front Clip의 Mirrored Appearance, Project Orientation, SDR과 valid Audio를 반영한 Individual Clip Preview
- Representative Clip의 Framing 또는 Transform 변경 뒤 regenerated Thumbnail의 current effective edited appearance 반영
- Representative Thumbnail Generation 중 Edit State 변경 후 stale async Result 폐기

## Physical Device Test

- Trim Handle Interaction
- Framing Drag
- 9:16 Project
- 16:9 Project (2026-12-21 대조: ADR-032로 V1은 16:9 Project를 만들거나 촬영하지 않으므로 기기에서 시험할 수 없다; 이 항목을 V1에서 적용 제외로 볼지는 소유자 확인 사항이며 이 대조에서 바꾸지 않는다.) (2026-12-21 문서 정리, G-0 A18 소유자 승인: ADR-032에 따라 이 항목은 V1에서 적용 제외다 — V1은 16:9 Project를 만들거나 촬영하지 않으므로 V1 Exit 근거에 들어가지 않으며, Domain · 저장 형식의 Landscape 표현은 바뀌지 않고 이후 버전에서 Landscape 생성이 다시 생기면 이 항목도 다시 적용된다.)
- Trim 또는 Framing 변경 후 Individual Clip Preview
- Representative Clip의 Framing 또는 Transform 변경 뒤 Recent Thumbnail 재생성
- iPhone 12 UI Responsiveness

## UI Accessibility Verification

Trim / Framing Controls와 선택 구간 표시에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- 모든 Clip을 비파괴적으로 Trim할 수 있다.
- Trim 결과는 최대 5초를 초과하지 않는다.
- 다른 Aspect Ratio Source가 Fill + Crop으로 올바르게 보인다.
- 사용자가 Framing을 조절할 수 있다.
- Normalization 시 Project Crop으로 Framing 가능 영역이 손실되지 않았으며 보존된 Source 영역에서 Metadata로 Framing을 변경할 수 있다.
- Trim과 Framing 변경이 App 재실행 후 유지된다.
- Individual Clip Preview는 Raw Asset을 재생하지 않고 최신 Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, SDR과 Audio를 반영한다.
- Trim, Framing 또는 Transform 변경 후 다음 Individual Clip Preview는 Stale Composition을 재사용하지 않는다.
- Representative Clip의 Trim, Framing 또는 Transform 변경 후 regenerated Thumbnail은 가능한 범위에서 current effective edited appearance를 반영하고 stale Result를 current Representative로 적용하지 않는다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

Project의 모든 Clip이 최종 Vlog에 사용될 정확한 Time Range와 Framing을 가지며 Individual Clip Preview는 같은 Effective Editing Semantics를 사용해야 한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 8 — Full Vlog Preview

ADR-030과 Phase 7에서 승인한 가벼운 Clip Text를 Individual / Full Preview에 반영하며 Phase 9 Export와 동일한 결과 의미를 검증한다.

## Goal

현재 Project의 Clip Order와 effective Trim, Framing / Scale / Position, Transform, Orientation, Front Mirroring, SDR 및 Audio를 하나의 연속된 Vlog처럼 Preview할 수 있게 한다.

## Included

- 승인된 Clip Text의 Shared Preview 반영

- Shared `VideoCompositionBuilder`
- Canonical Composition Semantics
- Individual Clip Composition 재사용
- Multi-clip Timeline
- Clip Order
- Trim
- Source Rotation
- Fill + Crop
- Framing
- Transform
- Front Mirroring
- Audio
- 1080p Canvas
- 30 fps Timing
- AVPlayer Preview
- SDR Preview와 Shared Color Handling
- Play / Pause / Seek 기본 UX
- Preview Active Media Usage
- Mutation 이후 Stale Composition Invalidation
- Preview Eligibility

## Explicitly Excluded

- Transition
- Music — 2026-12-17 ADR-057: 번들 BGM의 Preview Mixing(반복 · Fade · 음량)과 Clip 구간 음량은 V1 범위로 옮겨져 이 Phase의 공유 Builder가 소유한다(2026-12-17 Revision 1로 구현, Needs Device Test)
- ADR-030의 가벼운 Clip Text를 넘어서는 Advanced Text Effects
- Filter
- Rendered Preview Cache unless performance issue proves need

## Decision Gate Before Implementation

Full Vlog Preview UI를 구현하기 전에 다음 Structural UX Pending을 사용자 승인으로 해결한다.

- Full Preview Playback Control Structure / Hierarchy
- Preview 진입·종료와 Project Editing 화면 복귀 Navigation 구조
- Scrubber와 Preview Control Structure에 영향을 주는 부분
- Empty / Unavailable Project에서 Full Preview가 Blocked일 때의 State Presentation

**2026-12-14 갱신:** 위 네 항목은 ADR-052로 해결되었다(소유자 승인) — Editor Canvas 아래 Transport 줄, 별도 Preview 화면 없음, 전체 길이 Scrubber, Unavailable Clip이 있으면 선택한 Healthy Clip만 재생하고 안내 표시.

소유자는 Phase 6 Exit 전에 Editor Preview 구현을 먼저 진행하도록 지시했다(순서 예외) — Phase 6은 In Progress · Needs Device Test로 남고 Phase 7 Semantics · Clip Text · Physical Device Test는 Phase 8 Exit에 남는다.

**구현 상태(2026-12-14, Editor Preview 개발 브랜치, Needs Device Test):**

- 구현: 공유 `VideoCompositionBuilder`(Clip 순서, 저장된 Trim, Source Display Transform, 가운데 Fill + Crop과 저장된 Framing, 1080×1920 Canvas, 30 fps Frame Duration, SDR Rec.709, Clip 자체 Audio와 무음 Clip, Direct Concatenation), Committed Working Media 직접 사용(Render · 복사 · Transcode 없음), Editor Canvas의 AVPlayer 재생, ADR-052 Transport 줄, 선택 Clip 위치로 이동, 재생 위치를 따르는 선택, 편집 시작 시 정지, State 변경 시 Composition 재구성과 늦은 결과 · 늦은 Seek 완료 폐기, Unavailable Clip이 있으면 선택한 Healthy Clip만 재생, Preview Active Media Usage(Cleanup은 해제까지 대기), Foreground 이탈 · Audio Interruption 시 정지.
- Simulator 검증: Unit Test 1142개 통과(1개 Skip, Preview 41개 포함 — 실제 AVPlayer로 30 → 24 fps 경계 통과 재생 포함), Preview UI Test 2개 통과(Accessibility Audit 포함).
- 30 → 24 fps 경계는 Composition에서 1/30 s Grid 위에 놓이고 24 fps 구간은 Source Frame이 바뀌는 Grid 지점에만 새 Frame이 생긴다(검은 Frame 없음) — Export가 이 Frame Timing을 어떻게 기록할지는 Phase 9 결정이다.
- 미완료: iPhone 12 기기 확인(기기 검증 Project의 Clip 8 → 9 전환 포함), Phase 7 Trim / Framing 편집 의미, Clip Text, Export Parity.

**Timeline 동기화 기기 측정(2026-12-15, iPhone 12, 기기 검증 Project, 경계 8곳 × 재생 3회 × 2방식):**

- 방식: `baseline`(CADisplayLink `targetTimestamp`)과 `presentation`(UIUpdateLink `estimatedPresentationTime` + 같은 Update의 Scroll 시작)을 같은 Debug Build에서 DEBUG 전용 실행 옵션으로 바꿔 비교했고, 두 방식 모두 Timeline Cell 재렌더링 축소를 포함한다.
- 외부 240 fps 촬영(iPhone 슬로모션 ×8 구간, 촬영 간격 약 4.2 ms, 중복 Frame 약 10.5%를 구간에 반영, 패널 Scanout을 행 거리로 보정 ±1 ms, Rolling Shutter 허용 ±1 ms): `presentation`은 측정 가능한 16곳 모두에서 Clip 위치 표시와 선택 강조가 영상과 같은 60 Hz Refresh에 바뀌었고(점추정 절댓값 평균 2.5 ms, 최대 4.1 ms), `baseline`은 16곳 모두 정확히 한 Refresh 늦었다(평균 +17.3 ms).
- 정밀도 구분: iPhone 12 패널은 Refresh 시점에만 화면을 바꾸므로 같은 Refresh는 보이는 오차가 0 Refresh라는 뜻이며, 경계별 측정 구간 자체는 최대 ±11.4 ms라서 1 ms 단위의 10 ms 미만 정밀도를 직접 측정한 것은 아니다.
- 제외: 고속 촬영의 정상 속도(30 fps) 구간에 놓인 14곳(`baseline` 1회차 1→2 ~ 6→7, `presentation` 3회차)과 Dock 글자를 판독할 수 없던 `baseline` 2곳(2회차 2→3, 3회차 5→6); 48곳 전체는 iOS 화면 녹화(60 Hz 가변, Refresh 단위 판정)로도 확인했으며 결과가 일치한다.
- Scroll: 명령은 선택과 같은 Update(내부 −0.2 ms)에서 시작하지만 0.22초 Animation의 첫 움직임이 화면에서 검출되는 시점은 중앙값 +43 ms(`baseline` +62 ms)이므로 Scroll이 같은 Refresh에 보인다고 기록하지 않는다.
- CPU(약 19%)와 Memory(24–33 MB)는 두 방식이 같은 수준이다; Release Build에는 측정 · 자동 재생 실행 옵션이 포함되지 않는다.
- 소유자 결정: `presentation`을 채택한다(최종 회귀 검증 조건부).
- 재생 중 선택은 보이는 Refresh보다 한 UI Update 먼저 바뀌므로 그 사이에 멈추면 선택을 화면에 보이는 Clip으로 되돌리고 Delete는 먼저 재생을 멈춘다(5→6, 8→9 경계 회귀 Test 포함).
- 최종 회귀(Splash 변경 포함 후보, Simulator): Unit Test 1167개 통과(1개 Skip, 실패 0), UI Test 99개 중 97개 통과 — 실패 2개(`testEditorUnverifiedSaveLocksAndReturnsToTheScreenBelow` Contrast, `testExistingLandscapeProjectIsRefusedWithoutMutation` Project 수 2 ≠ 1)는 Phase 6 기준 Commit에서도 같은 순서로 실패하는 기존 실패이며 새 회귀는 없다.
- UI Test 안정화(2026-12-15, Simulator): 위 기존 실패 2개를 해결했다.
  - Landscape 실패 원인은 Test 순서 의존이었다: 세로 · 가로 Seed가 앞선 언어 Test(English 또는 Korean)가 남긴 Project에 더해졌다; 이제 Seed 전에 저장소를 비우며, 이는 DEBUG · Simulator Build · 명시적 `-uiTestCamera` 실행에서만 일어나고 실제 기기에서는 아무것도 지우지 않는다.
  - 확인: 수정 전 Korean → Landscape도 같은 실패를 재현했고, 수정 후 English → Landscape, Korean → Landscape, Landscape 단독과 같은 Seed를 쓰는 다른 Test 3개가 통과했다.
  - 결과: Unit Test 1167개 통과(1개 Skip, 실패 0), UI Test 99개 모두 통과; Debug · Release Build 성공, 새 경고 없음.
- 미해결 접근성 제약(플랫폼): `testEditorUnverifiedSaveLocksAndReturnsToTheScreenBelow`의 저장 확인 Alert 본문은 iOS가 그리는 기본 Alert이며, 어두운 Editor 위 반투명 배경에서 대비가 4.37:1로 측정되어 본문 기준 4.5:1에 못 미친다.
  - Mellow는 이 Alert의 글자색과 배경을 지정하지 않으므로 이 Test만 해당 요소의 대비 항목(Alert 안 글자 · 정확한 본문 문구)을 예외로 두고, 다른 대비 · Hit Region · 설명 검사와 다른 Test의 Audit은 그대로 유지한다; 본문 문구가 다르면 원래 실패가 다시 난다.
  - 화면 모양과 Alert UX는 바꾸지 않았으며, 이 제약은 해결된 것이 아니라 기록된 제약으로 남는다.
- 기기 Data 보호(2026-12-15): 파괴적 UI Test 준비는 공통 Gate `UITestDestructiveSetupGate`를 거치며 DEBUG · Simulator Build · 명시적 `-uiTestCamera` 실행이 모두 충족될 때만 허용되고, 실제 기기에서는 실행 옵션과 무관하게 거부된다.
  - Gate 대상: 저장소 비우기, `-uiTestSeedPortrait` · `-uiTestSeedLandscape`(Project 생성과 저장소 비우기 모두; 거부 시 생성 0건 · 삭제 0건), `-uiTestSeedEditorProject`(거부 시 삭제 · Seed · Editor Route 모두 없음), `-uiTestProjectsEntry`(빈 저장소에서 시작하는 Scripted Route로, 거부 시 Route를 만들지 않고 저장소를 건드리지 않음).
  - 유지되는 기기 경로: `-uiTestProjectsEntryRealMedia`(실제 Media Import), `-previewSyncAutoplay=` · `-uiTestReopenEditorProject` · `-uiTestReopenProjectsEntry`(읽기 전용), `-uiTestRemoveActiveClipMedia=`(명시한 Project의 Active Clip 하나의 Media만), `-uiTestRemoveNoncanonicalFixtures`(앱이 만든 Fixture 경로만), Capacity · Normalizer 실패 제어.
  - 회귀 Test: `UITestDestructiveSetupGateTests` 11개(Gate 조건, 각 경로의 허용 · 거부, 읽기 전용 Route 유지, 거부된 Orientation Seed와 모든 Seed · Route 인자를 함께 준 경우의 쓰기 0건을 모든 Repository 쓰기 호출 기록으로 확인).
  - 결과(Simulator): Unit Test 1178개 통과(1개 Skip, 실패 0), UI Test 99개 모두 통과; Gate를 일시 제거한 대조 실행에서 새 거부 Test 2개가 실패해 회귀 Test가 동작함을 확인했다; 기기용 Debug(App · Test Target) · Release Build 성공, 새 경고 없음, Release Binary에 Gate와 UI Test 문자열 없음; 파괴적 Test는 실제 기기에서 실행하지 않았다.
- 결정(소유자, 2026-12-15): 실제 기기에서는 합성 Project 생성을 Create-only 동작까지 포함해 막는다; `-uiTestSeedPortrait` / `-uiTestSeedLandscape`의 생성과 저장소 비우기 모두 DEBUG · Simulator · 명시적 `-uiTestCamera`를 요구한다.
  - 2026-10-07 기기 Batch의 일회용 Project 생성 승인은 그 Test Session에 한정된 것이며 영구 예외가 아니다.
  - 의도된 실제 기기 검토 경로와 범위가 좁은 기존 Fixture 도구는 그대로 유지한다.
- 남은 위험(변경 없음): `-uiTestEditorSaveFailure` · `-uiTestEditorSaveUnverified` · `-uiTestCrashAfterAddMaterialize` · `-uiTestEditorGateHold=`는 기기에서 실제 Project의 저장 경로나 Add 중단을 시험할 수 있으나 일괄 삭제는 하지 않으며, 2026-10-07 기기 Batch에서 소유자 승인 아래 사용되었다.
- 소유자 iPhone 12 확인(2026-12-15, 통합 후보 Debug Build): Audio / Video 동기화, Timeline 동기화, 무음 스위치를 켠 상태의 재생, Background 전환 시 일시정지, Audio 중단 시 일시정지, 재생 중 Reorder 시작 시 정지, 일시정지 Frame과 선택 Clip 일치는 PASS이다.
- 소유자 iPhone 12 확인 FAIL: Launch Splash가 여전히 이전 Artwork를 표시한다.
- Splash 조사: 설치된 Build는 통합 후보 Source에서 만들어졌고 새 DerivedData의 Debug / Release Build 모두 `UILaunchStoryboardName = LaunchScreen`, `UILaunchScreen` 없음, `LaunchScreen.storyboardc` 하나, 새 Artwork 하나(`MellowSplashLogo`, Appearance 변형 없음)만 포함하며 다른 Launch Resource나 중복 Asset은 없다.
- 기기의 SplashBoard Launch Snapshot(통합 후보 설치 뒤 생성)은 이전 Artwork의 색 분포를 가지며, Simulator에서도 설치된 Bundle에는 새 Artwork만 있는데 Launch Screen이 이전 Artwork로 그려지고 Asset 이름을 바꾸면 이전 · 새 Artwork 모두 빈 화면이 되었다.
- 원인 판단: Launch Screen을 그리는 System Process가 설치된 `Assets.car`가 아닌 이전 Asset Catalog를 계속 사용한 것이며, Simulator를 재시동한 뒤에는 코드 변경 없이 같은 Build가 Light / Dark 모두 새 Artwork로 그려졌다.
- Storyboard 이름 변경은 재시동 전 Launch Screen을 고치지 못했으므로 채택하지 않았고 Bundle Identifier · Launch 구성 변경, App 삭제, Data 초기화나 인위적인 지연은 사용하지 않았다.
- 새 DerivedData 통합 후보 Debug Build를 덮어쓰기로 설치했고 설치 전후 Project 4개 · Media File 35개가 기준 상태와 같다.
- Splash 해결(2026-12-15, 소유자 확인): 기기 재시동 뒤 iPhone 12의 Launch Splash가 새 Artwork를 표시하는 것을 소유자가 직접 확인했으며 Production Code 변경 없이 해결되었다.
- main 통합(2026-12-15): Phase 6 Import · 정규화 작업과 Editor Preview · Timeline 동기화 · App Icon · Splash 변경이 단일 Squash Commit으로 main에 통합되었으며, 원본 기기 증거 기록은 공개 Repository 밖에 비공개로 보관한다; Phase 6과 Phase 8은 계속 In Progress / Needs Device Test이고 이 통합은 어떤 Gate도 닫지 않는다.
- main 통합(2026-12-21, 소유자 승인): `integration/phase-07-clip-text-clean`(`ae823da`, ADR-056 – 059와 구간 가져오기 수정)과 그 위의 `fix/camera-gravity-posture`(`4ebade3`, ADR-033 Amendment 2와 Release 차단 사유 Log)가 Fast-forward로 main에 통합되어 Push되었다; 통합 Commit `4ebade3`의 전체 Suite는 Unit 1,460개(기존 Skip 1) · UI 129개 실패 0(Simulator)이다. DEBUG 전용 구간 성능 Trace(`78581b2`)는 Release Build에서 제외된다. Phase 6 · 7 · 8은 닫지 않았고 위의 미해결 · 기기 확인 항목은 그대로 열려 있다.
- 소유자 iPhone 12 확인(2026-12-16, Phase 7 Trim Debug Build, 9-Clip 기기 Project): 손대지 않은 연속 재생에서 Timeline Centered Tracking은 PASS이다; 화면 녹화와 DEBUG Sync Trace로 Clip 4–7이 경계마다 0.22초 Animation 뒤 Viewport 가운데(+0.5–0.6 pt, 측정 오차 약 ±0.5 pt)에 멈추고 다음 경계까지 그대로 있으며 Clip 1–3은 앞쪽 끝, Clip 8–9는 뒤쪽 끝에 있음을 확인했다(비공개 기기 증거 기록).
- 같은 확인에서 소유자가 본 지연은 Scrubber를 끄는 동안에만 생겼다; 당시 설계는 손가락을 대고 있는 동안 자동 Scroll을 멈추고 손을 뗄 때 따라갔다.
- 결정(소유자, 2026-12-16, Option A UX 개선): Scrubber를 끄는 동안에도 활성 Clip이 바뀔 때마다 Animation 없이 즉시 가운데로 옮기고(양 끝 Clamp), 선택 강조 · Dock Clip 위치 · Strip 위치를 같은 UI Update에서 바꾸며, 빠른 Scrub은 마지막 목표만 따르고, 손을 뗄 때 이미 가운데인 Clip은 다시 Scroll하지 않는다(DESIGN Timeline 따라가기).
  - 재생 동기화, 재생 · Tap의 0.22초 Animation, 직접 Scroll 뒤 2초 대기, Reorder 보호, Reduce Motion, 재생 의도 · Seek 처리, VoiceOver 증감의 Animation 따라가기와 Trim은 바뀌지 않는다.
  - 구현 상태: Simulator Test만(손가락을 댄 상태의 실제 Cell 위치, 빠른 양방향 Scrub, 놓기, Timeline 양 끝); 이전 동작으로 되돌린 대조 실행에서 새 UI Test가 실패함을 확인했다; Needs Device Test.
  - 소유자 iPhone 12 확인(2026-12-16): Scrubber를 끄는 동안의 즉시 가운데 맞춤은 잘 동작하고 일반 재생 Animation도 만족스럽다(PASS).

ADR-013의 Shared Preview / Export Composition 실행 계약과 Individual Clip Preview의 effective edited-result 의미는 확정되어 있으며 이 Gate에서 다시 Open으로 만들지 않는다.

Phase 12에는 승인된 Preview 구조의 시각적 Refinement만 남기며 UI 구현을 막는 미결정 사항은 Phase 8 전에 해결한다.

## Implementation Tasks

1. Phase 7의 Single-clip Composition Semantics를 포함하는 `VideoCompositionBuilder` 또는 동등한 Shared Composition 책임을 구현하여 Individual Clip Preview, Full Vlog Preview와 Export가 별도의 Edit Rule을 재구현하지 않게 한다.
2. Current Project State에서 Canonical Composition Description과 Virtual Timeline을 구성한다.
3. 현재 모든 Clip Order를 반영한다.
4. 각 Clip의 effective Trim, Fill + Crop을 포함한 Framing / Scale / Position과 applicable Transform을 적용한다.
5. Source Display Transform을 정규화하고 Project Orientation에 맞는 1080p Canvas를 생성한다.
6. Direct-recorded Front Clip의 Mirrored Appearance를 Shared Composition Semantics로 적용하고 Double-mirroring 또는 Accidental Un-mirroring을 방지한다.
7. valid Audio Track을 유지하고 Audio가 없는 Imported Clip을 valid Silent Clip으로 처리한다.
8. HDR / Dolby Vision Source에서 시작한 Clip을 포함하여 AVPlayer로 SDR Composition Preview를 구현하고 Export와 같은 SDR Interpretation을 적용한다.
9. 현재 Clip Order를 Direct Concatenation Semantics로 연결하고 Clip Boundary에 자동 Video Transition, Audio Fade 또는 Audio Crossfade를 삽입하지 않는다. (2026-12-21 문서 정리, G-0 A25 소유자 승인: 이 문장은 Clip 경계의 자동 전환에만 해당한다 — 배경음악 Fade-in · Fade-out과 반복 Crossfade(ADR-057), Project 끝 300 ms 원본 소리 Fade(ADR-057 개정, 2026-12-21 소유자 승인, 구현 · 검증 중)는 Preview와 Export에 포함된다.)
10. Full Preview Eligibility를 Domain / Composition Boundary에서 판단하여 0 Clip Project에는 Individual Clip Preview 대상이 없고 Full Preview Composition을 생성하지 않으며 Unresolved Unavailable Clip이 있는 Project에서는 Silent Omission 결과를 재생하지 않고 Healthy Clip의 Individual Preview는 계속 허용한다.
11. Clip Add, Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability 변경 시 Stale Composition을 Invalidate하고 다음 유효 Preview가 최신 Project State를 반영하도록 안전하게 Rebuild한다.
12. Composition Build는 Main Actor를 장시간 Block하지 않고 Full Preview를 위해 매번 완성 Video File을 사전 Render하지 않는다.
13. Preview Preparation / Playback의 Active Media Usage를 등록하고 Logical Delete 또는 Preview Invalidation / Stop Request 뒤에도 실제 Reference Release 전까지 Physical Delete를 지연한다.
14. 필요한 경우 Playback을 중단하며 오래된 State의 Async Composition 결과나 삭제된 Project의 Late Result를 적용하지 않는다.
15. Preview Preparation / Playback Failure를 Clip, Composition 또는 Playback 범위에서 처리하고 일시적 Player Failure만으로 Clip Metadata를 삭제하거나 Unavailable 상태로 영구 확정하지 않는다.
16. Preview용 Temporary 또는 Cached Derived Data가 필요한 경우 Canonical Source Media와 분리하여 Disposable / Cache Lifecycle로 관리하고 Committed Project Media를 만들지 않는다.
17. 승인된 Preview Controls와 진입·종료 Navigation에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.

Mutation 검증은 Test에서 Project State 변경을 주입할 수 있으며 이 계약으로 새로운 Preview Editing UI나 특정 Player Rebuilding Strategy를 확정하지 않는다.

## Unit Tests

- Timeline Duration
- Clip Order Mapping
- Canvas Size
- Transform Calculation

## Integration Tests

- 2 Clip
- 10 Clip
- one Healthy Clip
- Mixed Recorded / Imported Clip
- Portrait Project
- Landscape Project
- Audio 유지
- Trim 반영
- Framing 반영
- Front Mirrored Clip
- Audio가 없는 Imported Silent Clip
- Clip 사이 Automatic Transition 없음

SDR Source와 HDR / Dolby Vision Source에서 생성한 Working Media를 함께 Preview하여 SDR 재생과 Shared Composition의 Clip Order, Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring과 Audio 반영을 검증한다.

### Preview Lifecycle Integration Tests

- Reordered Clips가 다음 Full Vlog Preview에서 새 Order로 재생되는지 확인
- Trimmed Clip과 Framing-adjusted Clip이 current effective edited result로 재생되는지 확인
- one Healthy Clip, multiple Clips, mixed Recorded / Imported Clips와 Silent Imported Clip의 Shared Composition Semantics 확인
- Preview가 Media를 참조하는 동안 Clip Delete와 Undo 종료가 발생해도 Source File 보존
- Clip Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability 변경 후 Stale Composition Invalidation과 다음 Preview의 새 State 반영
- Stale Preview Preparation Result의 적용 차단
- Project Delete 시 Cancellation 요청과 Preview Reference Release 전 Cleanup 차단
- Reference Release 이후 안전한 Deferred Cleanup과 조기 File 삭제로 인한 Player Failure 방지
- 0 Clip Project가 Full Preview를 Block하는지 확인
- Healthy Clip 사이의 Unresolved Unavailable Clip이 Full Preview를 Block하고 Healthy Clip Individual Preview는 유지되는지 확인
- All-unavailable Project가 Full Preview를 Block하고 Replace 또는 Delete Flow를 유지하는지 확인
- Preview Preparation 뒤 Clip Delete, Replacement 또는 Reorder가 발생한 경우 다음 Preview가 최신 State를 사용하는지 확인
- Repeated Open / Close Preview가 Stale Composition 또는 Active Media Usage Leak을 남기지 않는지 확인
- Active Preview 중 Logical Clip Delete가 발생해도 실제 Reference Release 전 Source Media를 Physical Delete하지 않는지 확인

## Physical Device Test

iPhone 12에서 다음을 검증한다.

- Individual Clip, representative multiple Clip과 edited Project의 Composition Preparation과 First Usable Playback Observation
- Repeated Preview Open / Close
- Scrubbing 또는 Seek
- Orientation
- Audio Sync
- Front Mirrored Clip의 Appearance
- Silent Imported Clip
- UI Freeze 여부
- Memory Pressure 여부
- Preview 중 Project Mutation과 Project Delete 이후 Media 보존 / Release 및 다음 유효 Preview 상태
- HDR / Dolby Vision에서 시작한 Clip의 안정적인 SDR Preview
- Reordered, Trimmed, Framing-adjusted Clip의 current effective edited result
- Clip Boundary에 Automatic Video / Audio Transition이 없는지 확인
- 30 fps Clip과 24 fps Imported Clip이 섞인 Project의 Clip 경계 재생(30 → 24 fps 전환) — Phase 6 "저조도 Source — 2026-12-14"에서 Preview 재생 미구현으로 미검증 이연(소유자 결정); 기기 Fixture는 기기 검증 Project의 9번째 Clip(`LL-1`, 24 fps)이다

**기기 배정 예외(2026-12-20, 소유자 승인):** V1은 저장 Project를 하나만 두고(ADR-033) iPhone 12의 그 Project는 바꾸지 않으므로, 저장 데이터를 바꾸는 다음 정확성 확인은 iPhone 14 Pro의 별도 Test Project에서 통합 Build로 수행한다 — edited / single-clip Project의 Preview, Front Mirrored Clip, Silent Imported Clip, Preview 중 Project Mutation · Delete, Reorder 뒤 재생, 30 → 24 fps 경계, 사용할 수 없는 Clip. 같은 이유로 Phase 7의 구간 가져오기 확정(ADR-058)과 Phase 6의 Peak Additional Storage · Import 중 Delete도 iPhone 14 Pro에서 확인한다. iPhone 12는 최소 성능 · 품질 기준으로 그대로 남고, iPhone 12 부분은 기존 Project의 변경 없는 재생으로 한정한다. iPhone 14 Pro 결과는 정확성 근거이며 iPhone 12 성능 근거를 대신하지 않는다; 14 Pro의 120 Hz 화면에서 본 30 → 24 fps 경계의 시각 판정은 그 차이를 함께 기록한다. (2026-12-21 G-0 A15, 소유자 승인: Phase 7 7-5 Representative Thumbnail 갱신도 같은 이유로 이 예외에 추가한다 — iPhone 14 Pro P7 결과를 정확성 근거로 쓰며 iPhone 12 성능 근거를 대신하지 않는다.)

### 증거 대조 — 2026-12-21 (문서 · 증거 대조, 새 기기 실행 없음)

이 절은 Phase 6 "증거 대조 — 2026-12-21"과 같은 근거 · 분류로 Phase 8의 Physical Device Test · Acceptance 항목을 대조한 것이며 어떤 Gate도 닫지 않는다.
iPhone 14 Pro 항목은 위 기기 배정 예외에 따른 정확성 근거이며 iPhone 12 성능 근거를 대신하지 않는다.

(2026-12-21 G-0 갱신: 아래 표의 분류는 소유자 G-0 결정에 따라 여섯 분류로 바꾸었다 — **검증 완료 (증거)**, **소유자 수용 (조건부)**, **기기 확인 대기**, **마일스톤 예외 (연기)**, **문서 정리 완료**, **미해결**; 결정과 남은 조건은 Phase 8 "G-0 결정 (2026-12-21, 내부 RC 마일스톤)"을 따르며 이 분류는 어떤 Gate도 닫지 않는다.)

| # | 요구 | 분류 | 증거 | 남은 것 |
| --- | --- | --- | --- | --- |
| 8-1 | Preview Baseline Measurement와 Repeated Open / Close · UI Freeze · Memory | 소유자 수용 (조건부) | iPhone 12 S1 Block 1(Release `b62904e`, 여행 Project 5 Clip, Instruments): UI Hitch 14개(1 Frame 13개, 2 Frame 1개, 33.3 ms 초과 없음), 재생 중 CPU 약 20 %(최대 37.5 %), 앱 Memory 31–38 MB로 재열기 5회 동안 증가 없음, Thermal Nominal, 소유자 관찰 멈춤 · 끊김 없음; iPhone 14 Pro P9(36 Clip 177초 Test Project): 끝까지 재생, 경계 35곳 모두 공칭 위치 42 ms 이내 | Composition Preparation · First Usable Playback Readiness 수치가 없다(Release에 Signpost 없음, 화면 표본 간격 약 0.75초 한계); iPhone 12의 Individual Clip · Edited Project 시나리오 측정 없음; Memory는 앱 Process만이며 System Media Service의 Decode Buffer는 포함하지 않음 — G-0(2026-12-21) A19: 기존 성능 관찰을 내부 RC 근거로 수용; 남은 수치 측정은 Phase 13으로 연기 |
| 8-2 | Front Mirrored Clip의 Appearance | 검증 완료 (증거) | iPhone 14 Pro 별도 Test Project(Release `160b7c1`, 2026-12-21): 전면 Camera로 촬영한 3초 Clip을 사진 보관함에서 Test Project로 가져와 재생 — 좌우 방향이 촬영 때의 실시간 Camera 화면과 같다고 소유자가 확인(가져오기는 Snapshot으로 확인); 촬영 직후 자동 재생은 Camera Clip이 Project에 들어가지 않는 V1 설계(ADR-033) 때문에 근거로 쓰지 않음 | 없음(G-0(2026-12-21) A20: 종료) |
| 8-3 | Silent Imported Clip | 검증 완료 (증거) | iPhone 14 Pro P5(무음 4초 · 무음 20초 구간 가져오기, Audio Track 없음) · P9(무음 Clip 경계 10 ms 이내 재생) | 없음 |
| 8-4 | Preview 중 Project Mutation과 Project Delete 이후 Media 보존 / Release | 기기 확인 대기 | iPhone 14 Pro P6: 재생 중 Clip 삭제가 재생을 멈추고 36 → 35 Clip, 이후 재생 정상, Undo로 36 복원 | Preview 중 Project Delete 뒤 Media Release는 기기 기록 없음(6-4와 같은 Test Project 삭제 세션에서 확인 가능) — G-0(2026-12-21) A21: 실행 승인, 조건은 6-4(A4)와 같다; 실행 전에는 통과가 아니다 |
| 8-5 | HDR / Dolby Vision에서 시작한 Clip의 안정적인 SDR Preview | 검증 완료 (증거) | iPhone 12 S1 Block 1: 여행 Project의 HLG / Dolby Vision 원본 Clip에서 색 · 밝기 급변 없음(Clip 경계 포함) | G-0(2026-12-21) A22: 종료 |
| 8-6 | Reordered, Trimmed, Framing-adjusted Clip의 current effective edited result | 검증 완료 (증거) | iPhone 14 Pro P6: Reorder 뒤 위치 1이 이전 Clip 2와 같은 이미지(거리 0.0)이고 재생이 위치 2로 넘어감; iPhone 12: Trim · Framing · 자막 전체 재생(2026-12-16) | 없음 |
| 8-7 | 30 → 24 fps 경계 재생 | 검증 완료 (증거) | iPhone 14 Pro P5(24 fps Clip이 24 fps로 유지) · P9(30 → 24 fps 경계 10 ms 이내); Simulator 렌더 Frame Test; 7-2b 청취에서 30 → 24 fps 전환 끊김 없음(2026-12-21) | G-0(2026-12-21) A23: 종료 — 120 Hz 화면의 별도 시각 판정 기록은 없다; 원래 Fixture `LL-1`은 iPhone 12에서 사라졌다 |
| 8-8 | Unresolved Unavailable Clip이 있으면 Full Preview Block, Healthy Clip은 재생 | 검증 완료 (증거) | iPhone 14 Pro P10(Debug, Test Clip 하나의 Media만 범위 제거): `클립을 사용할 수 없어요` / `파일을 찾을 수 없어요`, Replace 제시, 전체 재생 Block 안내, Healthy Clip 단독 재생 | 없음 |
| — | Audio Sync, Timeline 동기화, 무음 스위치, Background · 중단 일시정지, Reorder 시 재생 멈춤, Centered Tracking | 검증 완료 (증거) | iPhone 12(2026-12-15 / 16, 위) | 없음 |
| — | 진입 지연 관찰 O1(소유자, 2026-12-20) | 소유자 수용 (조건부) | iPhone 14 Pro Release `0e15e8e` 38 Clip: 처음 진입 시 Editor 표시 약 1.12초, 첫 그림 1.81–1.91초, 같은 실행의 재진입은 첫 표본(약 0.75초) 이내; iPhone 12 Release 5 Clip: 처음 진입도 첫 표본(약 0.87–0.90초) 이내 — 기기 · Project 크기 · Media가 달라 비교는 서술용 | Clip 수 가설은 검증하지 않음; 판정과 측정 범위는 소유자 결정 — G-0(2026-12-21) A24: 관찰된 처음 진입 지연을 내부 RC에서 수용; Phase 13에서 다시 평가 |
| — | Undo 기록이 Editor를 떠나면 끝남(P6 발견) | 검증 완료 (증거) | ADR-038 · PRODUCT · FEATURES의 Session 범위 Undo 규칙과 일치 | 없음 |
| — | 수동 VoiceOver | 소유자 수용 (조건부) | ADR-054 | ADR-054 범위; G-0 항목 아님 |
| — | Dynamic Type · Reduce Motion 기기 확인 | 마일스톤 예외 (연기) | Phase 6 6-5와 같음 | G-0(2026-12-21) A5: 내부 RC 마일스톤에 한해 연기 |
| — | 저장 데이터를 바꾸는 확인의 기기 배정 | 소유자 수용 (조건부) | 위 "기기 배정 예외(2026-12-20)" | iPhone 14 Pro 결과는 정확성 근거이며 iPhone 12 성능 근거를 대신하지 않는다 |
| — | "Audio Fade / Audio Crossfade 없음" 문구(Implementation Task 9, Acceptance Criteria, Phase 9 Integration Test) | 문서 정리 완료 | ADR-057은 배경음악의 Project 단위 Fade-in · Fade-out과 반복 2초 Crossfade를 승인했다; 이 Phase의 문구는 Clip 경계를 말하지만 배경음악과의 관계를 적지 않았고 Phase 9 Integration Test 문구는 범위가 없다 | G-0(2026-12-21) A25: 범위를 Clip 경계 자동 전환으로 한정하는 날짜 주석을 해당 문구에 달았다 |

소유자 결정이 필요한 것:

1. 8-1: iPhone 12에서 Composition Preparation · First Usable Playback Readiness를 측정할지(여행 Project 재생만, Debug Trace는 설치 승인 필요) 또는 소유자 관찰("매우 빨리")과 현재 수치로 받아들이고 Phase 13에 넘길지; Individual Clip · Edited Project 측정의 처리.
2. 8-2: 전면 촬영 확인의 실행 시점(iPhone 14 Pro, 기기를 세운 상태).
3. 8-4: Preview 중 Project Delete 부분을 6-4 세션에서 함께 확인할지.
4. 8-5: 소유자 관찰 긍정 항목의 종료 확인.
5. 8-7: iPhone 14 Pro에서 30 → 24 fps 경계의 시각 판정.
6. O1 진입 지연을 V1에서 어떻게 다룰지(관찰 유지 / 측정 / Phase 13).
7. "Audio Fade / Audio Crossfade 없음" 문구의 범위 확인.
8. Phase 8 종료 또는 남는 항목의 Exception and Replanning 기록 — 이 대조는 종료를 판정하지 않는다; Phase 9 진입은 Phase 6–8 Exit 충족 또는 그 기록이 필요하다.

(2026-12-21 G-0: 위 결정 요청은 Phase 8 "G-0 결정 (2026-12-21, 내부 RC 마일스톤)"에서 항목별로 처리되었다; 남은 조건은 그 절을 따르며 Phase 8은 닫히지 않았다.)

### G-0 결정 (2026-12-21, 내부 RC 마일스톤)

이 절은 2026-12-21 소유자의 G-0 결정, 즉 Phase 6–8 미종료 항목 A1–A26의 항목별 처리를 기록한다.
결정은 내부 Release Candidate(RC) 마일스톤에만 적용된다: 최종 기한은 2026-12-24 00:00 KST(두 iPhone 12에 검증된 내부 RC 설치와 Smoke Test 완료), 내부 Build 목표는 2026-12-23 18:00 KST다.
일괄 예외 승인은 없으며 각 항목은 따로 결정되었다.
마일스톤 예외(연기)는 PASS가 아니며 요구사항을 영구히 없애지 않는다.
새로 발견되는 데이터 손실 · 손상, 녹화, Export 정확성 문제는 그대로 Release를 막는다.
Phase 6 · 7 · 8은 닫히지 않았다; 이 기록은 내부 RC의 판정이며 공개 출시 준비 완료를 뜻하지 않는다.
분류는 증거, 소유자 수용, 공식 예외, 남은 검증을 구별한다: **검증 완료 (증거)**는 기록된 증거로 닫은 항목, **소유자 수용 (조건부)**는 소유자가 조건을 붙여 받아들인 항목, **기기 확인 대기**는 실행이 승인되었으나 아직 결과가 없는 항목, **마일스톤 예외 (연기)**는 이 마일스톤에 한한 공식 연기, **문서 정리 완료**는 문구만 바꾼 항목, **미해결**은 조건이 아직 충족되지 않은 항목이다.
원본 항목 설명은 비공개 결정 준비 문서(소유자 결정 통합표 A절)에 있으며 근거는 위 Phase 6 · 7 · 8 "증거 대조 — 2026-12-21" 표다.

| # | 항목 | 결정 (2026-12-21) | 분류 | 남은 조건 |
| --- | --- | --- | --- | --- |
| A1 | 6-1 실제 저장 공간 부족 | 내부 RC에 한해 오류 주입 증거(iPhone 12 2026-10-07, iPhone 14 Pro L1–L3)를 받아들인다 | 소유자 수용 (조건부) | 실제 디스크 고갈 검증은 미결(Outstanding)로 남는다 |
| A2 | 6-2 최대 추가 저장 공간 | 저장 공간 계산이 원본 전체 Staging과 Import Workspace 요구를 포함하는지 확인한 뒤 종료한다 | 소유자 수용 (조건부) | 2026-12-21 코드 대조로 둘 다 포함됨을 확인했다(Phase 6 6-2 행) — 조건 충족; 합산은 경계별 순차 검사이며 합산 Peak의 연속 표본은 없다 |
| A3 | 6-3 Photos Provider 관측 | 이전에 검증된 Provider 범위 안에서 종료 | 검증 완료 (증거) | 범위는 G1(로컬 · 편집되지 않은 자산 · iOS 27); 그 밖의 Provider 형태는 검증되지 않았다 |
| A4 | 6-4 Import 중 Project 삭제 · 대체 | 실행 승인 | 기기 확인 대기 | iPhone 14 Pro Test Project에서만, 필수 소리 청취 확인 뒤, Snapshot 보존, 개인 Media 보호; 데이터 무결성 · 정리 실패는 면제하지 않는다 |
| A5 | 6-5 / Phase 7 · 8 Dynamic Type · Reduce Motion 기기 확인 | 연기 | 마일스톤 예외 (연기) | 현재 근거는 Simulator 감사와 390 pt Subset뿐이며 기기 확인은 남는다 |
| A6 | 공유 C0 Admission Slot 결함 | 연기 | 마일스톤 예외 (연기) | 결함은 열린 채 추적한다(Fail-closed, 잘못된 `저장 공간이 부족해요` 가능); 수정은 Production 변경 승인 필요 |
| A7 | D4 5항 ↔ D7a 문서 불일치 | 문서 정리 승인 | 문서 정리 완료 | DECISIONS D4에 D7a 기준 날짜 주석 |
| A8 | 전송 단계 준비 Overlay(ADR-042 Revision 4 개정 제안) | 연기 | 마일스톤 예외 (연기) | 기존 취소 · 데이터 무결성 보장이 그대로인 조건 |
| A9 | 7-1 iPhone 12 4K 긴 원본 성능 | 연기 | 마일스톤 예외 (연기) | 정확성 요구는 필수로 남는다(iPhone 14 Pro P1 · P2a · P2b 통과; Phase 7 7-1a는 G-0 밖 미해결) |
| A10 | 구간 화면 Toolbar 대비 감사 실패 | 연기 | 마일스톤 예외 (연기) | 감사 실패는 열린 채 남는다 |
| A11 | 7-2 Sound 남은 항목 | 승인된 300 ms 원본 소리 끝 Fade가 회귀 Test와 기기 청취를 통과한 뒤에만 종료 | 미해결 | 다른 청취 7개는 2026-12-21 iPhone 14 Pro 50 % 기본값으로 통과(7-2b); Fade는 구현 · 검증 중 |
| A12 | 7-3 음악 반복 Crossfade | 종료 | 검증 완료 (증거) | 없음(7-2b Crossfade 청취 PASS) |
| A13 | 7-4 세 단계 | 종료 | 검증 완료 (증거) | 없음 |
| A14 | 390 pt 9개 Clip Strip 배치 | 배치 검증에 한해 종료 | 검증 완료 (증거) | Simulator 증거는 배치 검증에만 쓰인다 |
| A15 | 7-5 Representative Thumbnail | iPhone 14 Pro 기기 배정 예외에 추가 승인 | 소유자 수용 (조건부) | iPhone 14 Pro 결과는 정확성 근거이며 iPhone 12 성능 근거를 대신하지 않는다 |
| A16 | 7-6 마지막 Clip 반복 | 종료 | 검증 완료 (증거) | 없음 |
| A17 | 7-7 자막 남은 확인 | 연기 | 마일스톤 예외 (연기) | 자막 내용 · Export 정확성에 영향이 없는 조건(영어 화면 기기, `최대` 이모지 쪽 여백, 재실행 뒤 사이 값) |
| A18 | "16:9 Project" 기기 Test 문구 | 문서 정리 승인 | 문서 정리 완료 | ADR-032에 따라 V1 적용 제외 |
| A19 | 8-1 Preview 기준 측정 | 기존 성능 관찰을 내부 RC 근거로 수용 | 소유자 수용 (조건부) | 남은 수치 측정은 Phase 13으로 연기 |
| A20 | 8-2 전면 좌우 반전 Clip | 종료 | 검증 완료 (증거) | 없음 |
| A21 | 8-4 Preview 중 Project 삭제 뒤 Media 해제 | 실행 승인 | 기기 확인 대기 | A4와 같은 조건 · 같은 세션 |
| A22 | 8-5 HDR에서 시작한 Clip의 SDR Preview | 종료 | 검증 완료 (증거) | 없음 |
| A23 | 8-7 30 → 24 fps 경계 | 종료 | 검증 완료 (증거) | 120 Hz 화면의 별도 시각 판정 기록은 없다 |
| A24 | O1 처음 진입 지연 | 관찰된 지연을 내부 RC에서 수용 | 소유자 수용 (조건부) | Phase 13에서 다시 평가 |
| A25 | "Audio Fade / Audio Crossfade 없음" 문구 | 문서 정리 승인 | 문서 정리 완료 | 범위를 Clip 경계 자동 전환으로 한정; 배경음악 Fade · Crossfade(ADR-057)와 300 ms 원본 소리 끝 Fade(구현 중)는 Preview와 Export에 포함 |
| A26 | 원인 미확인 녹화 미시작 1회(P14-handheld-3) | 연기 | 마일스톤 예외 (연기) | 진단 Log와 추적 유지(DECISIONS ADR-033 Revision 1) |

분류별 개수: 검증 완료 (증거) 8개(A3 · A12 · A13 · A14 · A16 · A20 · A22 · A23), 소유자 수용 (조건부) 5개(A1 · A2 · A15 · A19 · A24), 기기 확인 대기 2개(A4 · A21), 마일스톤 예외 (연기) 7개(A5 · A6 · A8 · A9 · A10 · A17 · A26), 문서 정리 완료 3개(A7 · A18 · A25), 미해결 1개(A11).

내부 RC 준비 완료를 선언하기 전에 남은 것:

1. A11: 300 ms 원본 소리 끝 Fade의 회귀 Test와 기기 청취 통과.
2. A4 · A21: 청취 확인 뒤 iPhone 14 Pro Test Project 세션 실행과 결과 기록(데이터 무결성 · 정리 실패는 면제하지 않음).
3. G-0 밖에서 열린 항목의 처리: Phase 7 7-1a(가져온 구간 소리 청취, Replace 경로 구간 확정).
4. Phase 9 Export 구현과 그 자체의 Gate · 기기 확인 — G-0과 별개다.

(2026-12-22 갱신: 1–3의 결과와 내부 RC 결정은 Phase 9 "내부 RC 증거 대조와 결정 (2026-12-22, `f8d2b92`)"에 기록했다 — A11 기기 PASS, A4 · A21 기기 PASS(범위 한정), 7-1a는 구간 소리 기기 PASS이고 Replace 경로는 기기 기록 없음; G-0 표의 원래 분류는 바꾸지 않았다.)

### Preview Baseline Measurement Evidence

Phase 8은 Physical iPhone 12에서 Individual Clip Preview, Representative Multiple Clip Project, Trim / Framing / Front Mirroring이 적용된 Edited Project와 Repeated Preview Open / Close를 포함한 재현 가능한 Preview Baseline Measurement Evidence를 남긴다.

Evidence에는 Scenario, Build / Commit, Project Shape, Composition Preparation, First Usable Playback Readiness, applicable한 Seek / Playback Responsiveness, Playback Stability, Memory와 Thermal Observation을 기록한다.

Preview Baseline Measurement는 M01 Canonical Composition Semantics를 유지하며 Performance를 이유로 Raw Preview Fallback이나 Editing Semantics 생략을 허용하지 않고 Phase 13 Performance Acceptance Profile의 Input으로 사용한다.

## UI Accessibility Verification

승인된 Preview Controls와 진입·종료 Navigation에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- Preview 결과가 Current Project Metadata의 Clip Order와 effective edited state에 일치한다.
- Preview는 SDR을 사용하고 HDR Source라는 이유로 HDR Preview / SDR Export의 이중 기본 Pipeline을 만들지 않는다.
- Clip 사이 재생은 현재 Order를 직접 연결하고 자동 Video Transition, Audio Fade 또는 Audio Crossfade를 삽입하지 않는다. (2026-12-21 문서 정리, G-0 A25 소유자 승인: 이 문장은 Clip 경계의 자동 전환에만 해당한다 — 배경음악 Fade-in · Fade-out과 반복 Crossfade(ADR-057), Project 끝 300 ms 원본 소리 Fade(ADR-057 개정, 2026-12-21 소유자 승인, 구현 · 검증 중)는 Preview와 Export에 포함된다.)
- Audio Sync가 유지된다.
- Preview를 위해 매번 하나의 완성 Video를 미리 Render하지 않는다.
- Individual Clip Preview와 Full Vlog Preview는 Raw Asset 기본 경로가 아니라 Shared Composition Semantics를 사용하며 Full Vlog Preview와 Export는 Clip Order, Trim, Framing / Scale / Position, Transform, Orientation, Front Mirroring, SDR과 Audio Inclusion을 같은 의미로 적용한다.
- iPhone 12 Preview Baseline Measurement Evidence가 `ROADMAP.md` 3.14절의 재현 가능한 Scenario와 Environment를 식별하며 Phase 13 Profile Approval의 Input으로 보존된다.
- Preview가 사용 중인 File은 실제 Reference Release 전까지 삭제되지 않는다.
- Clip Add, Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability Mutation 이후 Stale Composition을 무기한 사용하지 않으며 다음 유효 Preview는 새 State를 반영한다.
- 삭제된 Project 또는 이전 State의 Late Preview Result를 적용하지 않는다.
- 0 Clip Project에서는 Full Preview를 제공하지 않는다.
- Unresolved Unavailable Clip이 있는 Project에서는 Full Preview를 Block하고 해당 Clip을 Silent Skip하지 않으며 Healthy Clip의 Individual Preview는 계속 가능하다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

사용자가 Export 전에 현재 Vlog 결과를 신뢰할 수 있어야 한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 9 — Export, Photos Save, and Share

ADR-030과 Phase 7에서 승인한 가벼운 Clip Text를 최종 Output에 반영하고 Phase 8 Preview와의 일치를 검증하며 명확한 Final Output Action을 제공한다.

## Goal

동일한 Project State의 Full Vlog Preview와 같은 Clip Order, effective Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, SDR 및 Audio 의미를 하나의 1080p / 30 fps / SDR Video로 Export하고 Photos에 저장하거나 공유할 수 있게 한다.

## Included

- 승인된 Clip Text의 Export와 Preview Parity

- Export Service
- Shared Composition
- Canonical Composition Semantics와 Full Preview / Export Parity
- 1080p Output
- 30 fps Output
- SDR Output와 Preview / Export Color / Framing Parity
- Temporary Export File
- Successful Local Export Artifact
- Export Rendering / Photos Save Result State 분리
- Progress
- Cancel
- Photos Save
- Retry Photos Save
- Share Sheet
- Done / Discard Result Flow
- Active Consumer-aware Safe Cleanup
- Draft 유지
- Immutable Export Snapshot
- Export Source Media Usage와 Deferred Cleanup
- Project Delete 시 Export Cancellation / Invalid Target 적용

## Decision Gate Before Implementation

다음 항목은 이 Phase 전에 반드시 확정한다.

- H.264 또는 HEVC
- File Container
- 기본 Video Bitrate 방향
- Audio Format 방향
- Audio Bitrate
- Background Export 정책
- 재Export가 필요한 경우의 Export Retry 세부 정책
- 현재 Immutable Export Snapshot의 Project Duration / State와 승인된 Export Profile을 반영한 Export Storage Estimate Formula
- Export Temporary / Final Local Artifact와 Photos Save / Share Handoff까지의 Local Retention을 포함한 Safety Reserve 정책

MVP Export의 HDR vs SDR 방향은 ADR-022에서 SDR로 해결되었으며 이 Phase에서 다시 결정하지 않는다.

정확한 SDR Color Profile / Tagging과 Working Media Codec / Container, Upscaling 및 Raster Dimension Rule은 Phase 6 전에 해결한 기준을 사용하며 Export Codec / Container를 Working Media와 자동으로 동일하게 결정하지 않는다.

2026-12-21 (ADR-060, 소유자 승인): 위 Technical Decision Gate 항목은 다음과 같이 해결되었다 — H.264 High Profile, MP4 Container, 목표 평균 Video Bitrate 12 Mbps와 최대 Keyframe 간격 1초, AAC-LC 48 kHz Stereo 고정 192 kbps, 들리는 소리가 없는 Project의 무음 AAC Track, Background Export · 재개 없음(Background 이동 시 취소 · 정리), 재Export는 항상 새 Immutable Snapshot에서 시작하고 필수 Media 누락은 명시적 실패, 초기 Storage 요구량 `추정 출력 크기 × 2 + 256 MiB`, 1080 × 1920 · 고정 30 fps · SDR BT.709.

2026-12-21: 이 Gate에서 아직 Pending인 것 — 추정 출력 크기 공식의 정확한 상수(VBR 여유, `moov` 앞 배치의 임시 공간; Level 1, 측정 후 확정), `moov` 앞 배치(`shouldOptimizeForNetworkUse`), 파일 이름 · Metadata 정책, Artifact 위치 · Durable Identity 형식, 8 Mbps A/B 비교, 자막 Acceptance R4 · R6의 실제 촬영본 검증(합성 Stress 표본 S03 · S09 · S15는 Open).

Phase 9는 시작되지 않았으며 진입에는 Phase 6–8 미종료 항목별 예외 승인이 여전히 필요하다.

2026-12-24 갱신: 위 문장은 2026-12-21 당시 상태로 남긴다; Phase 9는 이후 내부 RC와 App Store 1.0 (2) 제출 마일스톤에 도달했다(아래 "App Store 제출 마일스톤 (2026-12-24, 1.0 (2))"); Phase 9 Acceptance · Exit 충족이나 종료를 선언하지 않는다.

2026-12-25 갱신: App Review 승인과 수동 출시가 완료되었다(아래 "App Store 공식 출시 마일스톤 (2026-12-25, 1.0 (2))"); 출시 마일스톤의 완료는 Phase 9 Acceptance · Exit 충족과 별개이며, 남은 요건은 같은 절에 적는다.

### Structural UX Gate Before Phase 9

Export UI 구현 전에 다음 Presentation 구조를 사용자 승인으로 결정한다.

- Export Action Placement와 Progress Presentation
- Exporting, local result ready, Saved to Photos, Photos save failed, Sharing과 Share cancelled / returned Result State Presentation
- Save Retry Placement, Share / Done Action 배치와 unsaved Result Discard Confirmation
- Render Failure, Photos Save Failure와 Storage Preflight Failure의 Presentation이 구현 구조에 영향을 주는 부분
- Empty / Unavailable Project에서 Export가 Blocked일 때의 State Presentation

Export 완료 후 Share / Done, iOS Share Sheet와 Draft 유지는 이미 확정된 요구사항이며 재결정하지 않는다.

이 Gate는 UI Decision Timing만 정의하며 ADR-025의 Photos Save / Share File Lifecycle과 Temporary File Policy를 다시 결정하지 않는다.

Background Export, 재Export가 필요한 경우의 Retry 세부 정책과 Exact Copy는 별도 Pending으로 유지한다.

2026-12-21 (ADR-061, 소유자 승인): 이 Gate의 Lifecycle · 화면 흐름 부분은 해결되었다 — `최종 확인` 하단의 `영상 저장` / `공유`, 준비 → 영상 만들기(실제 Progress, `취소`) → 사진 앱에 추가(취소 불가) → 저장됨(`공유하기` / `완료`), 같은 결과 다시 저장 확인, 저장하지 않은 결과의 Session 보존과 무효화 · Project 닫기 · 대체 · 재실행 시 명시적 확인(U-2 Option B, ADR-025 유지), Render 성공과 Photos 저장 성공 구분, 결과를 알 수 없는 Photos 저장의 사용자 확인 재시도, 사진 권한은 저장 시에만 요청하고 공유는 권한 불필요. Background Export와 재Export 정책은 ADR-060으로 해결되었다.

2026-12-21: 이 Gate에서 아직 Pending인 것 — 모든 정확한 문구(Copy), Empty / Unavailable 등 차단 상태의 배치 · 문구, 공유 창 제외 항목, 사진 권한 설명 문구 변경, Artifact 위치 · Durable Identity 형식.

## Implementation Tasks

1. Export 시작 시 현재 유효한 Project의 Immutable Logical Snapshot을 확보하고 Individual Clip Preview 및 Full Vlog Preview와 공통 Canonical Composition Semantics를 사용하여 Snapshot을 Export한다.
2. `AVAssetExportSession` 기반 MVP Export를 구현한다. (2026-12-21 ADR-060, 소유자 승인 Level 2 변경: Render Path는 `AVAssetReader`(Video Composition + Audio Mix Output) + `AVAssetWriter`와 C1 자막 Overlay로 바뀌었다 — `AVAssetExportSession`은 Video Bitrate · Keyframe 간격 · AAC 192 kbps를 지정할 수 없고 Spike에서 Audio를 44.1 kHz로 냈으며, `AVVideoCompositionCoreAnimationTool`은 Reader 출력과 함께 쓸 수 없다. `ARCHITECTURE.md` §48–§50 동기화는 구현 전 남은 작업이다.)
3. Portrait는 1080 × 1920으로 Export한다.
4. Landscape는 1920 × 1080으로 Export한다.
5. Output은 30 fps / SDR 정책을 따르고 동일한 Snapshot State의 Full Vlog Preview와 Clip Order, effective Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, Audio Inclusion 및 SDR Interpretation을 같은 의미로 적용한다.
6. Export Result를 Temporary Location에 생성한다.
7. Progress State를 UI에 제공한다.
8. Export Cancel을 처리한다.
9. Export Process 성공, Output File 존재, Output Validation 성공과 Durable Export Operation Identity 연결을 모두 확인한 뒤에만 Successful Local Export Artifact를 만들고 Export Rendering Success로 전환한다.
10. Successful Local Export Artifact를 Photos Save Consumer에 전달하고 Photos Save Success와 Photos Save Failure를 Export Rendering Success와 별개로 처리한다.
11. Photos Save Failure에서는 같은 Valid Local Export Artifact를 사용한 Save Retry와 Share를 제공하며 단순 Photos Save Failure 때문에 동일 Project를 다시 Render하지 않는다.
12. iOS Share Sheet에 같은 Successful Local Export Artifact를 전달하고 Share Sheet 또는 Share Handoff가 Active인 동안 Artifact Physical Cleanup을 Defer하며 Share Cancel을 Export Failure로 처리하지 않는다.
13. Photos Save Success 후에는 Share와 Done을 제공하고 Photos Save에 성공하지 않은 Done 또는 close 요청에는 explicit Discard Confirmation을 적용하며 Cancel은 Result Flow와 Artifact를 유지한다.
14. Result Flow가 Resolved되고 Active Consumer, Retry와 Recovery Requirement가 없을 때만 Local Export Artifact를 Idempotent하게 Cleanup한다.
15. Export 성공 후 Draft를 삭제하지 않는다.
16. Temporary File Cleanup 정책을 적용한다.
17. Snapshot에 Clip Identity / Order, Availability, effective Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirror Semantics, Media Reference, Audio Presence와 SDR / Video Composition State를 포함한다.
18. Snapshot 획득과 Source Media Usage 등록을 Cleanup과 조정하고 Export 종료 또는 취소 후 실제 Reference Release까지 Source Media를 보존한다.
19. Export 시작 이후 일반 Clip Edit / Reorder / Clip Delete가 진행 중인 Export Snapshot과 결과를 소급 변경하지 않도록 한다.
20. Project Delete 시 먼저 Invalid Target을 확립하고 Export에 Cancellation을 요청하며 실제 Release 이전의 Physical Cleanup과 Late Result의 Project Commit을 차단한다.
21. Export 시작 전에 하나 이상의 Usable Committed Clip, Unresolved Unavailable Clip 부재와 Valid Composition Source를 확인하고 0 Clip 또는 Unresolved Unavailable Project에서는 Export Operation을 시작하거나 Silent Omission Output을 만들지 않는다.
22. Project Delete 이후에도 Active Photos Save 또는 Share Consumer가 사용하는 Successful Local Export Artifact를 보존하고 Consumer 종료와 Retry 또는 Recovery Requirement 해제 뒤에만 Cleanup하며 이미 Photos에 저장된 외부 결과에는 영향을 주지 않는다.
23. Export Progress / Completion, Photos Save Failure, Share / Done과 Discard Confirmation에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
24. Export Operation을 시작하기 직전에 작업 대상 Volume의 현재 Usable Capacity를 확인하고 Immutable Export Snapshot의 Duration / State, 승인된 Export Profile, Temporary Output, Final Local Artifact, Photos Save / Share Handoff까지 Mellow가 보존하는 Local Artifact와 Safety Reserve를 반영한 Required Free Space를 계산한다.
25. Export Storage Preflight가 실패하면 Export Operation이나 Partial Output을 시작하지 않고 해당 Export만 차단하며 기존 Draft와 Recording / Import 등 다른 사용 가능한 기능을 자동 차단하지 않는다.
26. Storage 부족 때문에 승인된 1080p / 30 fps / SDR Export Quality, Audio, Project Duration이나 Clip 수를 조용히 낮추거나 제한하지 않는다.
27. Preflight 통과 후 Temporary Export 또는 Finalization 중 Disk Full이 발생하면 Partial Output을 성공한 Export로 노출하지 않고 기존 Draft와 Source Media를 보존하며 ADR-020 / ADR-021 / ADR-025에 따라 Artifact를 분류하고 Cleanup을 재시도 가능하게 한다.
28. 사용자가 공간을 확보한 뒤 동일하거나 새로 획득한 승인된 Snapshot 정책에 따라 Export를 안전하게 재시도할 수 있게 하며 Local Storage Preflight가 Photos Library 저장 성공을 보장한다고 가정하지 않는다.

이 Lifecycle 계약은 ADR-025의 Result Artifact Lifecycle과 B03의 Source-media Lifetime 및 Project Validity를 함께 적용한다.

2026-12-21 구현 기록 1(`phase/09-export`, Simulator Unit Test만): ADR-060 Export Profile 상수와 `Mellow_yyyyMMdd_HHmm.mp4` 파일 이름(같은 이름은 `_2`, `_3`)을 구현했다.
2026-12-21 구현 기록 1: Task 24 · 25의 Storage 요구량 `추정 출력 크기 × 2 + 256 MiB`를 Fail-closed로 구현했고 추정 공식 상수(VBR 1.25, Header 1 MiB)는 Pending이라 한곳(`ExportStorageEstimator`)에 모았다.
2026-12-21 구현 기록 1: Task 6 · 16의 Operation Directory(`Application Support/Mellow/Exports/<UUID>/`)와 Sidecar Manifest, `.sb-*` Sidecar를 포함한 Directory 단위 정리, 시작 시 Sweep(미완성 · 저장 완료 결과 삭제, 저장하지 않은 결과 유지)을 구현했다; 기기 검증은 하지 않았다.
2026-12-21 구현 기록 2: Task 1 · 2 · 5 · 9 · 17 · 21 — 확정된 Project 상태 하나에서 만든 Immutable Export Snapshot(Fingerprint 포함)과 공유 `VideoCompositionBuilder`의 Export 전용 Strict Mode(Clip 소리 · 음악 누락, 한 Frame 넘게 짧은 Video를 Typed Error로; Preview는 그대로)를 구현했다.
2026-12-21 구현 기록 2: ADR-060 Render Path(`AVAssetReader` + `AVAssetWriter`, C1 자막, 저장값 기반 Audio Mix, 빈 구간과 소리 없는 Project의 무음 AAC, 출력 검증)를 구현했고 Simulator Integration Test로 1080 × 1920, 30 fps Grid, H.264 High, BT.709, Keyframe 1초 이내, AAC 48 kHz Stereo 약 192 kbps, 길이, 자막 위치, 누락 Media 실패, 취소 정리를 확인했다.
2026-12-21 구현 기록 3: Task 10 – 14 · 22 · 28 — Export 상태 기계(준비 → 영상 만들기 → 사진 앱에 추가 → 결과), Session 결과 보존과 재사용, 편집 후 · `완료` · 나가기 · 재실행 때의 확인, Background 취소, Rendering 중 자동 잠금 방지와 복원, 이동하지 않는 Photos 저장과 결과를 알 수 없는 저장의 확인 후 재시도를 Fake를 쓴 Unit Test로 확인했다.
2026-12-21 구현 기록 4: Task 7 · 8 · 23 — `최종 확인`의 `영상 저장` / `공유`, 진행 화면(실제 비율, `취소`), 결과 화면, 실패 · 확인 Alert, 공유 창(`.saveToCameraRoll` 제외)을 연결하고 UI Test(Scripted Renderer)로 확인했다; 실제 Encoding의 iPhone 12 확인과 Photos 실제 저장 확인은 하지 않았다(Needs Device Test).
2026-12-21 구현 기록 5: ADR-057 Revision 3(Project 끝 300 ms 원본 소리 Fade-out)을 병합했고, Export는 같은 공유 Audio Mix(`fadesAtProjectEnd` 유지)를 쓰며 출력 PCM에서 끝 구간이 줄어드는 것을 Simulator Integration Test로 확인했다; 기기 청취 확인은 하지 않았다.

## Unit Tests

- Export Profile
- Output Canvas
- Export State Machine
- Retry State
- Render Success와 Photos Save Success의 분리
- Successful Local Export Artifact Validation과 Durable Result Identity
- Photos Save Failure에서 같은 Artifact를 사용하는 Save Retry와 Share
- Share Cancel의 Artifact 보존
- Saved Done과 unsaved Done / Discard의 Cleanup Eligibility
- Active Consumer가 존재하는 Artifact의 Physical Cleanup Defer
- Export Snapshot의 최소 Composition State와 불변성
- Export Snapshot Duration / State와 승인된 Profile 기반 Estimated Peak Additional Storage 및 Safety Reserve 입력 적용
- Export Storage Preflight 실패 시 Export Operation 미시작과 Operation-scoped Failure State
- Storage 부족 시 Output Quality / Audio / Project Scope Silent Downgrade 금지
- Runtime Disk Full의 Partial Output 비성공 처리와 기존 Draft 보존
- 0 Clip 또는 Unresolved Unavailable Project에서 Export Operation이 시작되지 않고 Silent Omission Output이 생성되지 않는지 확인

## Integration Tests

- Portrait Export
- Landscape Export
- Mixed Source Export
- 4K Imported Clip 포함 Export
- Audio 유지
- Trim 반영
- Framing 반영
- Output Resolution 확인
- Output Frame Rate 확인
- SDR Output 확인 및 HDR Export 경로 제외
- SDR / HDR / Dolby Vision에서 시작한 Clip을 포함한 동일한 Snapshot State의 Full Vlog Preview / Export Clip Order, Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, Audio Inclusion과 SDR Parity
- Full Vlog Preview와 Export가 자동 Video Transition, Audio Fade 또는 Audio Crossfade를 삽입하지 않는지 확인 (2026-12-21 문서 정리, G-0 A25 소유자 승인: 이 확인은 Clip 경계의 자동 전환에만 해당한다 — 배경음악 Fade-in · Fade-out과 반복 Crossfade(ADR-057), Project 끝 300 ms 원본 소리 Fade(ADR-057 개정, 2026-12-21 소유자 승인, 구현 · 검증 중)는 Preview와 Export 모두에 들어 있어야 하며 Export Test 기대값도 이 범위를 따른다.)

2026-12-21 문서 동기화 미결(승인 전, 문구는 바꾸지 않음): Task 4 · 위 `Landscape Export` · Acceptance Criteria의 Landscape 1920 × 1080 문구는 ADR-032(V1 Portrait 전용)와, 위 "Audio Fade 또는 Audio Crossfade를 삽입하지 않는지" 문구와 같은 취지의 Acceptance 문구는 ADR-057 배경음악 Fade · 반복 Crossfade와 범위가 맞지 않는다; 두 항목은 Open 문서 동기화 항목이며 별도 승인 후 정리한다.

### Export Lifecycle Integration Tests

- Export 시작 후 Clip Edit / Reorder / Clip Delete가 진행 중인 Snapshot과 Output을 변경하지 않는지 확인
- Export 시작 → Clip Delete → Undo 종료 이후에도 Source Media가 유지되고 실제 Export Release 후 안전 조건에 따라 정리되는지 확인
- Project Delete 시 Cooperative Cancellation 요청과 Invalid Target의 Late Commit 차단
- Cancellation 요청 이후 아직 사용 중인 Source Media의 조기 삭제 방지
- 늦게 생성된 Uncommitted Artifact의 안전한 Cleanup과 삭제된 Project Resurrection 방지
- Project Delete가 이미 Photos에 저장 완료된 외부 Export 결과에 영향을 주지 않는지 확인
- 짧은 Project와 더 큰 Project에서 Immutable Export Snapshot Duration / State 기반 Peak Additional Storage Estimate 검증
- Export Storage Preflight 실패 시 Export Operation / Partial Output 미시작과 기존 Draft 보존
- Temporary Export와 Finalization 중 Runtime Disk Full에서 Partial Output 비노출, Source Media 보호와 Retry 가능한 Cleanup
- 공간 확보 후 Export Retry와 Local Preflight 통과 이후 별도로 실패할 수 있는 Photos Save 상태 분리
- Render Success와 Photos Save Success
- Render Success와 Photos Save Failure
- Photos Save Failure 후 Save Retry Success
- Photos Save Failure 후 Share
- Share Cancel
- Share Handoff Return
- Photos Save Success 후 Done
- unsaved Result Done에서 Discard Cancel
- unsaved Result Done에서 Discard Confirm
- Rendering 중 Export Cancel
- Photos Save Failure가 Re-render를 유발하지 않는지 확인
- Active Share가 Artifact Cleanup을 막는지 확인
- Export Rendering 중 Project Delete
- Active Photos Save 또는 Share 중 Project Delete
- Photos Save 완료 후 Project Delete가 External Photos Result에 영향을 주지 않는지 확인
- 0 Clip Project와 Unresolved Unavailable Clip이 Export를 Block하고 사용자가 Replace 또는 Delete로 문제를 해결한 뒤에만 Export를 시작할 수 있는지 확인

## Physical Device Test

iPhone 12에서 다음을 검증한다.

- Short Project
- Representative Project
- Larger Project
- Photos Save
- Share Sheet
- Export Cancel
- Export Retry
- Photos Save Failure 후 Save Retry와 Share
- Share Cancel / Return
- unsaved Result Discard Confirmation
- 짧은 Project와 더 큰 Project의 실제 Export Peak Additional Storage 및 Snapshot 기반 Estimate 합리성
- Export Storage Preflight 부족 시 Export 미시작, 기존 Draft 보존과 다른 기능의 불필요한 전역 차단 없음
- Runtime Disk Full 주입 가능한 범위에서 Partial Output 미노출, Cleanup / Recovery와 공간 확보 후 Retry
- Background 이동 시 현재 정책
- Export 중 Clip Mutation / Undo 종료와 Project Delete 후 실제 Media Release 경계
- SDR / HDR / Dolby Vision Source가 혼합된 Project의 SDR Export와 동일한 Snapshot State의 Full Preview Clip Order, Trim, Framing / Scale / Position, Transform, Front Mirroring, Audio 및 SDR 비교

### Export Baseline Measurement Evidence

Phase 9는 Physical iPhone 12에서 Short, Representative, Larger Project와 Mixed Clip Source, Trim, Framing, Front Mirror를 포함한 재현 가능한 Export Baseline Measurement Evidence를 남긴다.

Evidence에는 Scenario, Build / Commit, Approved Export Codec / Container / Bitrate Profile, Immutable Export Snapshot Duration / State와 Project Shape, Elapsed Export Observation, Throughput 또는 Duration Relationship, Peak Memory, Peak Storage, Thermal, Output Validation, Preview / Export Parity와 Repeated Export Stability를 기록한다.

이 Baseline Measurement는 ADR-024 Storage Contract와 ADR-025 Artifact Lifecycle을 유지하며 Final Numeric Performance Threshold는 해당 Export Profile과 함께 Phase 13 Performance Acceptance Profile에서 승인한다.

### 내부 RC 증거 대조와 결정 (2026-12-22, `f8d2b92`)

이 절은 내부 Release Candidate(RC) `integration/rc-1` `f8d2b92`의 증거와 2026-12-22 소유자 결정을 기록한다.
내부 RC는 실제 사용 시험을 위한 내부 빌드이며 공개 출시 준비 완료를 뜻하지 않는다; Phase 6 · 7 · 8 · 9는 닫히지 않았다.
분류: **기기 PASS**(실기기에서 확인), **자동 Test PASS**(Unit · UI Test만), **PARTIAL**(일부만 확인), **UNVERIFIED**(확인하지 않음), **내부 RC 예외**(소유자가 항목별로 승인한 예외, PASS가 아님), **미해결 후속**(열린 채 추적).
일괄 예외 승인은 없다; 자동 Test 증거를 기기 PASS로 바꾸지 않는다.
원본 Log · Snapshot · 측정 파일은 저장소 밖 비공개 증거 저장소에 있다.

**빌드와 자동 검증**

| 항목 | 결과 | 분류 |
| --- | --- | --- |
| Unit Test (`f8d2b92`, iPhone 16e Simulator) | 1,541개 통과, 실패 0, 기존 Skip 1 | 자동 Test PASS |
| UI Test (`f8d2b92`, iPhone 16e Simulator) | 2차 전체 138개 통과, 실패 0 | 자동 Test PASS |
| UI Test 1차 정체 | `testCaptionFontsAcrossScriptsAndStyles`에서 XCTest가 매 동작 "animations complete"를 기다리며 약 8,500초 정체, 앱은 대기 상태; Simulator 재부팅 뒤 단독 · 전체 모두 통과; 증거 보존, 원인은 확정하지 않음 | 미해결 후속 (Test 환경) |
| iPhone 18 Pro Max Simulator 전용 UI 실패 5건 | 기존 기록 그대로 | 미해결 후속 (Simulator 전용) |
| `CameraSessionWorker` 컴파일러 경고 3개 | `f8d2b92`에서 0개; 해당 Object File의 Disassembly는 차이 0(실행 명령 동일) | 자동 검증 |
| 번들 음악 10곡 | SHA-256 Manifest(`Tools/bundled-music.sha256`)와 Release 무결성 검사 10/10 | 자동 검증 |

**실기기 — iPhone 14 Pro (Release `c70e0f8` · `f8d2b92`)**

| 항목 | 결과 | 분류 |
| --- | --- | --- |
| Export 품질 A–D(자막, Clip 순서 · 구도 · Crop, 원본 소리와 음악 균형 · Crossfade · 두 끝 Fade, A/V Sync와 재생) | 소유자 확인 | 기기 PASS |
| 165–175초 30 → 24 fps 구간 | 소유자 확인; 객관 측정 5,717 Frame 모두 1/30초 간격, Keyframe 간격 ≤0.967초 | 기기 PASS |
| 공유(공유 창, 중복 `비디오 저장` 없음, 받는 쪽 재생) | 소유자 확인 | 기기 PASS |
| 300 ms 원본 소리 끝 Fade (A11) | 소유자 청취와 회귀 Test | 기기 PASS |
| 구간 가져오기 소리 (7-1a 일부) | 구간으로 가져온 Clip 3개 소리 · Sync · 잡음 없음 소유자 확인 | 기기 PASS |
| ADR-033 Amendment 3 자세 | 기기 검증; 거의 수평 · 차가운 시작 한계 기록 | 기기 PASS (한계 기록) |
| A4 Import 중 Project 삭제 · 대체, A21 Preview 중 삭제 뒤 Media 해제 | Test Project에서 실행; Normalization · Commit 도중 삭제는 실제 UI로 도달할 수 없음(한계 기록) | 기기 PASS (범위 한정) |
| Export 결과 관리(ADR-061): 렌더와 Photos 저장, 중복 저장 확인, 재실행 뒤 복구 화면과 네 동작, 저장하지 않은 영상 2개, 교체 경고와 각 단계 취소, 삭제 경고, 저장된 결과 정리, Background 취소와 작업 폴더 정리 | 자동 실기기 실행 | 기기 PASS |
| 안정성 | 녹화 39회, 전 · 후면 전환 22회, Background 11회, Siri 6회, 3분 이상 Export 8회, 취소 5회; 앱 실패 · Crash · Watchdog 0; Jetsam은 시스템 Process만 종료; 최대 메모리 72.4 MB | 기기 PASS |
| 지속 사용 | 충전 중 약 4분마다 3분 영상 렌더 조건에서 19.6분에 Serious로 규칙대로 중단 | PARTIAL → 내부 RC 예외 E4 |

**실기기 — 소유자 iPhone 12, 격리 앱 Mellow Test (2026-12-22)**

Mellow Test는 `f8d2b92`를 Bundle ID와 표시 이름만 바꾸어 같은 Release 설정으로 빌드한 별도 앱이다; 기계어 Disassembly 차이 0, 55개 Section 동일, Resource 동일, 음악 10/10.
기존 Mellow와 개인 여행 Project에는 쓰지 않았다.

| 항목 | 결과 | 분류 |
| --- | --- | --- |
| 원래 여행 Project 무결성 | 시험 전 · 후 30개 파일 중 29개 바이트 동일(Project 저장소와 원본 영상 5개 포함); 다른 1개는 iOS Metal Cache 잠금 파일(`Library/Caches`)로 사용자 데이터가 아님 | 기기 PASS |
| Photos 권한 요청 · 설명 문구 | 실기기 System Alert가 승인 문구와 일치 | 기기 PASS |
| Photos 권한 거부: 녹화 차단 안내, Export 저장 실패 안내, 결과 보존(`saveFailed`) | 확인 | 기기 PASS |
| 거부 뒤 재시도 | 재실행 → 복구 화면 → `다시 저장` → Photos에 200초 영상 1개, 결과 정리; 연결 끊김으로 Tap · 허용 단계 Log가 없어 결과로 확인 | 기기 PASS (결과로 확인) |
| 공유 중 결과 보호 | 공유 창이 열린 동안 결과 파일 유지 | 기기 PASS |
| 화면 꺼짐 방지 (E6) | 렌더 중 켜짐 유지, 완료 뒤 · 취소 뒤 자동 잠금 정상, 원래 설정 복원(소유자 확인); 화면을 보는 동안 어두워지지 않은 것은 Face ID 주의 인식 기능 때문으로 판단 | 기기 PASS |
| 카메라 | 실행 직후 Shutter 활성 0.05초, 전환 0.30–0.31초, Background 복귀 0.75초; 녹화 26회, 전환 20회, Background 10회, Siri 5회 실패 0 | 기기 PASS |
| 가져오기 · 구간 가져오기 · 편집 · 재생 | 40 → 47 Clip, 232초 Project; 232초 전체 재생 끊김 0 | 기기 PASS |
| Export 성능과 결과물 | 232초 Project 렌더 44.3–53.8초(보충 세션 21회 실패 0, 연속 15회 동안 느려지지 않음); 1080 × 1920 H.264 30 fps, 6,000 Frame 모두 1/30초, Keyframe 간격 ≤0.967초, AAC 48 kHz Stereo | 기기 PASS |
| 메모리 (E5) | 같은 Process 6회 왕복(편집기 진입 · 재생 · 취소 · 렌더 · 버리기)에서 카메라 대기 약 56–58 MB로 안정, 연속 렌더 15회 동안 62–66 MB, 최대 74.0 MB; 측정 범위에서 끝없는 증가 없음 | 기기 PASS (측정 범위 한정) |
| 발열 (E4) | 첫 세션 Serious 3회(약 35분 혼합 사용 뒤, 휴식 뒤 9분 · 3분); 보충 세션 약 20분 반복 작업 Nominal, 연속 렌더 15회 Fair 이하, 3분 안에 Nominal 회복 | PARTIAL → 내부 RC 예외 E4 |
| Crash · Jetsam · Watchdog | 앱 Crash 0, Watchdog 0; Jetsam 3건은 시스템 Process만 종료 | 기기 PASS |
| 자동화 연결 | 첫 세션 USB 재연결 반복으로 자동화 중단; 재연결 뒤 안정; 원인(케이블 · 포트 · 충전)은 확정하지 않음 | 앱 결함 아님 (Test 환경) |

**2026-12-22 소유자 결정 (내부 RC)**

| # | 항목 | 결정 | 분류 | 남은 조건 |
| --- | --- | --- | --- | --- |
| E1 | Photos 저장 결과 불확실 | 승인 | 내부 RC 예외 | 기기 UNVERIFIED 유지; 근거 `ExportFlowModelTests` 2개(`testRelaunchRestoresAnUnknownSaveOutcomeAndNeverRetriesSilently`, `testFailedOrUncertainSaveNeverCausesDeletion`); 공개 출시 전 재검토 |
| E2 | Project 생성 실패 | 승인 | 내부 RC 예외 | 기기 UNVERIFIED 유지; 근거 `HomeModelTests` · `SelectClipsImportFlowTests` · `SelectClipsSaveOutcomeTests` · `ProjectsEntryModelTests`의 6개; 공개 출시 전 재검토 |
| E3 | 가져오기 결과 불확실 | 승인 | 내부 RC 예외 | 기기 UNVERIFIED 유지; 근거 `EditorSaveOutcomeTests` · `ImportAttemptCoordinatorTests` · `ImportRetryControllerTests`의 4개; 공개 출시 전 재검토 |
| E4 | 지속 사용 · 발열 | 승인 | 내부 RC 예외 | 첫 발열 결과가 해결되었다고 보지 않는다; USB · 충전을 원인으로 확정하지 않는다; 발열 상태에 따른 앱 동작은 향후 개선, 공개 출시 전 재검토 |
| E5 | 메모리 안정성 | 측정 범위 안에서 PASS | 기기 PASS (범위 한정) | 더 긴 사용은 검증하지 않았다; 모든 누수를 배제했다고 주장하지 않는다 |
| E6 | 화면 꺼짐 방지 | 소유자 참여 확인으로 PASS | 기기 PASS | 없음 |
| A26 | 원인 미확인 녹화 미시작 | 열린 채 관찰; 내부 RC에서 차단하지 않음 | 미해결 후속 | 원래 실패 증거와 Release 진단 Log 유지; 이후 iPhone 14 Pro RC 세션 39회와 iPhone 12 26회 모두 시작(재현 없음); 신혼여행 iPhone 12 Smoke Test에 녹화 시작 확인 포함; 해결로 분류하지 않음 |

E1–E3 근거 12개는 모두 `f8d2b92` 전체 Unit Test 실행에서 통과했다.

**남은 미해결 후속 (변경 없음)**

- FU-1 최대 Dynamic Type 제목 잘림: iPhone 16e Simulator, 한국어, 가장 큰 접근성 글자 크기에서 복구 결과 화면(ko-16) 제목이 한 줄로 잘려 보인다; 본문과 네 동작은 보이고 누를 수 있으며 접근성 Label에는 전체 제목이 있다; 연기된 접근성 문제로 기록하며 접근성 PASS가 아니다. 2026-12-23 갱신: ADR-063 A5(브랜치 `feat/width-adaptive-typography`, main 미통합)로 같은 조건의 Simulator에서 제목 전체가 보임을 확인했다; 실기기 확인과 main 통합 전까지 열린 항목으로 둔다.
- ADR-063 A1–A7 접근성 크기 배치(2026-12-23): Simulator 5개 폭 × 3개 언어 검증 완료, 실기기 직접 확인 대기, main 미통합; 日本語 Projects 보조 Button의 큰 글자 단어 중간 줄바꿈은 외형 후속 항목으로 남긴다.
- Phase 7 7-1a의 사용할 수 없는 Clip Replace 경로 구간 확정: 기기 기록 없음.
- G-0 마일스톤 예외(A5 · A6 · A8 · A9 · A10 · A17)와 조건부 수용(A1 · A2 · A15 · A19 · A24)은 그대로다.

### App Store 제출 마일스톤 (2026-12-24, 1.0 (2))

Phase 9는 App Store 제출 마일스톤에 도달했다; App Review 승인과 공개 출시는 아직 Pending 마일스톤이며 Phase 9 종료를 뜻하지 않는다.

2026-12-25 갱신: 이 절은 2026-12-24 제출 당시의 기록으로 남긴다; App Review 승인과 수동 출시는 이후 완료되었고 현재 상태와 남은 후속 항목은 아래 "App Store 공식 출시 마일스톤 (2026-12-25, 1.0 (2))"을 따른다.

| 항목 | 값 |
| --- | --- |
| App Store 이름 / 표시 이름 | Mellow: Everyday Vlog / Mellow |
| Bundle ID / Apple ID | `com.mellow.Mellow` / 6851109478 |
| Version / Build | 1.0 / 2 |
| 제출 | 2026-12-24 00:58 KST, Submission ID `b71cf151-03a7-4fad-8758-79301fba830d` |
| 상태 | Waiting for Review(소유자 제공 App Store Connect 화면) |
| 출시 방식 | 수동 출시(Manual release) |
| 업로드 Archive 소스 | `74b9da5`(로컬 주석 Tag `appstore-1.0-2-74b9da5`, 미푸시) |
| main 통합 | `30134c6..e82370f` Fast-forward, 푸시 완료 |
| 지원 / 개인정보 URL | `https://lunalism.github.io/Mellow/support/` / `https://lunalism.github.io/Mellow/privacy/`(`gh-pages` `58af007`, 개인정보처리방침 시행일 2026-12-24) |

**자동 검증(Claude 실행)**

- 전체 회귀: Unit 1569/1570 통과(1 Skip), UI 149/153 통과(2 Skip은 스크린샷 Tour); UI 실패 2건은 ADR-064 더 보기 Menu를 반영하지 않은 낡은 단정문이었고 Test 전용 `1dd86d6`으로 고친 뒤 3회씩 재실행 6/6 통과(Simulator, 실기기 아님).
- Archive 1.0 (2): Coverage 계측 없음, Privacy Manifest · `ITSAppUsesNonExemptEncryption = NO` 포함, 실행 파일 SHA-256 `e0fbebee4982d4fe493b0f36d8b3ff7e51d52b3b0d6c248c5272927d7fe16cdd`, dSYM UUID `5C0EE253-E077-3B5D-8AE9-3C2F475699BC`.
- 공개 웹사이트: HTTPS 200, 비로그인 접근, ko/en/ja, 언어 전환 · 유지, 모바일 · 데스크톱, Light/Dark, 연락처, 자산, Archive에 든 URL과 일치(Headless Chrome 35개 항목 통과).

**소유자 보고 수동 검증**

- Xcode Organizer Validate PASS, App Store Connect Upload · Processing 완료, TestFlight App Icon 정상, Internal Group `Mellow Internal`.
- iPhone 14 Pro TestFlight 설치와 촬영 · 가져오기 · 편집 · 자막 · 배경음악 · 내보내기 · 지원 및 개인정보 Link Smoke Test PASS.
- iPhone 12(소유자 기기) TestFlight 1.0 (2) 정상 동작 PASS(2026-12-24); 세부 Test Case · 측정 · Log는 제공되지 않았고, 기존 여행 Project의 Hash 무결성은 독립적으로 검증하지 않았다. 이전 내부 RC `30134c6`의 iPhone 12 검증과는 별개다.
- 3개 언어 App Store Screenshot 업로드, 가격 · App Privacy 설정, App Review 제출 완료.
- 음악 권리: 소유자 진술(Owner attestation)로 기록했고 독립 계약 증빙 수집은 비공개 후속 항목이다.

**미검증 · Pending**

- Apple App Review 결과, 필요 시 심사 소통 대응, 실제 국가별 판매 가능 여부 확인. (2026-12-25 갱신: 심사는 승인으로 완료, 실제 국가별 다운로드 확인은 아래 공식 출시 마일스톤으로 이관)
- 승인 뒤 소유자의 명시적 허가로 수동 출시한다. (2026-12-25 갱신: 소유자가 수동 출시를 완료)
- 음악 권리 독립 증빙의 비공개 수집.
- 통합 보관소의 별도 저장 장치 Backup과 Checksum 검증.
- 릴리스 Tag 공개(선택, 별도 승인).
- 내부 RC 예외 E1–E4, A26, FU-1, G-0 예외와 조건부 수용, 연기된 개선 항목은 그대로 유지한다.

**수용된 제한(소유자 승인 2026-12-24):** 웹사이트 언어는 브라우저 언어를 따르므로 iOS 앱별 언어 설정과 다를 수 있다; 배포 Archive에는 개발용 Coverage 계측이 없다(내부 RC 바이너리와 다름); Headless Chrome 연결 끊김으로 언어 유지 항목을 따로 재실행해 통과했다.

**Release Freeze:** 1.0 (2)는 심사 중이며 새 기능 · UI 변경 · 최적화 · 추정 Bug Fix · 재Build · 재Upload · 심사 취소나 변경 · 자동 출시를 하지 않는다; 이후 앱 변경은 별도 소유자 승인이 필요하다.

**프로젝트 마감(2026-12-24):**

- 업로드한 1.0 (2)는 iPhone 12와 iPhone 14 Pro 모두에서 소유자 보고 TestFlight PASS를 받았다.
- 신혼여행 iPhone 12 설치: 수행하지 않음 / 종료(NOT PERFORMED / CLOSED). 출발 전에 설치하지 않았을 뿐 결함이나 설치 실패는 없었고, 별도 요청이나 앱 공개 전까지 미룬다; 현재 출시 요건이 아니다. A26 표의 해당 기기 Smoke Test 언급은 당시 계획이며 A26은 계속 미해결 후속이다.
- 제출 후 정리 완료: 개발 Volume 118.59 GB 회수, 과거 개발 자료를 31.62 GB 압축본 하나로 통합, 전체 추출 후 188,728개 File 대조에서 불일치 0건, 로컬 전용 Commit 100개 보존, Git Worktree 33개 제거(Branch 유지).
- 제출 Archive 두 사본과 내부 RC 바이너리 · dSYM을 보존했고 Organizer Archive는 원래 위치에 있다. 이전 문서가 가리키는 저장소 밖 증거는 이제 로컬 통합 보관소에 있으며 원래 경로와의 대응은 그 색인에 기록했다.
- Mellow 1.0은 유지보수 · App Review 대기 상태다; App Review 승인과 공개 출시는 아직 이루어지지 않았다.

### App Store 공식 출시 마일스톤 (2026-12-25, 1.0 (2))

**2026-12-25 — Mellow 1.0 officially released on Christmas Day.**

| 마일스톤 | 상태 | 근거 |
| --- | --- | --- |
| App Store 제출 | 완료 | 2026-12-24 00:58 KST, 소유자 보고 |
| App Review 승인 | 완료(PASS) | 2026-12-25 약 07:54 KST Apple 승인 Email 수신, 소유자 확인 |
| 수동 출시 | 완료 | 2026-12-25 소유자가 직접 실행 |
| App Store Connect 배포 준비 | 완료(Ready for Distribution, 배포 준비됨) | 2026-12-25 약 08:39 KST, 소유자 확인 |

- 승인된 Version / Build는 1.0 / 2이고 첫 제출에서 승인되었다; 거절 0회, 재제출 0회, 심사 중 앱 수정 요청 0건, 제출부터 승인 Email까지 약 31시간.
- 공식 App Store URL: `https://apps.apple.com/app/id6851109478`
- 국가별 배포 설정: 175개 국가 및 지역 전체. 처음에는 배포 국가가 설정되지 않아 공개되지 않는다는 App Store Connect 경고가 있었고, 소유자가 가격 및 사용 가능 여부에서 설정한 뒤 출시를 마쳤다; 배포 설정 문제였으며 앱 결함이나 심사 거절이 아니다.
- 출시한 앱의 소스는 `74b9da5`로 제출 때와 같으며, 이후 main의 변경은 UI Test와 문서뿐이다; 재Build · 재Upload는 없었다.
- 제출 Archive 세 사본의 실행 파일 SHA-256과 dSYM UUID가 제출 기록과 같음을 2026-12-25에 다시 확인했다.

**공개 스토어 상태(2026-12-25 08:46 KST 기준)**

| 항목 | 상태 |
| --- | --- |
| 한국 · 일본 · 미국 제품 페이지 | 확인(비로그인 HTTP 조회에서 세 페이지 모두 200과 Mellow 제목, Apple 공개 Lookup에 Version 1.0 등록) |
| 한국 · 일본 · 미국 실제 다운로드 | 확인 대기 |
| App Store 검색 노출 | 확인 대기(소유자의 마지막 확인 때 아직 반영되지 않음; Apple 안내상 공개 반영에 최대 24시간) |
| 그 밖의 국가 · 지역 | 확인 대기 |

175개 국가 및 지역은 설정 값이며 모든 곳에서 다운로드된다는 확인이 아니다; 검색 반영 지연은 앱 결함으로 분류하지 않는다.

**Phase 9 상태 대조**

출시 마일스톤은 모두 완료되었지만 Phase 9는 `Completed`로 바꾸지 않는다; 이 문서와 ADR-060 / ADR-061에서 다음 요건의 충족 기록을 찾지 못했거나 열린 항목으로 남아 있다.

- iPhone 12 Export Peak Additional Storage 측정과 실제 저장 공간 부족 조건의 기기 확인(Exit Criteria, Physical Device Test).
- 자막 Acceptance R4 · R6의 실제 촬영본 검증과 합성 Stress 표본 S03 · S09 · S15(ADR-060, Pending / Open).
- 내부 RC 예외 E1–E4와 A26의 "공개 출시 전 재검토": 별도 재검토 기록이 없으며, 출시되었다는 사실을 재검토 완료나 기기 PASS로 바꾸지 않는다.
- FU-1과 접근성 크기 배치의 실기기 확인.
- Export Baseline Measurement Evidence를 3.14절 Evidence Contract와 대조한 기록.
- 위 항목을 포함한 Acceptance / Exit Criteria 전체 대조와 소유자의 Phase 종료 결정; Phase 6 · 7 · 8의 미종료 항목도 그대로다.

**남은 출시 후속 항목**

1. 한국 · 일본 · 미국에서 실제 다운로드 확인.
2. 검색 반영 뒤 App Store 검색 노출 확인.
3. 필요한 경우 그 밖의 국가별 제품 페이지와 배포 상태 확인.
4. 음악 권리 독립 증빙의 비공개 수집 · 보관.
5. 통합 보관소의 별도 저장 장치 Backup과 Checksum 검증.
6. 릴리스 Tag `appstore-1.0-2-74b9da5` 공개(선택, 별도 승인).

App Store Header와 검색 결과용 Creative Asset은 등록하지 않았다; 선택적인 향후 마케팅 항목이며 출시 차단이나 검증 실패가 아니다.

Mellow 1.0은 출시 후 유지보수 상태다; 이후 앱 변경 · Build · Upload는 계속 별도 소유자 승인이 필요하다.

## UI Accessibility Verification

Export Progress / Completion, Photos Save Failure, Save Retry, Share / Done, unsaved Discard Confirmation과 Storage Preflight Failure 상태 표현에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- Export 결과가 Export 시작 시 Snapshot과 동일한 Project State의 Full Vlog Preview와 의도적인 Composition 의미에서 일치한다.
- Successful Render는 Validation을 통과하고 Durable Export Operation / Result Identity와 연결된 Local Export Artifact를 만든다.
- Output Resolution이 정확하다.
- Portrait 1080 × 1920 또는 Landscape 1920 × 1080, 30 fps / SDR Output이며 HDR Export를 제공하지 않는다.
- 동일한 Snapshot State의 Full Vlog Preview와 Export가 Clip Order, effective Trim, Framing / Scale / Position, Transform, Project Orientation, Front Mirroring, Audio Inclusion과 SDR Interpretation을 같은 의미로 사용한다.
- Preview / Export Parity는 Pixel-for-pixel Identity를 요구하지 않지만 Export가 Preview와 다른 Editing Rule, Clip Ordering Source 또는 자동 Video / Audio Transition을 사용하지 않는다.
- Photos Save가 정상 동작한다.
- Photos Save Failure는 Successful Render를 실패로 바꾸지 않고 동일 Artifact의 Save Retry와 Share를 제공한다.
- Share Sheet가 정상 동작한다.
- Share Cancel은 Artifact와 Draft를 유지하고 Export Failure가 아니다.
- Photos Save에 성공하지 않은 Result는 explicit Discard 없이 Cleanup하지 않으며 Active Consumer가 있는 Artifact는 Physical Cleanup하지 않는다.
- Draft는 Export 이후에도 유지된다.
- 실패 시 이해 가능한 상태를 제공한다.
- 일반 Clip Mutation이 진행 중인 Export 결과를 소급 변경하지 않는다.
- Export Snapshot Media는 Operation 종료 또는 취소 후 실제 Reference Release까지 Physical Delete되지 않는다.
- Project Delete는 Export Cancellation을 요청하고 Late Commit을 차단하며 삭제된 Project를 되살리지 않는다.
- Project Delete는 Active Photos Save 또는 Share Consumer의 Artifact를 조기 삭제하지 않고 이미 Photos에 저장 완료된 External Photos Result를 삭제하지 않는다.
- Export 시작 전 Operation-aware Storage Preflight가 Immutable Snapshot Duration / State와 승인된 Profile의 Estimate 및 Safety Reserve를 적용하고 부족하면 Export를 시작하지 않는다.
- Runtime Disk Full을 성공으로 표시하거나 Partial Output을 정상 Export로 노출하지 않고 기존 Draft와 Source Media를 보호한다.
- Storage 부족 때문에 Export Quality / Audio를 자동으로 낮추거나 Project Duration / Clip Count 제한을 추가하지 않는다.
- 공간 확보 후 Export를 안전하게 재시도할 수 있으며 Local Storage Preflight는 Photos Save 성공을 보장하지 않는다.
- 0 Clip Project에서는 Export를 제공하지 않는다.
- Unresolved Unavailable Clip이 있는 Project에서는 Export를 Block하고 해당 Clip을 Silent Skip한 Output을 만들지 않는다.
- iPhone 12 Export Baseline Measurement Evidence가 재현 가능한 Scenario와 Environment를 식별하며 Phase 13 Profile Approval의 Input으로 보존된다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

Mellow의 핵심 End-to-End Flow가 처음으로 완성되어야 한다.

Snapshot 불변성, Source Media Lifetime, ADR-025 Result Artifact Lifecycle과 Project Delete 경합의 Integration Test 및 iPhone 12 검증이 완료되어야 한다.

ADR-024의 Export Estimate Formula와 Safety Reserve Gate가 구현 전에 승인되고 Preflight / Runtime Disk Full / Partial Output / Retry Integration Test 및 iPhone 12 Peak Additional Storage 측정이 완료되어야 한다.

Export Baseline Measurement는 `ROADMAP.md` 3.14절의 Evidence Contract에 따라 기록되어야 하지만 Final Performance Acceptance Threshold는 Phase 13 Gate에서 승인한다.

해당 화면의 Structural UX Gate가 구현 전에 승인되었고 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 10 — Draft Storage and Recovery Hardening

## Goal

여러 Draft와 Media File이 장기간 사용되어도 손상이나 유실 가능성을 최소화한다.

이 Phase는 Media Commit Lifecycle이나 Storage Policy를 처음 만드는 단계가 아니며 Phase 4의 Recording, Phase 6의 Import와 Phase 9의 Export에 이미 적용된 ADR-020 / ADR-021 / ADR-024 / ADR-025 계약을 반복 Low-storage, Disk Full, Cleanup과 Relaunch 조건에서 강화한다.

## Included

- Project Storage Layout 검증
- Recovery Classification과 Confirmed Orphan Reconciliation 강화
- Missing / Corrupt File과 Unavailable Clip 처리
- App Relaunch Recovery
- Pending Deletion Recovery
- Temporary File Cleanup
- Storage Usage 기본 계산
- Large Draft 안정성
- Forced Termination과 Repeated Relaunch
- Duplicate Recovery Prevention
- Cleanup Idempotency
- Multiple Draft Isolation
- Deferred Physical Deletion Reconciliation
- Project Logical Deletion과 Cleanup Retry
- Stale Async Result Discard
- Repeated Low-storage Launch Hardening
- Runtime Disk Full / Retry Hardening
- Storage Change Between Preflight and Write
- Safe Disposable / Confirmed Orphan Cleanup under Storage Pressure
- Export Result Artifact Recovery Hardening
- Unresolved Export Result Preservation
- Multiple Export Operation Isolation
- Replacement Crash / Failure Recovery
- Project-level Metadata Corruption Isolation
- Representative Thumbnail Cache and Late-result Hardening

## Explicitly Excluded

- iCloud Sync
- Backup Server
- Account
- Cross-device Sync

## Decision Gate Before Implementation

Project-level Metadata Recovery Algorithm과 Exact Corrupted-project Failure State Presentation / Copy를 사용자 승인으로 해결한다.

이 Gate는 ADR-026의 Project-level Corruption Isolation, 다른 Draft 보호, 자동 Project Delete 금지와 Database 전체 Reset 비기본 정책을 다시 Open으로 만들지 않는다.

## Implementation Tasks

1. Phase 4 / 6의 Reconciliation을 기반으로 App Launch 시 Project Metadata, Media File과 Durable Operation State의 Consistency 검증을 강화한다.
2. Missing Media를 안전하게 표시한다.
3. 하나의 손상된 Clip이 Project 전체 Crash로 이어지지 않게 한다.
4. Metadata가 없는 Media의 Recovery Candidate 여부를 먼저 확인하고 Confirmed Orphan과 Discardable Temporary Artifact만 정리하는 기존 계약을 검증한다.
5. Phase 5의 Pending Deletion Reconciliation을 강화하여 Process Termination 후 Undo Opportunity를 복원하지 않고 Logical Deletion을 확정한다.
6. App 강제 종료 후 Draft를 재검증한다.
7. Export Temporary File Cleanup을 확인한다.
8. 여러 Draft의 Storage Usage를 계산할 수 있는 기반을 만든다.
9. Project Delete 이후 Active Usage와 Recovery 필요가 해제되면 남은 Project-owned Media를 안전하게 정리하며 실패한 Cleanup을 재시도할 수 있는지 검증한다.
10. 주요 Media Commit 실패 경계에서 Forced Termination과 Repeated Relaunch를 수행하여 Staging / Materialized Media Recovery를 반복 검증한다.
11. 동일 Operation / Clip Identity의 반복 Recovery가 Duplicate Clip 또는 동일 Media의 중복 등록을 만들지 않는지 확인한다.
12. Cleanup 실패와 재시도 및 이미 정리된 Artifact를 검증하여 정상 Committed Media와 Recovery Candidate가 삭제되지 않게 한다.
13. 한 Draft의 Missing / Corrupt Media 또는 실패한 Operation이 다른 Draft의 정상 Media와 Metadata를 손상시키지 않는지 검증한다.
14. Project Logical Deletion의 영속화, Metadata 정리와 Physical Cleanup 사이에서 강제 종료하고 반복 Relaunch하여 Project Resurrection과 중복 Deletion State가 없는지 확인한다.
15. Deferred Physical Deletion을 Reconciliation하며 Active Usage / Recovery / Undo 조건을 다시 확인하고 이미 정리된 Artifact를 안전하게 처리한다.
16. Recording / Import / Preview / Export / Thumbnail의 Stale Async Result를 적용하지 않고 삭제된 Project나 Clip을 되살리지 않는지 검증한다.
17. 반복 Low-storage 상태로 App을 실행해도 기존 Draft와 Committed Media를 자동 삭제하거나 앱 전체를 Fatal State로 고정하지 않는지 검증한다.
18. Preflight 이후 실제 Write 전에 다른 Process나 System이 Storage를 소비하는 조건과 반복 Runtime Disk Full / 공간 확보 / Retry를 검증한다.
19. Failed Cleanup과 Stale Disposable Artifact를 반복 Reconciliation하여 안전하게 분류된 Disposable Artifact와 Confirmed Orphan만 정리하고 Recovery Candidate, Undo Candidate, Active Media와 다른 Reference를 보호한다.
20. Storage Pressure에서도 Recovery Classification과 Active Usage / Undo / Reference 확인을 생략하지 않고 Multiple Draft Isolation을 유지한다.
21. 반복 Cleanup이 Idempotent하며 이미 정리된 Artifact나 실패한 이전 Operation 때문에 정상 Draft가 손상되지 않는지 확인한다.
22. Phase 4 / 6 / 9의 Operation-aware Preflight와 Runtime Disk Full 계약이 Hardening 과정에서 하나의 고정 Global Threshold나 User Media 자동 삭제 정책으로 대체되지 않게 한다.
23. Export Rendering 중 Crash, Rendering 완료 후 Result State Persistence 전 Crash, Photos Save Failure 후 Crash과 Photos Save Success 후 Cleanup 전 Crash에서 ADR-025 Export Result Artifact를 Reconciliation한다.
24. Valid Unresolved Local Export Artifact를 metadata 부재만으로 Orphan으로 삭제하지 않고 Durable Export Operation / Result Identity로 분류하며 반복 Relaunch가 Duplicate Export Result 또는 automatic duplicate Photos Save를 만들지 않게 한다.
25. Successful Local Export Artifact Cleanup이 Active Consumer, Retry와 Recovery Requirement를 확인하고 Idempotent하게 재시도되는지 검증한다.
26. Multiple Draft와 Multiple Export Operation에서 한 Result Artifact의 Recovery, Cleanup 또는 Project Delete가 다른 Result Artifact나 External Photos Result에 영향을 주지 않게 한다.
27. Relaunch에서 Missing, Corrupt 또는 Unreadable Committed Media를 기존 Timeline Position의 Unavailable Clip으로 유지하고 Project, Healthy Clip과 다른 Draft를 보호한다.
28. Metadata 없는 Media를 자동 User-visible Clip으로 노출하지 않고 ADR-020 Recovery Candidate와 True Missing / Corrupt Media를 구분한다.
29. All-unavailable Project가 자동 삭제되지 않고 새 Direct Recording, Photos Import, Replace와 Delete를 허용하며 Full Preview와 Export는 Block되는지 검증한다.
30. Replacement 중 Crash, Storage Failure, Cancellation 또는 Interruption이 기존 Unavailable Placeholder, Healthy Clip과 Project를 손상시키지 않는지 검증한다.
31. Project Metadata Read, Decode 또는 Persistence Failure가 Home / Recent 전체 Load, 다른 Draft 또는 다른 Project Media Cleanup에 전파되지 않게 한다.
32. Thumbnail Cache Missing, Corruption, Generation Failure, Cache Cleanup과 Repeated Regeneration이 Project / Clip Media, Recent 전체 Load 또는 다른 Draft에 destructive Failure로 전파되지 않는지 검증한다.
33. Relaunch 또는 Reconciliation 뒤 current logical Clip Order와 Clip Availability를 기준으로 Representative Source를 다시 평가하고 0 Clip 또는 All-unavailable Project에는 unrelated Media가 아닌 Placeholder를 사용하게 한다.
34. Thumbnail Generation 중 Project Delete, Clip Delete, Replace, Representative Source Change, Media Identity Change 또는 applicable Edit State Change가 발생하면 late Result를 폐기하고 deleted Project / Clip Resurrection이나 old Representative overwrite를 막는다.
35. Thumbnail Failure 또는 Cache Cleanup을 Project Media Cleanup의 근거로 사용하지 않고 Thumbnail Cache와 Committed Project Media의 Lifecycle을 분리한다.

## Tests

- Missing Media
- Corrupt Media
- Metadata 없는 Valid Staging / Materialized Media의 Recovery Classification
- Confirmed Orphan과 Known Disposable Artifact의 안전한 Cleanup
- Interrupted Save
- 각 Commit Boundary에서 Forced Termination 후 Repeated Relaunch
- Metadata Save 직전 / 직후 Recovery와 Duplicate Commit 방지
- Normalization 실패 후 Valid Source 보존
- Cleanup Failure / Retry와 Cleanup Idempotency
- Pending Deletion Relaunch
- Multiple Draft Recovery
- Multiple Draft Isolation
- Deleted / Nonexistent Project Late Result의 Project 재생성 및 Commit 차단
- Project Delete Cleanup
- Pending Deletion 중 Process Termination 후 Undo / Clip 비복원
- Logical Project Deletion 이후 Metadata / Media 정리 경계별 Forced Termination
- Deferred Physical Delete의 Repeated Relaunch Reconciliation
- Project Cleanup Failure / Retry와 이미 삭제된 Target의 반복 처리
- Stale Async Result Discard와 다른 Draft Isolation
- Repeated Low-storage Launch와 기존 Draft / Committed Media 보존
- Storage Change Between Preflight and Write 및 반복 Runtime Disk Full / Space Recovery / Retry
- Failed Cleanup과 Stale Disposable Artifact의 Idempotent Reconciliation
- Recovery Candidate / Undo Candidate / Active Media / Referenced Media 보호
- Confirmed Orphan만 안전 조건 충족 후 정리
- Storage Pressure에서 Multiple Draft Isolation과 User Draft 자동 삭제 금지
- Export Rendering 중 Crash
- Render 완료 후 Result State Persistence 전 Crash
- Photos Save Failure 후 Crash
- Photos Save Success 후 Local Artifact Cleanup 전 Crash
- Repeated Relaunch에서 Unresolved Valid Artifact 보존과 Duplicate Export Result / automatic duplicate Photos Save 방지
- Active Consumer, Retry와 Recovery Requirement를 고려한 Export Artifact Cleanup Idempotency
- Multiple Draft / Multiple Export Operation Result Artifact Isolation
- Missing / Corrupt / Unreadable Media의 Unavailable Clip 유지와 Original Timeline Position
- All-unavailable Project의 Draft 보존, Full Preview / Export Block과 새 Direct Recording / Photos Import
- Replacement Crash, Storage Failure, Cancellation과 Placeholder Preservation
- True Missing / Corrupt Media와 Metadata 없는 Recovery Candidate의 분리
- Project-level Metadata Corruption Isolation과 다른 Draft 보호
- Missing Thumbnail Cache
- Corrupt Thumbnail Cache
- Relaunch during Thumbnail Generation
- Stale Late Thumbnail Result
- Deleted Project Late Thumbnail Result
- Replaced Clip Late Thumbnail Result
- Repeated Thumbnail Regeneration
- Representative Source Re-evaluation과 Multiple Draft Isolation
- Thumbnail Failure가 Project Media Cleanup을 유발하지 않는지 확인

## Physical Device Test

- App 강제 종료
- Device Restart 후 Draft 복구
- 여러 Draft 생성
- 대용량 Draft
- Photos 원본 삭제 이후 Imported Clip 확인
- Recording / Import 저장 경계별 강제 종료와 반복 Relaunch 후 Clip 중복 및 정상 Media 유실 여부
- Editor Session History 중 강제 종료와 Project Delete Cleanup 실패 후 반복 Relaunch
- 반복 Low-storage Launch와 기존 Draft / Committed Media 보존
- Preflight 이후 Storage 변화 및 Runtime Disk Full 반복 후 공간 확보와 Retry
- Failed Cleanup / Stale Disposable / Confirmed Orphan Reconciliation과 Multiple Draft Isolation
- Render, Result State Persistence, Photos Save Failure와 Photos Save Success 후 Cleanup 경계에서 Forced Termination과 Repeated Relaunch
- Multiple Export Operation과 Project Delete가 Active Save / Share Artifact에 미치는 영향
- Missing / Corrupt Media와 All-unavailable Project의 Relaunch 후 Unavailable 상태, Replace / Delete 및 Healthy Clip 보호
- Replacement 중 강제 종료, Storage Failure, Cancellation과 Placeholder Preservation
- Project-level Metadata Corruption이 Home / Recent와 다른 Draft에 미치는 격리 결과
- Thumbnail Cache Missing / Corruption, Repeated Regeneration과 Project Delete / Replace / Reorder 중 Late Thumbnail Result

## Acceptance Criteria

- 정상 저장된 Draft가 App Relaunch로 유실되지 않는다.
- 하나의 손상 File로 전체 앱이 실패하지 않는다.
- Project Delete 후 Active Usage와 Recovery 필요가 남아 있는 Media를 보존하고 모든 Physical Delete 안전 조건을 충족하면 Cleanup / Retry로 삭제 대상 Project-owned Media를 정리할 수 있다.
- Temporary File이 무한히 누적되지 않는다.
- 반복 Recovery가 동일 Clip 또는 동일 Media를 중복 등록하지 않는다.
- Metadata가 없는 Valid Media는 Recovery 판정 전에 Orphan으로 삭제되지 않는다.
- Confirmed Disposable Artifact의 반복 Cleanup과 실패 후 재시도가 정상 Committed Media의 유효성을 변경하지 않는다.
- 한 Draft의 실패 또는 손상이 다른 Draft의 정상 상태에 영향을 주지 않는다.
- Process Termination 후 Pending Deletion을 처리해도 Undo Opportunity와 삭제된 Clip이 다시 표시되지 않는다.
- Cleanup 실패 또는 Late Result가 Logical Deleted Project를 다시 생성하지 않는다.
- Deletion / Cleanup을 반복해도 중복 상태나 이미 삭제된 Artifact의 오류가 반복되지 않는다.
- 반복 Low-storage Launch와 Runtime Disk Full / Retry에서도 기존 Draft, Committed Media와 Recovery Candidate가 보존된다.
- Storage Pressure 때문에 User Draft를 자동 삭제하거나 Recovery / Undo / Active Usage / Reference 확인을 생략하지 않는다.
- Failed Cleanup, Stale Disposable Artifact와 Confirmed Orphan Reconciliation이 Idempotent하고 다른 Draft에 영향을 주지 않는다.
- Preflight 이후 실제 Write 전 Storage가 변해도 Partial Result를 성공으로 Commit하지 않는다.
- Valid Unresolved Local Export Artifact는 Result Metadata 부재만으로 Orphan으로 삭제되지 않으며 Repeated Relaunch가 Duplicate Export Result 또는 automatic duplicate Photos Save를 만들지 않는다.
- Photos Save Success 이전과 이후의 Result Artifact Cleanup은 Active Consumer, Retry와 Recovery Requirement를 따르고 Idempotent하다.
- 한 Project의 Export Result Recovery, Cleanup 또는 Project Delete가 다른 Project Result나 External Photos Result에 영향을 주지 않는다.
- Missing, Corrupt 또는 Unreadable Media는 기존 Timeline Position의 Unavailable Clip으로 유지되고 자동 Delete, 자동 대체 또는 Silent Skip이 발생하지 않는다.
- All-unavailable Project는 Draft로 유지하고 새 Direct Recording, Photos Import, Replace와 Delete를 허용하며 Full Preview와 Export는 Block한다.
- Replacement Crash 또는 Failure는 기존 Placeholder, Healthy Clip과 Project를 보존한다.
- Metadata 없는 Media는 ADR-020 Recovery Candidate 판정 전에 User-visible Clip으로 노출하지 않는다.
- Project-level Metadata Corruption은 Home / Recent 전체 Load, 다른 Draft와 다른 Project Media에 영향을 주지 않는다.
- Thumbnail Cache Missing, Corruption, Generation Failure 또는 Cache Cleanup은 Project / Clip Media Corruption, Project Delete, Recent 전체 Load Failure나 다른 Draft Cleanup을 의미하지 않는다.
- Relaunch / Reconciliation과 mutation 뒤 Representative Source는 current logical Clip Order의 첫 번째 Healthy / Usable Clip으로 다시 평가되며 usable Source가 없으면 Placeholder를 사용한다.
- Stale Thumbnail Result는 deleted Project / Clip을 되살리거나 old Representative를 current Representative 위에 덮어쓰지 않는다.

## Exit Criteria

Draft Persistence가 실제 장기 사용을 견딜 수 있는 수준이어야 한다.

Phase 4 / 6의 Media Commit 계약을 유지하면서 Forced Termination, Repeated Relaunch, Recovery Classification, Unavailable Clip과 Project-level Failure Isolation, Duplicate Prevention, Cleanup Idempotency와 Multiple Draft Isolation 검증이 통과해야 한다.

Phase 5 / 8 / 9의 Logical Deletion과 Active Media Lifetime 계약을 반복 Deletion / Relaunch / Cleanup Retry 조건에서 검증해야 한다.

Phase 4 / 6 / 9의 ADR-024 Storage 계약과 ADR-025 Export Result Artifact Lifecycle을 반복 Low-storage Launch, Storage Change Between Preflight and Write, Runtime Disk Full / Retry, Failed Cleanup, Forced Termination, Repeated Relaunch과 Multiple Draft / Export Operation Isolation 조건에서 검증해야 한다.

---

# Phase 11 — Permissions, Errors, and Interruptions

## Goal

정상 Flow 밖의 실제 iPhone 상황에서 Mellow가 안전하고 이해 가능하게 동작하도록 한다.

이 Phase는 ADR-023의 Camera / Microphone Permission, Rear Zoom, Front Mirroring, Orientation과 Interruption 기본 정책이나 ADR-025의 Photos Save Failure Result Semantics를 처음 결정하지 않으며 기존 동작을 실제 실패·복구 조건에서 강화한다.

## Included

- Camera Permission
- Microphone Permission
- Photos Save Permission
- Permission Denied UX
- Settings Deep Link
- Camera Interruption
- Recording Failure
- Import Failure
- Export Failure
- Storage Error
- Typed Error Mapping
- User-facing Copy
- Permission Change Recovery
- Camera Resource Unavailable
- Session / App Lifecycle Recovery
- Relevant Rear Zoom State Recovery
- Photos Permission / Status Change during Save
- Photos Save Error
- Observable Share Handoff Failure
- App Lifecycle Interruption during Export Result Workflow

## Explicitly Excluded

- 서버 오류
- Account 오류
- Cloud 오류

## Decision Gate Before Implementation

Recording Interruption에서 Validation을 통과한 Partial Clip을 Commit할지 폐기할지와 Minimum Valid Clip Duration은 Phase 11 구현 전에 사용자 승인을 받아야 한다.

두 결정은 Partial Media의 Validation 결과를 사용자 Project에 Committed Clip으로 연결할 수 있는지 함께 규정하므로 하나의 Gate에서 관계를 명확히 하되 이 Roadmap에서 결과나 Duration 값을 미리 확정하지 않는다.

Error / Interruption Haptic은 별도 Pending이며 이 Gate에서 Successful Manual Stop / Auto-stop의 기존 H04 Completion Haptic 정책을 변경하지 않는다.

## Implementation Tasks

1. `PermissionService`를 완성한다.
2. Permission은 사용 시점에 Contextual하게 요청한다.
3. Denied 상태에서 기능별 안내 UI를 구현한다.
4. 필요한 경우 Settings 이동 Action을 제공한다.
5. Low-level Error를 Typed Application Error로 Mapping한다.
6. Recording Interruption을 사용자에게 설명한다.
7. Import 실패 후 Retry 가능 상태를 제공한다.
8. Export 실패 후 Retry 가능 상태를 제공한다.
9. Storage 부족 시 명확한 메시지를 제공한다.
10. Technical Error String을 사용자에게 직접 노출하지 않는다.
11. 기존 Permission / Error 안내와 Settings / Retry Controls에 3.11절과 `DESIGN.md` 33절의 기존 Accessibility 기준을 처음부터 적용한다.
12. Camera / Microphone의 Denied, Restricted와 실행 중 Authorization Change에서 Direct Recording을 안전하게 차단하고 Capture Pipeline이 부분적으로 시작되거나 무음 Recording으로 전환되지 않게 한다.
13. Camera / Microphone Permission 문제와 무관하게 Photos Import가 접근 가능한지 검증한다.
14. Camera Resource Unavailable, Session Interruption, App Background / Foreground 전환에서 Active Capture를 안전하게 종료 또는 복구하고 Late Result에 ADR-020 / ADR-021을 적용한다.
15. Interruption 결과를 Successful Manual / Auto-stop으로 표시하거나 Completion Haptic을 자동 발생시키지 않고 승인된 Partial Clip / Minimum Duration Gate 결과를 적용한다.
16. Capture / Session Recovery 이후 Rear Zoom State를 복구해야 하는 경우 승인 Range를 유지하고 Device의 이론적 Maximum을 Product Maximum으로 사용하지 않는다.
17. Permission 변경 또는 Session Recovery 후 새 Recording 전에 Camera / Microphone Readiness, Project Validity와 Orientation Eligibility를 다시 검사한다.
18. Photos Permission 또는 Status Change와 Photos Save Error를 Typed Error로 Mapping하되 ADR-025의 Successful Render, Local Artifact 유지, Save Retry와 Share 가능 상태를 변경하지 않는다.
19. 관찰 가능한 Share Handoff Failure와 App Lifecycle Interruption 중 Result Workflow를 처리하되 External App Final Delivery를 보장하거나 Share Cancel을 Export Failure로 표시하지 않는다.
20. Result Workflow의 Permission / Error / Retry Controls가 Local Export Artifact Active Consumer와 Cleanup Safety를 위반하지 않는지 검증한다.

## Tests

- 모든 Permission State
- Error Mapping
- Retry Flow
- Storage Error State
- Camera / Microphone Denied / Restricted / Authorization Change
- Permission 실패에서 Direct Recording 미시작, 무음 Fallback 없음과 Photos Import 독립성
- Resource Unavailable / Session Interruption / App Lifecycle Recovery
- Interruption과 Successful Completion / Completion Haptic 분리
- 승인된 Partial Clip / Minimum Duration Policy 적용
- Session Recovery 이후 Rear Zoom Range / State 및 다음 Recording Readiness 재검증
- Photos Permission / Status Change와 Photos Save Error가 Successful Render와 Photos Save Failure를 혼동하지 않는지 확인
- Observable Share Handoff Failure와 Result Workflow App Lifecycle Interruption
- Result Workflow Error / Retry Control 중 Active Consumer와 Artifact Cleanup Safety

## Physical Device Test

- Camera Deny
- Microphone Deny
- Photos Save Deny
- Permission Re-enable
- 전화 또는 유사 System Interruption 가능한 범위
- App Background Recording Interruption
- Camera Resource Unavailable과 Session Recovery 가능한 범위
- Camera / Microphone Permission Denied 상태에서도 Photos Import 접근 가능
- Permission 재활성화 후 Orientation Gate를 포함한 Recording Readiness 재검증
- Rear Zoom 사용 중 Capture / Session Interruption과 Recovery 후 승인 Range 유지 여부
- Photos Save Permission / Status Change, Photos Save Failure 후 Save Retry와 Share
- Result Workflow 중 App Background / Foreground 전환과 가능한 Share Handoff Failure

## UI Accessibility Verification

기존 Permission / Error 안내와 Settings / Retry Controls에서 3.11절의 Touch Target, VoiceOver Label / 식별, Dynamic Type, Color 이외 상태 표현과 Contrast를 검증하고 해당 Motion의 Reduce Motion 대응을 검토·검증한다.

현재 Phase에서 지원하는 Orientation을 기준으로 기존 Safe Area 요구사항을 확인하고 적용 범위와 실제 검증 결과를 기록하며 기존 iPhone 12 Device Gate를 유지한다.

## Acceptance Criteria

- Permission Denied가 Crash 또는 빈 화면으로 이어지지 않는다.
- 사용자가 다음 행동을 이해할 수 있다.
- Recording Failure가 기존 정상 Clip을 손상시키지 않는다.
- Error 메시지에 내부 Framework 용어가 노출되지 않는다.
- Camera 또는 Microphone Permission이 없으면 Direct Recording이나 무음 Fallback이 시작되지 않고 Photos Import는 계속 접근할 수 있다.
- Permission Change, Resource Unavailable, Session / App Lifecycle Interruption 이후 현재 Operation과 기존 Draft가 손상되지 않으며 다음 Recording 전에 Readiness를 다시 검사한다.
- Interruption은 Successful Manual / Auto-stop이나 Completion Haptic으로 표시되지 않고 결과 Media가 ADR-020 / ADR-021 및 승인된 Partial Clip Gate를 따른다.
- Capture / Session Recovery에서 Rear Zoom은 승인된 Product Range를 벗어나지 않는다.
- Photos Save Error와 Permission / Status Change는 ADR-025의 Render Success를 실패로 바꾸지 않고 Valid Local Export Artifact, Save Retry와 Share 가능 상태를 유지한다.
- 관찰 가능한 Share Handoff Failure 또는 Result Workflow App Lifecycle Interruption이 Active Artifact를 조기 Cleanup하거나 External Result를 삭제하지 않는다.

- 해당 UI의 기존 Accessibility 기준 적용과 위 검증이 완료되며 미해결 사항을 Phase 12의 최초 구현 작업으로 미루지 않는다.

## Exit Criteria

주요 Failure Path가 정의되고 테스트되어야 한다.

ADR-023의 Permission / Interruption / Session Recovery 계약, ADR-025의 Photos Save / Share Error Semantics와 승인된 Partial Clip / Minimum Duration Gate 결과가 실제 iPhone 12에서 검증되어야 한다.

해당 화면의 기존 Accessibility 검증 결과와 필요한 iPhone 12 확인이 완료되어야 한다.

---

# Phase 12 — UI Polish, Accessibility, and Haptics

## Goal

기능적으로 완성된 MVP를 Mellow의 브랜드와 디자인 원칙에 맞는 제품 수준의 사용자 경험으로 정리한다.

이 Phase의 역할은 이미 승인·구현된 구조의 Visual Polish, 화면 간 일관성, Interaction Quality와 Accessibility Regression / Hardening이다.

Home Primary Layout, Camera Control Structure, Recording Core Interaction, Clip Management, Trim / Framing Interaction, Preview Core Controls와 Export Completion Structure는 각각의 Owning Phase 구현 전에 결정되어 있어야 한다.

Phase 12에서 이러한 구조를 처음 선택하거나 대규모 Structural Redesign을 수행하지 않으며 필요성이 확인되면 일반 Polish로 처리하지 않고 기존 Exception and Replanning Protocol에 따라 보고하고 사용자 승인을 받는다.

## Included

- Brand Color Token Refinement
- Non-structural Typography Refinement
- Non-blocking Corner Radius Tuning
- Spacing Refinement
- Home Polish
- Recent Visual Polish
- Camera Overlay Polish
- Progress Ring Polish
- 승인된 Completion Haptic의 Subtlety / Consistency Tuning
- Subtle Motion / Animation Refinement
- 기존 Empty / Loading State의 Visual Polish
- Cross-screen / Component Consistency
- Orientation-specific Visual Polish
- Final Interaction Quality Pass
- VoiceOver Regression / Hardening
- Dynamic Type Regression / Hardening
- Contrast Consistency Verification
- Reduce Motion Regression / Hardening

## Explicitly Excluded

- 새 기능 추가
- 새로운 편집 기능
- 필터
- 음악
- 자막
- Transition
- Core UX Structure의 최초 결정 또는 승인 없는 Structural Redesign

## Decision Gate Before Implementation

이전 UI Phase의 Structural UX Gate와 해당 화면의 기존 Accessibility 적용·검증이 완료되었는지 확인한다.

다음 항목은 승인된 구조를 유지하는 비구조적 Refinement 범위에서 조정하며 Layout / Interaction 구조나 Accessibility 기준에 영향을 주면 일반 Polish로 확정하지 않는다.

- Home / Recent / Camera / Trim / Preview / Export의 Spacing와 Visual Balance
- 승인된 Trim Interaction 안에서의 Handle 등 세부 Visual Tuning
- 승인된 Completion Haptic의 Subtlety / Consistency Tuning
- 최종 Color Palette
- Non-structural Typography Tuning
- Non-blocking Corner Radius Tuning
- Subtle Motion / Animation Polish

Recording Haptic 사용 여부와 Completion 의미는 Phase 4 이전에 승인된 정책을 따르며 Phase 12에서는 Subtlety, Consistency, Perceived Quality와 Accessibility Regression만 다듬는다.

Start Haptic 추가 등 승인된 의미 변경은 일반 Polish가 아니라 Exception and Replanning Protocol에 따른 사용자 승인 대상이며 Error / Interruption Haptic은 별도 Pending으로 유지한다.

Recent List / Grid, New Vlog Placement, Camera Control Placement, Trim / Framing 구조, Preview Controls와 Export Completion 구조는 이 Phase의 최초 결정 Gate가 아니다.

## Implementation Tasks

1. 승인된 구조를 유지하는 범위에서 Design Tokens를 다듬는다.
2. Brand Screen과 Content Screen의 색상 사용을 구분한다.
3. Home과 Recent를 다듬는다.
4. Orientation Selection을 다듬는다.
5. Camera Overlay를 최소화한다.
6. Recording Progress와 승인된 Completion Haptic의 Subtlety / Consistency / Perceived Quality를 실제 Device에서 다듬고 Haptic에 의존하지 않는 기존 Visual Feedback의 Accessibility Regression을 확인한다.
7. ADR-026으로 확정된 Empty Project와 Unavailable Clip 동작을 유지한 채 이미 정의된 Loading State와 Empty State의 Visual만 다듬으며 Exact Unavailable UI나 Replace UI 구조를 새로 선택하지 않는다.
8. Motion을 Reduce Motion 환경에서 검증한다.
9. 각 UI Phase에서 이미 적용한 VoiceOver Label과 Control 식별을 전체 화면에서 회귀 검증한다.
10. 이미 적용한 Touch Target과 Contrast 및 Color 이외 상태 표현의 화면 간 일관성을 점검한다.
11. 각 UI Phase에서 적용한 Dynamic Type을 핵심 Flow와 Edge Case에서 종합 검증한다.
12. Portrait / Landscape Safe Area와 Orientation별 Visual 일관성을 회귀 검증한다.
13. Component Consistency와 최종 Interaction Quality를 확인하고 구조 변경이 필요하면 Replanning 대상으로 보고한다.

## Physical Device Test

iPhone 12에서 모든 핵심 화면을 Portrait 및 Landscape Project 기준으로 확인한다.

이미 적용된 VoiceOver / Dynamic Type / Touch Target / Contrast와 Reduce Motion 대응을 종합 검증하고 화면 간 Regression과 Edge Case 결과를 기록한다.

## Acceptance Criteria

- UI가 Mellow의 Calm / Warm / Minimal 방향과 일치한다.
- Camera 화면은 영상보다 강하게 보이지 않는다.
- 주요 기능을 VoiceOver로 식별할 수 있다.
- Dynamic Type에서 핵심 Flow를 사용할 수 있다.
- Haptic이 과도하지 않다.
- Start Haptic 없음과 Successful Manual Stop / selected-maximum Auto-stop의 동일한 Completion 의미가 유지되며 Haptic 사용 여부를 처음 결정하지 않는다.
- 새 기능이 추가되지 않는다.
- Accessibility가 각 UI Phase부터 적용되었으며 이 Phase의 종합 Regression / Hardening 결과가 확인된다.
- Core UX Structure를 처음 선택하거나 일반 Polish로 재설계하지 않는다.

## Exit Criteria

기능 완성도를 해치지 않으면서 UI 품질이 제품 수준에 도달해야 한다.

기존 화면 구조를 유지하면서 Cross-screen Consistency와 Accessibility Regression / Hardening 검증이 완료되어야 하며 구조 변경이 필요한 경우 Replanning 승인 전에는 진행하지 않는다.

---

# Phase 13 — Performance and iPhone 12 Hardening

## Goal

iPhone 12를 실제 성능 기준 기기로 사용하여 Camera, Import, Preview, Export, Draft가 안정적으로 동작하도록 검증하고 Approved Performance Acceptance Profile에 따라 Formal PASS / FAIL을 판정한다.

## Included

- Memory Profiling
- CPU Profiling
- Export Timing
- Preview Startup
- Thumbnail Cost
- Camera Session Stability
- Storage Stress
- Large Project Stress
- Thermal Observation
- Main Thread Hitches
- Performance Acceptance Profile Approval
- Official Performance Evidence Collection
- Hard Fail Investigation과 Controlled Replanning

## Explicitly Excluded

- 최신 Pro 전용 최적화
- Benchmark 목적의 과도한 저수준 최적화
- 기능 변경

## Decision Gate Before Formal Performance Acceptance

### Performance Acceptance Profile Approved

Formal Performance PASS / FAIL을 시작하기 전에 `ROADMAP.md` 3.14절의 Performance Acceptance Profile을 사용자 승인으로 완료한다.

Profile은 Official Scenario Set, Representative Project Shapes, Scenario별 Relevant Metrics, 필요한 Numeric Threshold, Non-numeric Acceptance Rule, Repetition Policy, Cold / Warm Policy, Evidence Method, PASS / FAIL Rule과 Release-blocking Scenario를 포함해야 한다.

Baseline Measurement Evidence가 부족하거나 필요한 Threshold 또는 Rule이 승인되지 않았다면 Evidence Collection과 Bottleneck Investigation은 수행할 수 있지만 Formal PASS / FAIL Comparison과 Phase 13 완료 판정을 시작하지 않는다.

Codex는 Gate를 통과시키기 위해 Threshold, Repetition Count, Project Shape 또는 PASS Rule을 임의로 결정하지 않는다.

## Baseline Scenario Shapes

각 Shape는 Profile Approval 전 Baseline Measurement에서 실제 Clip Count, Duration, Source Mix와 Edit State를 Evidence에 기록하며 Formal Acceptance에서는 Approved Profile을 사용한다.

### Small Project

- One Clip 또는 Small Multi-clip Project
- Current Media Profile과 Edit State를 Evidence에 기록

### Representative Project

- 실제 MVP 사용자 Flow를 대표하는 Multi-clip Project
- Current Clip Count, Duration, Source Mix와 Edit State를 Evidence에 기록

### Large Project

- Baseline Measurement에서 Resource / Stability Risk를 관찰할 Larger MVP Project
- Exact Clip Count와 Duration은 Approved Profile에서 결정

### Mixed Import Project

- Recorded Clip
- 1080p Import
- 4K Import
- 4K SDR Import
- 4K HDR / Dolby Vision Import
- Portrait Source(Aspect Mismatch 포함; ADR-043 Revision 1: Landscape / Square Source는 Import 대상이 아님)

## Implementation Tasks

1. Phase 4 Recording, Phase 6 Import / Normalization, Phase 8 Preview와 Phase 9 Export Baseline Measurement Evidence를 검토하고 Missing Scenario, Environment 또는 Measurement Boundary를 식별한다.
2. Performance Acceptance Profile의 Scenario, Project Shape, Metric, Measurement Method, Repetition, Cold / Warm Policy, PASS / FAIL Rule과 Release-blocking Scope를 사용자 승인으로 확정한다.
3. Approved Profile의 Measurement Method가 iPhone 12에서 재현 가능하고 OSLog 또는 Signpost, Instruments, Xcode Device Metrics, Application Instrumentation, AVFoundation Observable Timing 또는 Storage Observation으로 필요한 Evidence를 수집할 수 있는지 검증한다.
4. Rear / Front Recording, 최대 5초 Completion, Active Rear Zoom, Repeated Capture, Commit / Thumbnail / Draft Persistence의 Capture Stability, Completion Reliability, Post-record Commit Observation, Memory와 Thermal Behavior를 Official Scenario로 실행한다.
5. 1080p SDR, 4K SDR, HDR / Dolby Vision, Portrait Aspect Mismatch의 5초 이하 전체 Portrait Source Import / Normalization의 Elapsed Observation, Memory, Peak Additional Storage, Thermal, Success / Failure와 applicable Cancellation Responsiveness를 Official Scenario로 실행한다.
6. Individual Clip과 Full Vlog Preview의 Composition Preparation, First Usable Playback, applicable Seek / Playback Responsiveness, Playback Stability, Memory, Thermal과 Repeated Open / Close를 Official Scenario로 실행한다.
7. Short, Representative, Larger Project의 Export Elapsed Observation, Throughput 또는 Duration Relationship, Peak Memory, Peak Storage, Thermal, Output Validation, Preview / Export Parity와 Repeated Export Stability를 Official Scenario로 실행한다.
8. Instruments로 Main Thread Hitch와 Memory Behavior를 확인하고 Large Project에서 모든 Asset을 동시에 Load하지 않으며 Thumbnail Generation이 UI를 Block하지 않는지 검증한다.
9. Repeated Camera Open / Close, Front / Rear Switching, Preview, Import, Export와 Operation-owned Temporary Artifact Cleanup을 검증하고 Repeated Run의 Anomaly와 Exclusion Reason을 Evidence에 기록한다.
10. Test Start Thermal State, Meaningful Thermal Transition, Memory-pressure Event, Storage Context와 Operation Failure의 관계를 Evidence에 기록하고 반복적인 Thermal / Resource Failure 또는 Runaway Growth를 조사한다.
11. Approved Profile의 Threshold 또는 Non-numeric Acceptance Rule과 Evidence를 비교하여 PASS / FAIL을 판정하고 모든 Hard Fail을 Defect 또는 Investigation 대상으로 처리한다.
12. Failure 또는 Bottleneck이 확인되면 Correctness / Media Safety를 유지하는 Optimization을 수행하고 같은 Approved Scenario를 다시 실행하여 Evidence를 갱신한다.
13. Measurement 결과가 Storage Estimate, Safety Reserve, Architecture 또는 Approved Threshold 변경을 요구하면 수치를 임의로 조정하지 않고 Exception and Replanning Protocol과 Required Decision 기록을 따른다.
14. Preview / Export Semantic Parity가 Clip Add, Delete, Replace, Reorder, Trim, Framing, Transform 또는 Media Availability Mutation 뒤에도 회귀하지 않는지 검증한다.

이 Phase는 `ROADMAP.md` 3.14절의 Protocol을 적용하며 Numeric Performance Threshold, Exact Repetition Count, Exact Project Shape 또는 Cache Strategy를 임의로 만들지 않는다.

## Acceptance Criteria

- Required Performance Scenario마다 Approved Performance Acceptance Profile, Required iPhone 12 Evidence, Measurement Result, Threshold 또는 Non-numeric Rule, PASS / FAIL과 Anomaly가 기록된다.
- 모든 Required Scenario가 Approved PASS Threshold 또는 Acceptance Rule을 충족하고 Hard Fail이 없다.
- Recording, Import, Preview와 Export의 Correctness, Media Safety, Photos Original Preservation, ADR-020~026 Lifecycle과 M01 Canonical Composition Semantics를 Performance Optimization이 약화하지 않는다.
- Repetition, Cold / Warm Condition, Aggregation 또는 Worst-case Treatment과 Run Exclusion Reason은 Approved Profile을 따른다.
- Repeated Memory-pressure Termination, Watchdog, Runaway Growth, Thermal / Resource Failure, Crash, Permanent Hang 또는 Semantic Corruption은 Investigation 없이 PASS 처리되지 않는다.
- Preview / Export Semantic Parity가 Composition에 영향을 주는 Mutation 뒤에도 회귀하지 않는다.
- Recording Actual Storage Growth, Import Normalization Peak Additional Storage와 Export Peak Additional Storage가 승인된 Estimate와 함께 Evidence에 기록된다.
- Threshold 또는 Acceptance Rule 변경이 필요하면 Measured Evidence, Rationale, Tradeoff, User Impact, Affected Scenario와 승인된 Controlled Change를 따른다.

## Exit Criteria

iPhone 12에서 Required Performance Scenario가 Approved Performance Acceptance Profile과 Evidence Contract에 따라 Formal PASS를 받아야 한다.

Required Scenario Evidence가 누락되었거나 Hard Fail, Failed Metric 또는 Unresolved Performance / Quality Issue가 남아 있으면 Phase 13을 완료하지 않으며 Defect, Optimization, Architecture Change 또는 Controlled Replanning으로 처리한다.

Recording / Import / Export의 Actual Peak Additional Storage, 승인된 Estimate 대비 관측값, Safety Reserve 합리성과 Repeated Temporary Cleanup 결과가 기록되어야 하며 수치 변경이 필요하면 승인된 Replanning 절차를 따른다.

---

# Phase 14 — Full MVP QA

## Goal

`FEATURES.md`의 MVP Completion Definition을 처음부터 끝까지 실제로 검증한다.

## Scope Freeze

이 Phase에서는 새로운 기능을 추가하지 않는다.

발견된 Issue는 Bug, UX Defect, Performance Defect, Documentation Mismatch로만 분류한다.

## End-to-End Scenario

1. Mellow를 실행한다.
2. 새로운 Vlog를 생성한다.
3. 9:16 또는 16:9를 선택한다.
4. Rear Camera로 Clip을 촬영한다.
5. Front Camera로 Clip을 촬영한다.
6. 선택한 최대 Duration Auto Stop을 검증한다.
7. 여러 Clip을 추가한다.
8. Photos에서 기존 Video를 Import한다.
9. 5초 이하 Photos Video를 선택해 가져오고, 5초 초과 Video는 거부 안내를 받는다(ADR-042).
10. 4K Video를 Import한다.
11. Imported Clip의 Framing을 조정한다.
12. Clip을 삭제하고 Undo한다.
13. Clip 순서를 변경한다.
14. 각 Clip을 Trim한다.
15. 전체 Vlog를 Preview한다.
16. App을 종료한다.
17. App을 다시 실행하여 Draft를 복구한다.
18. Preview를 다시 확인한다.
19. Vlog를 Export한다.
20. Photos에 저장한다.
21. Share Sheet를 연다.
22. Draft를 다시 열어 수정한다.
23. 다시 Export한다.

## QA Categories

- Functional
- Persistence
- Camera
- Audio
- Orientation
- Import
- Trim
- Framing
- Preview
- Export
- Permissions
- Storage
- Error Handling
- Accessibility
- Performance
- Regression

## Performance Regression Gate

Phase 14는 Phase 13에서 승인된 Performance Acceptance Profile의 Release-blocking Scenario를 Physical iPhone 12에서 Regression으로 다시 실행한다.

Functional QA만 통과하고 Approved Performance Scenario의 Regression, Hard Fail 또는 Failed Metric이 남아 있으면 MVP QA PASS로 처리하지 않는다.

Phase 14는 Threshold, Project Shape, Repetition Count 또는 PASS / FAIL Rule을 즉흥적으로 변경하지 않으며 변경이 필요하면 `ROADMAP.md` 3.14절의 Controlled Change Policy에 따라 Evidence와 사용자 승인을 갖춘다.

## Severity

### Blocker

데이터 유실, 반복 Crash, Recording 불가, Export 불가 등 MVP 사용 자체가 불가능한 문제다.

### High

핵심 Flow가 자주 실패하거나 결과가 잘못되는 문제다.

### Medium

우회 가능하지만 UX 또는 결과 품질이 명확히 저하되는 문제다.

### Low

Cosmetic 또는 작은 UX 문제다.

## Release Gate

- Blocker 0개
- High 0개
- 주요 Medium Issue는 승인 없이 남기지 않는다.
- 전체 Unit Tests 통과
- 전체 Integration Tests 통과
- UI Tests 통과
- iPhone 12 End-to-End Test 통과
- Approved Performance Acceptance Profile의 Release-blocking Scenario Regression 통과
- Required Performance Evidence 존재, Hard Fail 없음, Approved Threshold 또는 Acceptance Rule 충족
- `git diff --check` 통과
- `ROADMAP.md` 3.15절의 iPhone-Only Distribution Audit 통과 및 Native iPad Support 0건
- 문서와 실제 구현이 일치

## Exit Criteria

MVP Completion Definition의 모든 항목을 실제 iPhone 12에서 완료할 수 있어야 한다.

Approved Performance Acceptance Profile의 Release-blocking Scenario가 Phase 14 Regression에서 PASS하고 Performance / Quality Hard Fail 또는 Unresolved Failed Metric이 남아 있지 않아야 한다.

---

# Phase 15 — TestFlight Readiness

## Goal

완성된 MVP를 내부 TestFlight Build로 배포할 수 있는 상태로 준비한다.

## Included

- App Identity 확인
- Bundle Identifier 최종화
- App Icon
- Launch Experience
- Privacy Usage Description
- Camera Usage Description
- Microphone Usage Description
- Photos Usage Description
- Signing
- Version / Build Number
- Release Build
- Archive
- TestFlight Internal Build
- Basic Release Notes
- iPhone-Only Distribution Audit

## Explicitly Excluded

- App Store Public Release
- Marketing Campaign
- Subscription
- In-app Purchase
- Analytics SDK
- Server Backend

## Implementation Tasks

1. Bundle Identifier를 최종 확인한다.
2. App Icon Asset을 적용한다.
3. 필요한 Privacy Usage Description을 검토한다.
4. 사용하지 않는 Permission Description을 제거한다.
5. Signing 설정을 확인한다.
6. Release Configuration에서 Build한다.
7. Debug-only 코드가 남지 않았는지 확인한다.
8. Production Log에 민감한 정보가 없는지 확인한다.
9. Archive를 생성한다.
10. TestFlight Internal Testing용 Build를 업로드한다.
11. 설치 후 iPhone 12에서 Smoke Test를 수행한다.
12. Known Issues가 있다면 Release Notes에 기록한다.
13. `ROADMAP.md` 3.15절에 따라 Debug / Release의 `TARGETED_DEVICE_FAMILY`, effective `UIDeviceFamily`, Supported Destinations, iPad-specific Configuration / Asset 부재를 검증한다.
14. App Store Connect에서 Mac Designed for iPhone/iPad 및 Apple Vision 호환 배포 옵션의 노출 여부를 명시적으로 검토하고 제품 의도와 일치하는지 기록한다.

## Acceptance Criteria

- Release Build가 성공한다.
- Archive가 성공한다.
- TestFlight Build가 설치된다.
- Camera와 Export가 TestFlight Build에서도 정상 동작한다.
- Privacy Description이 실제 기능과 일치한다.
- Debug Dependency가 없다.
- Native iPad Support가 활성화되지 않았고 iPhone-only Distribution Audit이 통과한다.
- App Store Metadata / Screenshot 계획이 Mellow를 Native iPad App으로 표시하지 않는다.

## Exit Criteria

Mellow MVP를 내부 TestFlight에서 실제 테스트할 수 있어야 한다.

---

# Post-MVP Backlog

다음 기능은 MVP 완료 전에 현재 Phase로 끌어오지 않는다.

- ADR-030 범위를 넘어서는 Advanced Text / Typography / Effects
- Background Music — 2026-12-17 ADR-057로 번들 BGM은 V1로 이동; 사용자 음악 Import 등 그 이상의 Music은 계속 Post-MVP
- Transitions
- Video Looks
- Templates
- Smart Editing
- Tap to Focus
- Exposure Control
- Front Camera Zoom
- Torch
- Advanced Camera Lens Selection
- Clip Split
- Clip Duplicate
- Fit Layout
- Background Blur
- 4K Export
- 60 fps Export
- Native iPad support (별도 Product / Architecture Decision 필요)
- Android
- iCloud Sync
- Account
- Social Features
- Analytics SDK
- Subscription
- One-time Purchase

Backlog Feature가 필요해 보여도 MVP Scope를 변경하려면 별도의 승인과 관련 문서 수정이 필요하다.

---

# Backlog Intake Policy

새로운 아이디어는 발견 즉시 현재 MVP에 넣지 않는다.

Backlog Item은 최소한 다음 정보를 기록할 수 있다.

- 아이디어 또는 요청
- 어떤 문제를 해결하는가
- 어느 사용자에게 필요한가
- MVP에 반드시 필요한가
- 기존 Feature와 중복되는가
- Architecture 영향이 있는가
- 예상 구현 비용
- 현재 Roadmap에 넣지 않는 이유

MVP 개발 중 Backlog는 구현 Queue가 아니라 Scope 보호 장치로 사용한다.

MVP 완료 후 다음 Release Planning에서 우선순위를 다시 평가한다.

---

# Decision Gates Before Development Completion

다음 Decision은 관련 Phase 진입 전에 반드시 해결한다.

Structural UX는 해당 UI를 필요로 하는 가장 이른 Phase 전에 결정하며 아래 항목은 선택 결과가 아닌 Decision Timing을 나타낸다.

## Before Phase 2

- Resolved by ADR-028: Dedicated Recent Grid와 최소 Item 정보, Format-first Launch, 전용 Orientation 화면, Item Menu → System Alert와 동일 Item의 0 clips 표현.

## Before Phase 3

ADR-029의 1–5초 최대 Preset / 기본 3s 정책을 전제로 Duration Selector의 배치와 Interaction 구조를 승인하며 실제 Recording 구현은 Phase 4에 남긴다.

- Camera Control Placement / Hierarchy와 Overlay 구조
- Front / Rear Switch 및 기존 진입 Control 배치
- Portrait Camera Layout과 Orientation mismatch 안내 Presentation
- First-Run Permission Onboarding 단계에서 Camera Permission 요청 위치를 결정한다.
- Onboarding은 설명 상태와 시스템 권한 요청을 분리하고 Camera-only 허용/차단 기반 Preview Readiness는 Phase 3에서 정렬한다.
- Camera 진입 이전에 진행되는 Onboarding은 Microphone, Photos, Location 권한 요청을 Phase 3 범위를 넘어 확장하지 않는다.
- Splash / Onboarding 단계에서는 Camera Preview가 시작되지 않고 Camera Foundation은 허용 상태에서만 준비 가능한 범위까지만 구성한다.
- Resolved 2026-09-13 by ADR-032: Portrait-only V1, Format Chooser 제거, `MellowSplashLogo` Splash, Direct-to-Camera Root, Camera Chrome Projects Access와 App Launch 시 빈 Project 미생성.
- Resolved 2026-09-13: Rear 1× Wide의 Pinch-to-zoom 1.0×–2.0× Clamp와 Pinch 중 Transient Numeric Indicator를 승인하며 Persistent Zoom UI / Lens Switching은 제외한다.

ADR-023의 Rear 1× Wide / Continuous Zoom, Front Zoom 제외 / Mirroring, Permission과 Orientation High-level Behavior는 Accepted 상태이며 이 Gate에서 0.5× Ultra Wide / Telephoto / Lens Selector를 MVP 후보로 다시 열지 않는다.

ADR-031의 First-Run Permission Onboarding은 Phase 3 소유로 적용되며 Microphone, Photos, Location는 Owning Phase에서 요청한다.

ADR-032의 Portrait-only V1과 Direct-to-Camera Launch는 Phase 3 소유이며 Landscape Camera UI 복원은 Post-V1 Product Decision으로 남긴다.

## Before Phase 4

- Resolved 2026-09-14 by ADR-033: Capture / Project 분리, Photos Add Direct Save, Microphone 선택, 1.0초 최소 Direct Capture, Early / Auto Stop, Control Lock, Shutter Progress Ring, Background / Interruption Finalize-if-valid, Best-effort Crash Recovery, upright Portrait Recording-start Gate.
- Resolved 2026-09-14 by ADR-033: Recording 시작 후 자세 변경 시 Clip은 Portrait으로 고정되어 계속되고 종료 후 자세를 재평가한다(Orientation-During-Recording Gate).
- Progress Ring 색상은 ADR 결정 대상이 아니며 구현 / Physical Visual Review Polish다.

ADR-029의 Preset Relaunch 유지, Project별 기억과 기존 Clip 영향은 이 Gate에서 결정하며 Domain / Test의 공통 5초 Invariant 정렬은 실제 Recording 전에 수행한다.

- Transactional Media Commit and Recovery 계약: ADR-020 Accepted 및 `ARCHITECTURE.md` 25절 / 59절을 기준으로 한다.
- Durable Operation Identity, Committed Clip 정의, Failure Boundary와 Recovery Classification의 기본 검증 범위를 Phase 4에서 확인한다.
- 최대 5초 Recording의 Estimated Peak Additional Storage 계산 방법, Recording Safety Reserve와 승인된 1080p / 30 fps Capture Profile의 관계를 실제 Media Writing 전에 승인한다.

이 Gate의 Transactional 계약과 ADR-024의 Operation-aware Storage 방향은 확정되어 있으며 구체적인 Durable Representation, Capture Codec / Bitrate 상수, Estimate Formula와 Safety Reserve bytes는 필요한 승인 Gate에서 실제 Pipeline Profile을 기준으로 결정한다.

### Structural UX Pending Before Recording

- 확정된 Circular Progress Ring의 Layout-level 표현
- 현재 녹화 시간 표시의 구체적인 Presentation 구조
- Clip 저장 완료 Feedback의 비 Haptic Presentation 구조
- Recording Storage 부족 상태와 공간 확보 후 Retry의 Presentation 구조

Camera Layout에 이미 영향을 주는 공통 구조는 Phase 3 이전에 결정하며 Recording Haptic은 H04에서 승인된 Start 없음 / Successful Manual Stop 및 selected-maximum Auto-stop의 subtle completion 정책을 따른다.

Error / Interruption Haptic은 별도 Pending이며 정확한 Native iOS 구현과 승인된 의미 안의 Tuning은 Phase 4 구현 세부사항으로 남긴다.

## Before Phase 5

- ADR-030 Ordered Thumbnail Strip과 Long Press + Drag / Non-drag Accessibility 대안의 상세 표현
- Delete Control Placement와 Snackbar / Toast 등 Undo Presentation Surface
- Project Duration / Add Clip 배치
- Unavailable Clip의 User-visible Representation과 Replace / Delete Action 접근 구조 — Resolved by ADR-034 / ADR-040
- Replacement Clip Identity 또는 Slot Reference Model — Resolved by ADR-040 (Model B: 새 Clip Identity, 같은 Logical Slot)
- Replacement의 Trim, Framing, Transform, Thumbnail Metadata Preserve / Reset과 Reset Communication — Resolved by ADR-040 (Reset / nil / 새 Thumbnail / 안내 없음)

ADR-021 / F-MVP-025의 Undo semantics는 ADR-038(Session Undo / Redo History)로 갱신되었으며 Undo Window Duration 결정은 더 이상 필요하지 않다.

ADR-026의 Empty Project와 Unavailable Clip High-level Behavior는 Accepted 상태이며 이 Gate에서 Replace 가능 여부, Placeholder 보존, 기존 Timeline Position 또는 Silent Skip 금지를 다시 Open으로 만들지 않는다.

## Before Phase 6

- Imported Clip Re-trim 범위 — Resolved by ADR-042: Project-owned Clip Media 범위 안에서만(원본 범위 Re-trim 없음).
- Source Reference 유지 여부 — Resolved by ADR-042: 유지하지 않는다.
- Working Media Codec / Container / SDR Tagging / Raster Dimension Rule / Tone-mapping 메커니즘 — Resolved by ADR-045(2026-09-18, Final Device Gate PASS; Production 구현은 별도).
- Low-resolution Source Upscaling Policy — Resolved by ADR-047(2026-09-18): 절대 Upscale하지 않음, `scale = min(1.0, 1080 / width, 1920 / height)`, 짝수 내림.
- 5초 이하 전체 Source, Picker Transient 복사본과 승인된 Pipeline의 Peak Additional Storage를 반영한 Import Storage Estimate Formula — **ADR-050 부분 승인(2026-10-02):** Import 계산 정책(050-A Output Estimate, 050-B Metadata Estimate, 050-C Volume별 계산 · 256 MiB Import Reserve · Fail-closed)은 Accepted이며 Step 5B 순수 `ImportStorageEstimator`로 구현되었다(연결 없음); 검사 경계 연결, Phase 5 Admission 변경, Integration Gate는 Pending. — 2026-10-06: 050-C 검사 경계(C0 / C0a / C1 / C2 / C3 / CR)와 부족 안내가 Accepted되어 Select Clips · Editor Add / Replace에 연결 구현되었다(`50fc45f` · `f61e66b` · `a38817d`); 선택 흐름의 복사 Admission은 C0 / C0a로 바뀌었고 Phase 5 최종 Guard의 퇴역 시점은 미결이다. Integration Gate는 여전히 Pending이다.
- Photos Import / Normalization에 필요한 Safety Reserve 정책 — **ADR-050 부분 승인(2026-10-02):** 268,435,456 B(256 MiB) Import 전용 Reserve Accepted(측정되지 않은 위험을 덮는다고 보장하지 않음).
- Import Durable Operation Identity / Recovery 깊이와 ADR-039 STEP 12B Orphan / Workspace Predicate 확장 방식 — Resolved by ADR-047(2026-09-18): No Resume, Ephemeral Workspace UUID, 기존 Sweep 재사용, Predicate 확장 없음.
- ~~정확한 1.0초 / 5.0초 Product 경계에 대한 AVFoundation Duration 비교 정책(구현 세부사항)~~ — Resolved by ADR-042 + ADR-045 §1 / §11: Source Eligibility는 정확히 `1.0 s ≤ source duration ≤ 5.0 s`(양 끝 포함)이며 정확한 Rational(`MediaTime`) 비교로 판정하고 Frame 기반 허용치를 적용하지 않는다(ADR-045 §7의 출력 Duration 허용 범위 `source <= output <= source + 1/30 s`는 Normalization 출력 Validation 규칙이며 Source Eligibility와 별개다).
- Preparation의 구체적 Export Session / Cancellation API, Aggregate Progress 계산, Retry Source-handle 메커니즘, Filesystem Free-space API / Race 처리(구현 세부사항; 관찰 가능한 UX는 ADR-042 Revision 4로 확정) — **2026-11-23 문서 대조:** 앞의 세 가지는 ADR-045 §8, ADR-050 050-D D7b 5항, D7a로 해결 · 구현되었고 Free-space API · 신선도 · Race 처리만 미결이다(세부: Phase 6 "Pending Technical Gate").

1.0초 미만 거부의 개별 안내 Copy(`영상이 너무 짧아요` / `1초 이상의 영상을 선택해주세요.`)는 ADR-042 Revision 2로, 다중 선택의 Per-item Duration Filtering과 통합 안내(`짧은 영상이 제외되었어요` / `1초 미만의 영상은 추가할 수 없어요.` / `긴 영상이 제외되었어요` / `5초를 초과한 영상은 추가할 수 없어요.` / `일부 영상이 제외되었어요` / `1초 미만이거나 5초를 초과한 영상은 추가할 수 없어요.`)는 ADR-042 Revision 3으로 확정되었다.

Photos Source Eligibility `1.0s <= entire source duration <= 5.0s`(ADR-042, Imported 최소 1.0초 사용자 승인 — Phase 6 구현 요구), HDR / Dolby Vision Source 허용, SDR / 30 fps / 1080p-class Working 방향과 Project Crop bake-in 금지 / Framing 영역 보존은 ADR-022 / ADR-042 Accepted 기준이다.

위 Technical Gate가 해결되기 전에는 실제 Normalization 구현을 시작하지 않으며 Tone-mapping의 필요한 미결정 사항도 관련 구현 전에 해결한다. — **명확화(2026-11-23 문서 대조):** 작성 시점의 조건이다; Normalization은 구현 · 연결되었으며(`da1f337`, `f61e66b` · `a38817d`) 남은 미결은 Free-space API · 신선도 · Race 처리뿐이다.

Import Estimate는 5초 이하 전체 Source의 실제 Materialization / Normalization Pipeline을 기준으로 하며 System PhotosPicker가 Photos Read 권한 없이 전송하는 전체 File의 Transient 복사본을 Peak에 포함하되 Commit 이후 보관하지 않는다. — **명확화(2026-11-23, 소유자 승인 — ADR-050 OC-5 Option A):** 이 Transient 복사본은 Mellow 소유 Transfer 복사본이며 C0에서 한 번 계산한다(System Provider File의 동작은 미지 사항; 세부는 Phase 6 "Pending Technical Gate"의 같은 명확화).

Phase 6 Structural UX(Normalization-required Import 자동 진입 / Blocking Preparation Sheet / 취소 / Runtime 실패 · Retry / Storage 부족 Presentation / Preflight Invalid Filtering / 통합 안내 우선순위 / Accepted Set 경계)는 ADR-042 Revision 4로 확정되어 Structural UX Gate가 해결되었다. Segment Selection Structural UX Gate는 ADR-042로 제거되었다. 남은 Gate는 위 Technical 항목뿐이다.

## Before Phase 7

ADR-030의 Clip Text 입력 / 수정 정책, Metadata / Persistence와 Phase 8–9 Shared Composition 연결 계약을 승인하며 Font / Position / Size / Duration / Animation 세부사항을 임의로 정하지 않는다.

- Trim과 Crop의 화면 구성
- Editing Framing에서 Pinch to Zoom MVP 포함 여부
- Primary Trim Interaction, Thumbnail Filmstrip / Scrubbing 구조와 Time Precision 표현
- Drag / Position Framing 세부 구조와 Crop Reset 필요 여부
- Portrait / Landscape Editing Control 배치

ADR-042에 따라 Phase 6은 구간 선택 구조를 만들지 않으므로 Trim Interaction 구조는 이 Gate가 전부 소유하며 ADR-022의 Framing 영역 보존과 Metadata Editing 계약은 변경하지 않는다.

이 Phase의 Pinch to Zoom Pending은 Phase 7 Editing Framing Interaction에 관한 것으로 ADR-023의 승인된 Rear Capture Zoom과 별개다.

2026-12-15: Primary Trim Interaction · Filmstrip / Scrubbing · Time Precision은 ADR-053으로 해결되었다; 나머지 항목(Trim과 Crop의 화면 구성, Pinch, Framing 세부, Crop Reset, Control 배치, Clip Text)은 Pending이다.

2026-12-16: Trim과 Crop의 화면 구성, Pinch, Framing 세부, Crop Reset, Portrait Control 배치는 ADR-055(Option C-1)로 해결되었다; Clip Text와 Landscape Control 배치는 Pending이다.

2026-12-16: Clip Text 입력 / 수정 정책과 Metadata / Persistence · Shared Layout 계약은 ADR-056(B-1)으로 해결되었다; 다국어 글꼴은 ADR-056 Revision 1로 해결되었고 Landscape Control 배치는 Pending이다.

2026-12-17: 자막별 불투명도와 글꼴 선택지 이름표 정렬은 ADR-056 Revision 2로 결정되었고 iPhone 12 Part A · B 기기 검증을 통과했다(검증하지 않은 항목은 위 목록); 화면 안전 여백 Guide와 Trim Frame 경계 오차 검토는 Pending이다.
2026-12-17: Landscape 자막 크기 규칙은 ADR-056 Revision 3으로 향후 구현용으로 결정되었다(구현은 Deferred, ADR-032 유지); Landscape Control 배치와 나머지 Landscape 자막 Layout 세부는 Pending이다.
2026-12-17: Clip 원본 소리 음량과 번들 Background Music의 V1 포함은 ADR-057로 제품 방향이 승인되었다; 화면 배치(Structural UX)와 기술 Parameter는 구현 전 승인 대기(Pending)다.
2026-12-17: 위 화면 배치와 기술 Parameter는 ADR-057 Revision 1(통합 `소리` 화면)로 승인 · 구현되었다(Needs Device Test); 40 % 기본값의 청취 적합성, 번들 음악 Binary의 공개 배포 여부, Export Audio 형식은 Pending이다.
2026-12-17: 연속 글자 크기 Slider와 `최대` 맞춤은 ADR-056 Revision 4로 결정 · 구현되었고 iPhone 12 Part A · B 기기 검증을 통과했다(검증하지 않은 항목은 위 목록); Landscape 구현, 화면 안전 여백 Guide, Trim Frame 경계 오차 검토는 Pending이다.
2026-12-18: 5초를 넘는 Photos 영상에서 1.0–5.0초 구간을 골라 가져오는 `구간 선택`은 ADR-058(ADR-042의 상한 대체)로 결정 · 구현되었다(Needs Device Test).

2026-12-18: Editor를 `영상 편집` → `소리 편집` → `최종 확인` 세 단계로 나누는 Workflow는 ADR-059로 결정 · 구현되었다(Needs Device Test); `영상 저장` / `공유`는 Phase 9다.

## Before Phase 8

- Full Preview Control Structure / Hierarchy
- Preview 진입·종료와 Project 화면 복귀 Navigation
- Scrubber와 Exact Preview Control Behavior 중 해당 UI 구조에 영향을 주는 부분

ADR-013의 Shared Composition Semantics와 Individual / Full Preview의 effective edited-result 의미는 확정되어 있으며 이 Gate는 Preview Control UI 구조만 다룬다.

## Before Phase 9

- H.264 또는 HEVC
- File Container
- Export Bitrate 방향
- Audio Format
- Audio Bitrate
- (ADR-057) BGM과 Clip 음량을 포함한 Audio Mix의 Export 적용, Stereo 출력, 모든 소리가 없는 Project의 Audio Track 처리
- Background Export 정책
- 재Export가 필요한 경우의 Export Retry 세부 정책
- Immutable Export Snapshot의 Project Duration / State와 승인된 Export Profile 기반 Export Storage Estimate Formula
- Temporary / Final Local Artifact와 Photos Save / Share Handoff까지의 Local Retention을 반영한 Export Safety Reserve 정책

HDR vs SDR은 ADR-022로 SDR 방향이 해결되었으며 Phase 9는 1080p / 30 fps / SDR Export와 Preview Color / Framing Parity를 검증한다.

정확한 SDR Profile / Tagging과 Working Media 세부 Gate는 Phase 6 이전에 해결하며 Working Media와 Export Codec / Container를 자동으로 동일하게 정하지 않는다.

Export Storage Estimate Formula와 Safety Reserve는 위 Codec / Container / Bitrate / Audio Profile 결정 후 실제 Export 구현 전에 승인하며 Local Storage Preflight가 Photos Save 성공을 보장한다고 해석하지 않는다.

2026-12-21: 위 목록의 Codec · Container · Bitrate · Audio Format · Audio Bitrate · ADR-057 Audio Mix 적용(Stereo, 무음 Project의 무음 AAC Track) · Background Export · 재Export 정책과 초기 Storage 요구량(`추정 출력 크기 × 2 + 256 MiB`)은 ADR-060으로 해결되었다; 추정 공식의 정확한 상수와 `moov` 앞 배치는 Pending이다.

### Structural Export UI Pending

- Export Action Placement와 Progress / Completion Presentation
- Exporting, local result ready, Saved to Photos, Photos save failed, Sharing과 Share cancelled / returned의 Result State Presentation
- Save Retry, Share / Done 배치와 unsaved Discard Confirmation 및 Storage Preflight Failure 상태의 UI 구조

Share / Done, Share Sheet와 Draft 유지 동작은 재결정하지 않으며 ADR-025의 Export Rendering, Photos Save, Share와 Local Artifact Lifecycle을 다시 Open으로 만들지 않는다.

Background Export, 재Export가 필요한 경우의 Retry 세부 정책과 Exact Result UI Copy는 Pending으로 유지한다.

2026-12-21: 위 Structural Export UI 항목의 구조는 ADR-061로 해결되었고 Background Export와 재Export 정책은 ADR-060으로 해결되었다; Exact Result UI Copy는 Pending이다.

## Before Phase 11

- Recording Interruption에서 Valid Partial Clip의 최종 Product 처리
- Minimum Valid Clip Duration

두 결정은 Partial Media를 정상 Clip으로 Commit할 수 있는 조건을 함께 규정하며 Phase 11 구현 전에 사용자 승인으로 해결하되 Error / Interruption Haptic은 별도 Pending으로 유지한다.

## Before Phase 12

- 이미 승인된 구조의 Spacing / Visual Balance와 화면 간 일관성 조정
- Final Color Palette
- Non-structural Typography Tuning
- Non-blocking Corner Radius Tuning
- Subtle Motion / Animation Polish
- 승인된 Completion Haptic의 Subtlety / Consistency Tuning

Home / Camera / Clip Management / Trim / Framing / Preview / Export의 Structural Decision은 앞선 Owning Phase Gate에서 해결되어 있어야 한다.

Phase 12는 기존 Accessibility의 종합 Regression / Hardening 단계이며 Haptic은 승인된 Completion 의미의 Polish만 수행하고 Start Haptic을 추가하지 않는다.

Haptic 의미 변경은 Replanning 대상이며 Error / Interruption Haptic은 별도 Pending으로 유지한다.

## Before Phase 15

- Bundle Identifier
- App Icon 최종본
- Privacy Copy
- TestFlight Metadata

Decision Gate가 해결되지 않은 상태에서는 해당 Phase 구현을 시작하지 않는다.

---

# Definition of Done

기능이 화면에 보인다는 이유만으로 완료 처리하지 않는다.

다음 조건을 모두 만족해야 완료로 본다.

- 요구사항이 구현되었다.
- 관련 Unit Test가 있다.
- 관련 Integration Test가 있다면 통과한다.
- UI Test 대상이면 통과한다.
- Compiler Warning이 없다.
- Error Path를 검토했다.
- Persistence가 필요한 기능은 Relaunch 후 유지된다.
- Media 기능은 Original Media를 손상시키지 않는다.
- Physical Device Test 대상이면 iPhone 12에서 검증했다.
- `git diff --check`가 통과한다.
- 관련 문서와 실제 구현이 일치한다.
- 현재 Phase / Change Set의 미해결 Blocker를 다음 Phase로 넘기지 않는다.
- 현재 범위의 필요한 Decision Gate가 해결되었고 Unresolved Blocking Decision 및 관련 Source of Truth 모순이 없다.

아직 Required Gate에 도달하지 않은 Future Phase-only Pending은 위 Merge Rule에 따라 기록된 상태로 남을 수 있으며 현재 완료 조건을 충족하는 것과 미래 Gate를 통과하는 것은 별도로 검증한다.

---

# Codex Execution Protocol

Codex는 각 Phase 시작 시 다음 순서로 작업한다.

1. 현재 `main`과 Git Status를 확인한다.
2. 현재 Phase의 문서 요구사항을 다시 읽는다.
3. 필요한 Branch를 생성한다.
4. 해당 Phase의 Implementation Plan을 짧게 보고한다.
5. Scope 밖의 작업은 하지 않는다.
6. 작은 단위로 구현한다.
7. 관련 Test를 함께 작성한다.
8. Build와 Test를 반복한다.
9. Phase Acceptance Criteria를 하나씩 확인한다.
10. Physical Device Test가 필요하면 자동으로 완료 처리하지 않고 사용자 테스트를 요청한다.
11. 사용자 테스트 결과를 반영한다.
12. Exit Criteria를 모두 충족하면 전체 Diff를 Review한다.
13. 변경 파일과 이유를 보고한다.
14. 사용자의 승인 후 Commit 또는 Merge를 진행한다.

Codex는 단순히 “구현 완료”라고 보고하지 않는다.

완료 보고에는 최소한 다음을 포함한다.

- 구현한 내용
- 변경한 파일
- 실행한 Test
- Test 결과
- iPhone 12 실기기 검증 필요 여부
- 남아 있는 Issue
- Open Decision
- 다음 Phase 진입 가능 여부

---

# Development Baseline and Freeze Policy

`ROADMAP.md`가 사용자 검토를 거쳐 확정되고 Commit된 시점을 Mellow MVP Development Baseline으로 취급한다.

Baseline 이후 다음 항목은 통제된 변경 절차 없이 수정하지 않는다.

- MVP Scope
- Phase 순서
- Confirmed Product Decisions
- Architecture Invariants
- Device Quality Baseline
- Video Standard
- Clip Duration Policy
- Orientation Policy
- Draft Retention Policy

Baseline 이후 문서 변경이 필요한 경우 단순 문구 수정인지 실제 Decision 변경인지 구분한다.

실제 Decision 변경이라면 Exception and Replanning Protocol을 따른다.

---

# Roadmap Completion

Mellow MVP Roadmap은 Phase 0부터 Phase 15까지 순차적으로 완료될 때 종료된다.

Phase를 건너뛰거나 여러 Phase를 한 번에 완료 처리하지 않는다.

MVP 완료 후 새로운 제품 기능을 시작하기 전에 `PRODUCT.md`, `FEATURES.md`, `DECISIONS.md`를 다시 검토하고 다음 Release 범위를 별도로 정의한다.
