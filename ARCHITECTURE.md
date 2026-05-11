# Personal Health Archive - Architecture Document

## 1. Architecture Overview

### Layered Architecture (Clean Architecture + MVVM)

```
┌─────────────────────────────────────────┐
│          Presentation Layer             │
│  (SwiftUI Views + ViewModels)          │
├─────────────────────────────────────────┤
│           Domain Layer                  │
│  (Entities + UseCases + RuleEngine)    │
├─────────────────────────────────────────┤
│            Data Layer                   │
│  (Repositories + CoreData + HK + OCR)  │
├─────────────────────────────────────────┤
│            Core Layer                   │
│  (Protocols + Extensions + Security)   │
└─────────────────────────────────────────┘
```

**Dependency Rule**: Dependencies point inward. Core ← Domain ← Data ← Presentation.

### Key Design Decisions

| Decision | Choice | Rationale |
|----------|--------|-----------|
| UI Framework | SwiftUI | Modern, declarative, Apple standard |
| Persistence | CoreData + NSPersistentCloudKitContainer | Native, iCloud sync support |
| Architecture | MVVM + Clean Architecture | Testable, modular, SwiftUI-native |
| DI | Manual DI Container | No 3rd party dependencies |
| State Management | @Observable (iOS 17+) | Latest SwiftUI observation |
| Rule Engine | Strategy Pattern | Extensible, testable |
| Async | async/await (Swift 5.9+) | Modern concurrency |
| OCR | Apple Vision + VisionKit | On-device, privacy-preserving |
| PDF | Apple PDFKit | Native, no dependencies |
| Siri | App Intents (iOS 16+) | Modern Siri integration |

---

## 2. Module Design

### Module Dependency Graph

```
App
 ├── Features/Dashboard
 ├── Features/Records
 ├── Features/Analysis
 ├── Features/HealthData
 ├── Features/ClinicAssistant
 ├── Features/Settings
 └── Intents
      │
      ▼
Domain (UseCases, Entities, RuleEngine)
      │
      ▼
Data (Repositories, CoreData, HealthKit, OCR, PDF)
      │
      ▼
Core (Protocols, Extensions, Security, DesignSystem)
```

### Feature Modules

| Module | Responsibility | Key Components |
|--------|---------------|----------------|
| Dashboard | Today's body state, recent changes, alerts | BodyStateCard, TrendSparkline |
| Records | Medical record CRUD, timeline, OCR import | RecordList, OCRScanner, RecordDetail |
| Analysis | Trend analysis, charts, period comparison | TrendChart, MetricDetail, NLG summaries |
| HealthData | HealthKit data browsing, sync control | HealthMetricList, SyncStatus |
| ClinicAssistant | Generate clinic-ready summaries, PDF export | SummaryPreview, PDFShare, AirDrop |
| Settings | Privacy, FaceID, iCloud sync, data export | PrivacyToggle, EncryptionSettings |

---

## 3. Data Model

### CoreData Entities

```
CDMedicalRecord ──< CDLabIndicator
CDHealthMetric
CDBodyState
CDUserProfile
CDSymptomLog
```

### Domain Entities (in-memory, decoupled from CoreData)

```
HealthMetric { id, type, value, unit, date, source }
MedicalRecord { id, hospital, date, type, indicators, conclusion, images }
BodyState { id, type, level, summary, date, factors, trend }
TrendAnalysis { metricType, period, average, slope, anomalies, summary }
HealthSummary { profile, recentChanges, historicalRecords, anomalies, timeline }
UserProfile { name, dob, sex, bloodType, height, weight, history, allergies }
```

### Health Metric Types

```
Steps, HeartRate, RestingHeartRate, Sleep, BloodOxygen,
Weight, ActiveEnergy, BloodPressureSystolic, BloodPressureDiastolic, BloodGlucose
```

### Body State Types

```
Recovery, Energy, Stress, Activity
Each rated 1-5: Excellent(5), Good(4), Normal(3), Poor(2), Critical(1)
```

---

## 4. Rule Engine Design

### Pattern: Strategy + Chain of Responsibility

```
RuleContext (all metrics + baselines + profile)
    │
    ▼
RuleEngine.evaluate(context)
    │
    ├── RecoveryStateRule.evaluate(context) ──► BodyState(.recovery)
    ├── EnergyStateRule.evaluate(context)   ──► BodyState(.energy)
    ├── StressStateRule.evaluate(context)   ──► BodyState(.stress)
    └── ActivityStateRule.evaluate(context) ──► BodyState(.activity)
```

### Rule Evaluation Logic

Each rule:
1. Extracts relevant metrics from context
2. Compares against personal baseline (last 30 days)
3. Detects deviations using configurable thresholds
4. Generates natural language summary
5. Returns BodyState with level + trend

### Extensibility

- New rules implement `HealthRule` protocol
- Rules are registered in `RuleEngine` at startup
- Rule weights and thresholds are configurable
- Rules can depend on other states (e.g., stress affects recovery)

---

## 5. HealthKit Integration

### Read Permissions

```
Steps, Heart Rate, Resting Heart Rate, Sleep Analysis,
Blood Oxygen, Weight, Active Energy, Blood Pressure
```

### Sync Strategy

```
App Launch → checkLastSync()
    if lastSync > 1 hour ago:
        syncAll()
            for each metricType:
                fetch from HealthKit (last 90 days)
                merge with local CoreData store
                update body state analysis

Background Delivery:
    HKObserverQuery for each metric type
    On change → incremental sync → re-analyze
```

---

## 6. OCR Pipeline

```
Image/PDF Input
    │
    ▼
Vision VNRecognizeTextRequest
    │
    ▼
Raw text lines with confidence scores + bounding boxes
    │
    ▼
OCRResultParser
    │
    ├── Regex patterns for hospital names
    ├── Date extraction (multiple formats)
    ├── Indicator extraction (name + value + unit + range)
    ├── Conclusion paragraph extraction
    └── Category classification
    │
    ▼
Structured MedicalRecord + LabIndicators
```

---

## 7. PDF Export

```
ClinicSummaryViewModel.generateSummary()
    │
    ▼
PDFExporter.export(summary)
    │
    ├── PDFKit: Create PDFDocument
    ├── Render header (patient info, date)
    ├── Render body states summary
    ├── Render trend charts (UIGraphicsImageRenderer)
    ├── Render anomaly indicators
    ├── Render historical medical records timeline
    └── Render disclaimer footer
    │
    ▼
PDFDocument → ShareSheet (AirDrop, WeChat, Files)
```

---

## 8. Siri / Shortcuts Integration

Using App Intents framework (iOS 16+):

```
HealthStatusIntent    → "今天我的身体状态怎么样"
AbnormalCheckIntent   → "最近我哪里不对劲"
ClinicSummaryIntent   → "生成就医摘要"
LogFeelingIntent      → "记录一个身体感受"
```

Each intent:
- Performs local analysis only
- Returns natural language result
- Supports `.confirmation` and `.result` dialog
- Can be triggered via Siri or Shortcuts app

---

## 9. Privacy & Security

### Local-First Architecture
- All data stored in CoreData (local SQLite)
- No backend server
- No analytics SDKs that phone home
- App developer has zero data access

### Encryption
- CoreData with `NSFileProtectionComplete` (device-level)
- Optional: CryptoKit AES-GCM encryption for sensitive fields
- Keychain for encryption keys (device-bound, Secure Enclave)

### Authentication
- FaceID / TouchID via `LAContext`
- Required on app foreground if enabled

### iCloud Sync (Optional)
- `NSPersistentCloudKitContainer` with private database
- End-to-end encrypted via CloudKit
- User must explicitly enable

---

## 10. Directory Structure

```
HealthArchive/
├── project.yml
├── ARCHITECTURE.md
├── Sources/
│   ├── Resources/
│   │   ├── Info.plist
│   │   └── HealthArchive.entitlements
│   ├── App/
│   │   ├── HealthArchiveApp.swift
│   │   └── DependencyContainer.swift
│   ├── Core/
│   │   ├── Protocols.swift
│   │   ├── Extensions.swift
│   │   ├── DesignSystem.swift
│   │   └── SecurityManager.swift
│   ├── Domain/
│   │   ├── Entities.swift
│   │   ├── UseCases.swift
│   │   └── RuleEngine/
│   │       ├── RuleEngine.swift
│   │       └── HealthRules.swift
│   ├── Data/
│   │   ├── CoreData/
│   │   │   ├── CoreDataStack.swift
│   │   │   ├── ManagedObjects.swift
│   │   │   └── HealthArchive.xcdatamodeld/
│   │   │       └── HealthArchive.xcdatamodel/
│   │   │           └── contents
│   │   ├── Repositories.swift
│   │   ├── HealthKit/
│   │   │   ├── HealthKitManager.swift
│   │   │   └── HealthKitSyncService.swift
│   │   ├── OCR/
│   │   │   ├── OCRService.swift
│   │   │   └── OCRResultParser.swift
│   │   └── PDF/
│   │       └── PDFExporter.swift
│   ├── Features/
│   │   ├── Dashboard/
│   │   │   ├── DashboardView.swift
│   │   │   ├── DashboardViewModel.swift
│   │   │   └── BodyStateCard.swift
│   │   ├── Records/
│   │   │   ├── MedicalRecordListView.swift
│   │   │   ├── MedicalRecordDetailView.swift
│   │   │   ├── AddMedicalRecordView.swift
│   │   │   └── MedicalRecordViewModel.swift
│   │   ├── Analysis/
│   │   │   ├── AnalysisView.swift
│   │   │   └── AnalysisViewModel.swift
│   │   ├── HealthData/
│   │   │   ├── HealthDataView.swift
│   │   │   └── HealthDataViewModel.swift
│   │   ├── ClinicAssistant/
│   │   │   ├── ClinicSummaryView.swift
│   │   │   └── ClinicSummaryViewModel.swift
│   │   └── Settings/
│   │       └── SettingsView.swift
│   └── Intents/
│       └── AppIntents.swift
└── Tests/
    ├── Domain/
    │   └── RuleEngineTests.swift
    └── Data/
        └── RepositoryTests.swift
```

---

## 11. MVP Development Priority

### Phase 1: Core Foundation (Week 1-2)
- [x] Project setup, CoreData stack
- [x] Domain entities
- [x] HealthKit integration (read-only)
- [x] Basic dashboard with HealthKit data display

### Phase 2: Rule Engine + Analysis (Week 3-4)
- [x] Rule engine with 4 body state rules
- [x] Trend analysis with basic charts
- [x] Natural language summary generation
- [x] Dashboard with body state cards

### Phase 3: Medical Records (Week 5-6)
- [x] Medical record data model
- [x] OCR import (camera + photo library)
- [x] Record list + detail view
- [x] Lab indicator parsing

### Phase 4: Clinic Assistant (Week 7-8)
- [x] Health summary generation
- [x] PDF export
- [x] Share sheet (AirDrop, WeChat)
- [x] Siri intents

### Phase 5: Privacy + Polish (Week 9-10)
- [x] FaceID lock
- [x] Local encryption
- [x] iCloud sync (optional)
- [x] Settings screen
- [x] UI polish

---

## 12. Key Design Principles

1. **Local First**: Everything runs on-device. No server dependency.
2. **Privacy by Design**: Data never leaves the device without explicit user action.
3. **No Medical Claims**: The app organizes and analyzes, never diagnoses.
4. **Extensible Rules**: New health rules can be added without changing the engine.
5. **Backend-Friendly**: Clear data contracts, repository pattern makes future backend easy.
6. **SwiftUI Native**: Uses latest SwiftUI patterns (@Observable, NavigationStack).
7. **Accessible**: Dynamic Type support, VoiceOver labels.
