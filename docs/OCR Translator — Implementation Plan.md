# OCR Translator Implementation Plan

**Goal:** Build a native macOS menubar OCR + translation app that captures a screen region, extracts text via Apple Vision or Google Cloud Vision, translates it via a configurable LLM, and presents the result — all with minimal friction.

**Architecture:** SwiftUI menubar app with AppKit integration for `NSStatusBar`, global hotkey, and a custom screen-selection overlay. Pipeline: `capture → OCR → translate → present`. OCR uses Apple Vision for supported languages and Google Cloud Vision for everything else (Russian, Georgian, Baltic, Eastern European). Translation via OpenAI as the v1 provider, with a clean protocol for adding others. Local-first by default; cloud OCR activates automatically when the user has configured credentials.

**Tech Stack:** Swift 5.9, SwiftUI + AppKit, macOS 13+, Vision framework, Google Cloud Vision REST API, Keychain Services, XcodeGen (`project.yml`)

---

## 1. Product Definition

This is a menubar utility. The job:

- Trigger from anywhere with a hotkey
- Drag a screen region
- Get text + translation back fast
- Copy and move on

The primary result surface is the menubar popover (matching SSHTunnelManager's 380×480 pattern). One surface, one flow, no juggling.

## 2. Foundation Constraints

These are not polish — they gate the core flow and must be addressed early.

### 2.1 Screen Recording Permission

- Detect capture failure caused by missing Screen Recording permission
- Show clear in-app guidance with a button to open System Settings
- Re-check permission state when the app regains focus

This is part of the first milestone because without it, capture doesn't work.

### 2.2 Secret Storage

Any feature that accepts an API key uses Keychain-backed storage from day one. No plain UserDefaults for secrets, no retrofitting.

### 2.3 Multi-Display

V1 rule: selection overlay covers the **active display only**. Documented, not ambiguous.

### 2.4 App States

The app has these explicit states, and the UI must handle all of them:

- Ready (idle, waiting for hotkey)
- Capturing (overlay visible, user dragging)
- Processing OCR
- Translating
- Result available
- Missing Screen Recording permission
- Missing API credentials
- OCR failed
- Translation failed

## 3. Design Decisions

### 3.1 OCR Strategy

Apple Vision supports ~18 languages (English, French, German, Spanish, Portuguese, Italian, Chinese, Japanese, Korean, and a few others depending on macOS version). It does **not** support Russian, Georgian, Estonian, Latvian, Lithuanian, or most Eastern European languages — which are the primary use case.

Therefore the OCR path is:

1. Query `supportedRecognitionLanguages()` at startup, cache the set
2. For each capture, check if the user's selected OCR languages are all in Apple Vision's set
3. If yes → Apple Vision (fast, offline, no network)
4. If no → Google Cloud Vision API (requires configured API key)
5. If Google Vision key is not configured and Apple Vision can't handle it → show a clear error telling the user to add their Google Vision API key in settings

This is not a silent automatic upload. The user provides their API key; the app uses it when needed. A small indicator in the result view shows which backend was used (e.g. "Recognized with Apple Vision" or "Recognized with Google Cloud Vision").

EasyOCR (Python sidecar) is a future addition for offline broad-language support. It requires solving Python distribution, model bundling, and codesigning — real work that shouldn't block the initial delivery.

### 3.2 Translation Strategy

**V1 provider: OpenAI** — most widely used, well-documented API, good multilingual performance.

The translation layer is a protocol (`TranslationService`) so adding Anthropic, Gemini, DeepL later is straightforward. But v1 ships with one provider, one API key field, one code path to test.

The translation prompt includes: source text, detected/selected source language, target language, and instructions to preserve formatting. The user can optionally customize the system prompt in advanced settings.

### 3.3 UI Design (Matching SSHTunnelManager)

Mirroring SSHTunnelManager's patterns:

- `NSStatusBar.system.statusItem` with colored dot (green = ready, yellow = processing, gray = unconfigured)
- `NSPopover` at 380×480 with `.transient` behavior
- VStack with header / Divider / content / Divider / footer
- System fonts: `.headline` for titles, `.body` for content, `.caption` for metadata
- Form sections: `.subheadline` semibold section titles, `.roundedBorder` text fields, `.caption2` field labels
- `.borderedProminent` for primary actions, `.borderless` for secondary
- Navigation via screen enum (like `PopoverScreen` in SSHTunnelManager)

### 3.4 Screen Capture Overlay

Per the crosshair document:

- Full-screen borderless transparent `NSWindow` at `.screenSaver` level
- Dimmed background (black 30% alpha)
- Crosshair lines spanning full screen at cursor position
- Small center crosshair marker
- HUD label: coordinates when idle, dimensions while dragging
- Selection rectangle with lighter cutout in the dimmed overlay
- ESC to cancel, mouse-up to confirm (minimum 3×3px to count)
- Convert final rect to screen coordinates → `CGWindowListCreateImage`

### 3.5 Capture Animation

After mouse-up confirms a selection:

1. Brief white flash on the selection rect border (~0.15s)
2. Capture the selected region as a thumbnail
3. Animate thumbnail shrinking and flying toward the menubar icon using Core Animation
4. On completion, show the result in the popover

This provides clear feedback that the capture succeeded and directs attention to where the result appears.

## 4. Settings

### V1 Settings (ship with these)

**General:**
- Global hotkey (default: ⌘⇧O)
- Default target language
- Auto-copy translated text to clipboard

**OCR:**
- Apple Vision recognition level (Fast / Accurate)
- Google Vision API key (Keychain-backed)
- Google Vision detection mode (Text Detection / Document Text Detection)

**Translation:**
- OpenAI API key (Keychain-backed)
- Custom system prompt (advanced, collapsible)

### Post-V1 Settings (built when their features land)

- OCR backend preference (Auto / Force Apple Vision / Force Google Vision / Force EasyOCR)
- Additional LLM provider API keys (Anthropic, Gemini)
- Active translation provider selector
- Confidence threshold display
- Image preprocessing toggle
- Language profiles (named presets with OCR language lists + target language)
- History depth (last N captures)
- Result presentation mode (popover / notification / both)
- Sound on completion
- Python executable path (for EasyOCR)

## 5. Project Structure

```text
ocr-translator/
├── project.yml
├── OCRTranslator/
│   ├── OCRTranslatorApp.swift
│   ├── AppDelegate.swift
│   ├── Info.plist
│   ├── Assets.xcassets/
│   ├── Models/
│   │   ├── AppState.swift               # Observable app status, current result, active settings
│   │   ├── AppSettings.swift            # UserDefaults-backed typed settings
│   │   ├── OCRResult.swift              # Text, confidence, backend used, language detected
│   │   └── TranslationResult.swift      # Translated text, provider used, source/target langs
│   ├── Services/
│   │   ├── CaptureService.swift         # CGImage from screen rect + permission handling
│   │   ├── OCRService.swift             # Protocol definition
│   │   ├── AppleVisionOCRService.swift  # VNRecognizeTextRequest implementation
│   │   ├── GoogleVisionOCRService.swift # Cloud Vision REST API client
│   │   ├── OCRRouter.swift              # Language check → dispatch to correct backend
│   │   ├── TranslationService.swift     # Protocol definition
│   │   ├── OpenAITranslationService.swift
│   │   ├── KeychainHelper.swift         # Secure API key CRUD
│   │   └── HotkeyManager.swift          # Global hotkey registration
│   ├── Overlay/
│   │   ├── SelectionOverlay.swift       # Public façade: beginSelection { rect in }
│   │   ├── SelectionOverlayController.swift
│   │   ├── SelectionOverlayWindow.swift
│   │   ├── SelectionOverlayView.swift   # Drawing + mouse/keyboard events
│   │   └── CaptureAnimator.swift        # Thumbnail fly-to-icon animation
│   └── Views/
│       ├── MainPopoverView.swift        # Screen router (main / result / settings)
│       ├── ResultView.swift             # Source text + translation + copy buttons + backend badge
│       ├── SettingsView.swift           # Sectioned settings form
│       ├── EmptyStateView.swift         # No result yet / first-run guidance
│       └── ErrorStateView.swift         # Permission / credential / failure messaging
└── README.md
```

## 6. Build Order

Since this is agentic development, these are dependency-ordered milestones, not time-boxed phases.

### Milestone 1 — App Shell

Goal: A running menubar app with a popover that shows an empty state.

- `project.yml` with macOS 13+ target, `com.openclaw.OCRTranslator` bundle ID
- `OCRTranslatorApp.swift` + `AppDelegate.swift` — NSStatusItem, NSPopover (380×480)
- `AppState.swift` — observable state enum
- `AppSettings.swift` — typed UserDefaults wrapper
- `MainPopoverView.swift` with screen-based navigation
- `EmptyStateView.swift` — first-run guidance
- Menubar icon with colored status dot (matching SSHTunnelManager's circle-drawing pattern)
- Right-click context menu (Settings, Quit)

**Done when:** app launches, shows in menubar, popover opens/closes, empty state displays.

### Milestone 2 — Screen Capture

Goal: User can hotkey → select a region → app has a CGImage.

- `HotkeyManager.swift` — register ⌘⇧O globally
- `SelectionOverlay.swift` / Controller / Window / View — full overlay implementation
- Crosshair drawing, dimmed background, selection rect, HUD coordinates
- ESC cancel, mouse-up confirm
- `CaptureService.swift` — convert rect to CGImage via `CGWindowListCreateImage`
- Screen Recording permission detection + `ErrorStateView.swift` with recovery guidance

**Done when:** hotkey triggers overlay, user can select a region, app captures the image, permission errors show clear messaging.

### Milestone 3 — OCR Pipeline

Goal: Captured image → recognized text displayed in popover.

- `OCRService.swift` protocol
- `AppleVisionOCRService.swift` — VNRecognizeTextRequest, configurable recognition level
- `GoogleVisionOCRService.swift` — REST POST to `vision.googleapis.com/v1/images:annotate`, base64 image, TEXT_DETECTION or DOCUMENT_TEXT_DETECTION
- `OCRRouter.swift` — check requested languages against Vision's supported set, dispatch accordingly
- `OCRResult.swift` — text, confidence, backend used, detected language
- `KeychainHelper.swift` — store/retrieve Google Vision API key
- `ResultView.swift` — show recognized text, copy button, backend badge
- Loading state in popover during OCR
- OCR failure state

**Done when:** user captures English text → Apple Vision OCR → result in popover. User captures Russian text → Google Vision OCR (if key configured) → result in popover. Missing key → clear error.

### Milestone 4 — Translation

Goal: OCR text → translated text, full end-to-end flow.

- `TranslationService.swift` protocol
- `OpenAITranslationService.swift` — chat completions API with translation system prompt
- `TranslationResult.swift` — translated text, provider, source/target languages
- Keychain storage for OpenAI API key
- `ResultView.swift` updated: source text + translated text, copy buttons for both
- `SettingsView.swift` — General section (hotkey, target language, auto-copy), OCR section (recognition level, Google Vision key, detection mode), Translation section (OpenAI key, custom prompt)
- Translation loading state, failure state
- Auto-copy to clipboard when enabled

**Done when:** full pipeline works end-to-end. User captures → OCR → translate → sees both texts → copies result. Settings are functional. Missing credentials show clear errors.

### Milestone 5 — Capture Animation + Polish

Goal: The app feels finished and responsive.

- `CaptureAnimator.swift` — flash + thumbnail shrink + fly-to-menubar-icon
- Refine popover layout to match SSHTunnelManager's spacing, padding, divider patterns
- Menubar status dot transitions (gray → yellow during processing → green on result)
- Improve all error/empty states with actionable copy
- First-run onboarding: detect no API keys configured, guide user to settings
- README with setup instructions

**Done when:** the app feels cohesive, transitions are smooth, error recovery is clear, a new user can set it up from README alone.

### Milestone 6 — Expansion (post-v1)

These are real features from the original requirements, built after the core is solid:

- Additional LLM providers (Anthropic, Gemini) + provider selector in settings
- Language profiles (named presets: "CIS/Baltic Media", "Eastern Europe Work") with quick-switch from menubar
- Lightweight capture history (last N results, persisted)
- EasyOCR integration (requires solving Python packaging, model bundling, codesigning)
- Confidence threshold visualization
- Image preprocessing (contrast enhancement before OCR)
- Sound effects and notification options
- Additional result presentation modes
