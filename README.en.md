# Greeting Assistant

> From a job-posting screenshot to an opening message worth reading.

[中文](README.md) · [English](README.en.md)

![Flutter](https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12%2B-0175C2?logo=dart&logoColor=white)
![License](https://img.shields.io/badge/license-MIT-22c55e)

Greeting Assistant is a local-first toolkit for job-search communication. It extracts job requirements from screenshots or web pages, combines them with a resume, style, and system prompt, and calls any OpenAI-compatible model to generate two personalized opening messages.

It is not an auto-application bot. It does not log in to recruiting platforms, click “Start chat,” submit applications, or send messages in bulk. The final message always remains under human control.

## Product entry points

| Version | Status | Best for | Directory |
| --- | --- | --- | --- |
| Android | 2.0.2+4 | Shared screenshots, floating-ball capture, long screenshots, on-device OCR | [apps/android](apps/android/) |
| iPhone | 2.0.0+2 | Multi-image photo import, system Share Extension, Vision OCR | [apps/ios](apps/ios/) |
| Chrome extension | 0.1.0 | Reading the current recruiting page in a Side Panel | [extensions/chrome](extensions/chrome/) |

## The problem it solves

The difficult part of an initial recruiting message is rarely writing a sentence. It is:

1. identifying the few requirements that matter in a long screenshot or web page;
2. choosing the one or two strongest pieces of evidence from a resume;
3. making the first 20 characters informative enough to earn a click.

Greeting Assistant connects those steps:

~~~mermaid
flowchart LR
    A[Job screenshot or recruiting page] --> B[On-device OCR / page capture]
    B --> C[Human review and correction]
    C --> D[Select resume and prompt]
    D --> E[User-configured OpenAI-compatible API]
    E --> F[Generate two distinct versions]
    F --> G[Review · copy · send manually]
~~~

## Core capabilities

### Android: screenshot-to-message workflow

- Import one or more screenshots through Android sharing or the photo picker.
- Run Chinese OCR locally with Google ML Kit and allow manual correction.
- Use a floating ball for current-screen capture and user-controlled long screenshots, sampling up to 20 screens.
- Remove duplicated lines between adjacent screenshots before sending the JD to the model.
- Manage multiple resumes and import TXT, Markdown, and text-based PDF files.
- Generate two clearly different drafts, copy them separately, regenerate, or apply quick refinements such as “shorter” and “more formal.”
- Store history, styles, system prompts, and recent-resume state locally.

### iPhone: platform-native sharing and OCR

- Select one or up to ten consecutive job screenshots from Photos.
- Run Chinese and English OCR on-device with Apple Vision and merge overlapping lines.
- Import screenshots directly from a recruiting app through the system Share Extension.
- Use an iOS-style interface with dark mode, local resumes, and local prompt management.
- iOS does not provide an Android-style cross-app floating ball; the equivalent workflow uses system sharing and the photo picker.

### Chrome: recruiting page Side Panel

- Read the current tab’s title, URL, and body only after the user clicks “Read current page.”
- Import TXT, Markdown, DOCX, and text-based PDF resumes with local extraction.
- Manage prompts, generation history, and provider settings.
- Copy or retry results; never auto-fill, auto-apply, or auto-send.

## Screenshots

<p align="center">
  <img src="docs/screenshots/test_artifacts/v3_builtin_key/07_real_generation_success.png" alt="Android generation result" width="260">
  <img src="apps/ios/previews/ios_generate.png" alt="iPhone generation home" width="260">
  <img src="docs/screenshots/test_artifacts/v2_ui_redesign/07_templates.png" alt="Android prompt management" width="260">
</p>

Additional acceptance screenshots and interaction evidence are available in [docs/screenshots](docs/screenshots/). The job posts, companies, and resumes shown in the screenshots are test data; public repositories should never contain real resumes, job screenshots, or recruiting conversations.

## Architecture

~~~text
greeting-assistant/
├── apps/
│   ├── android/                 # Android Flutter app + Kotlin capture service
│   └── ios/                     # Independent iOS Flutter app + Vision OCR + Share Extension
├── extensions/
│   └── chrome/                  # Chrome Manifest V3 Side Panel, no npm dependency
├── docs/
│   ├── architecture/            # Product and technical plans
│   ├── development/             # Development notes and historical instructions
│   ├── release-notes/           # Version notes
│   └── screenshots/             # Test and interface evidence
├── scripts/
│   └── check-public-repo.sh     # Pre-publication credential scan
├── .env.example                 # Safe local configuration template
├── build_apk.sh                 # Android local/public build entry point
├── SECURITY.md                  # Credential and public-build policy
└── LICENSE
~~~

Shared design principles:

- **Local-first**: resumes, history, prompts, and provider settings stay on the device or browser by default.
- **BYOK**: users choose a provider and supply their own API key; this project has no intermediary server.
- **OpenAI-compatible API**: the examples use DeepSeek, but providers exposing POST /chat/completions can generally be configured.
- **Human confirmation**: OCR and model results are editable, and sending remains a manual action.
- **Least privilege**: cross-app capture, system sharing, and page reading are guarded by platform permissions.

## Security and credentials

Local development configuration belongs in .env at the repository root. The file is excluded by .gitignore:

~~~bash
cp .env.example .env
# Fill in LLM_API_KEY / LLM_BASE_URL / LLM_MODEL locally. Do not commit .env.
~~~

Local build scripts read .env and pass the values through Flutter --dart-define:

~~~bash
./build_apk.sh
~~~

Compile-time injection is not a secure key vault. A key embedded in an APK or IPA can theoretically be extracted. Public source code and GitHub Release assets should use keyless builds:

~~~bash
PUBLIC_BUILD=1 ./build_apk.sh --release
cd apps/ios && PUBLIC_BUILD=1 ./build_ios.sh
~~~

Public builds require the user to enter a key in the app settings. The Chrome extension always asks for a key locally. See [SECURITY.md](SECURITY.md) for the complete policy.

Before publishing, run:

~~~bash
./scripts/check-public-repo.sh
git status --short
git diff --cached --check
~~~

Any key that has entered Git history, screenshots, logs, or a distributed binary should be revoked and regenerated at the provider. Deleting the current file is not sufficient.

## Quick start

### Requirements

- Flutter stable and Dart 3.12+
- Android: Android Studio, Android SDK, JDK 17; a physical device or emulator for the floating-ball workflow
- iOS: macOS, full Xcode, and an Apple Developer Team for device installation or IPA export
- Chrome extension: Chrome with Developer mode enabled

### Android

~~~bash
cd apps/android
flutter pub get
flutter run
~~~

Or build an APK from the repository root:

~~~bash
./build_apk.sh
PUBLIC_BUILD=1 ./build_apk.sh --release
~~~

### iPhone

~~~bash
cd apps/ios
flutter pub get
dart analyze
flutter test
./build_ios.sh
~~~

For device installation or IPA export, open ios/Runner.xcworkspace in Xcode and configure a signing Team.

### Chrome extension

Open chrome://extensions, enable Developer mode, choose “Load unpacked,” and select extensions/chrome/.

Enter a Base URL, API key, and model in the extension settings, then open a recruiting page and click “Read current page.”

## If you are an Agent

Treat this project as a job-understanding and communication-drafting tool, not as an application bot:

1. Extract the role, core responsibilities, hard requirements, and bonus points from the screenshot or page.
2. Check the OCR or page-capture result and request human correction when text is missing, duplicated, or out of order.
3. Match requirements only to explicit evidence in the resume: real years, technologies, domains, and measurable outcomes.
4. Produce two distinct drafts: one focused on the strongest hard match, and another focused on a related achievement or business understanding.
5. Optimize the first 20 characters and avoid low-information openings such as “Hello” or “I am very interested in this position.”
6. Check for fabricated experience, exaggerated claims, unnecessary personal data, and unwanted explanations.
7. Hand the drafts to a human for approval. Never log in, submit, or send automatically.

The core Agent principle is: extract evidence first, then write. A truthful partial match is better than an invented perfect match.

## If you are a human

1. Prepare a sanitized resume and remove identity numbers, addresses, and unrelated sensitive data.
2. Configure a provider and confirm its pricing and data-handling policy.
3. Share a screenshot, import it from Photos, or read the current recruiting page in Chrome.
4. Correct OCR output, especially role names, technologies, numbers, and company names.
5. Select a resume, style, and system prompt, then generate two candidate drafts.
6. Verify every claim against the original JD and resume; remove inaccurate, exaggerated, or unnatural wording.
7. Copy the final version and send it manually after checking the recipient, role, and message.

Humans own factual judgment, privacy judgment, and the final send. The model organizes information and proposes wording.

## Model and data flow

The apps send requests directly from the client to the configured provider; they do not route requests through a project server. A typical request may contain:

- the user-reviewed job description;
- the selected resume;
- the selected system prompt and style;
- optional task-specific instructions.

Users are responsible for provider costs and data policies. Local storage does not mean that content sent to a model remains on the device; the boundary is defined by the selected provider.

## Known limitations

- Android MediaProjection authorization is controlled by the operating system and may need confirmation after an app-process restart.
- Apps using FLAG_SECURE may block screenshots; the project cannot bypass this system behavior.
- OCR can produce errors, so every JD field remains editable.
- Scanned/image-only PDFs do not have a uniform cross-platform OCR import path; screenshots or pasted text are recommended.
- iOS Share Extension requires correct App Group and signing configuration for a physical device.
- Protected Chrome pages cannot be read, and cross-origin reading may require optional user-granted permissions.

## Development and testing

Android:

~~~bash
cd apps/android
dart analyze
flutter test
~~~

iOS:

~~~bash
cd apps/ios
dart analyze
flutter test
~~~

Chrome:

~~~bash
cd extensions/chrome
node --check service_worker.js
node --check sidepanel.js
python3 -m json.tool manifest.json >/dev/null
~~~

Version notes are in [docs/release-notes](docs/release-notes/). Product and extension plans are in [docs/architecture](docs/architecture/) and [extensions/chrome/PLAN.md](extensions/chrome/PLAN.md).

## Release policy

The source repository contains reproducible source, configuration templates, documentation, and selected interface evidence. APKs, IPAs, simulator .app.zip files, and source archives should be distributed as GitHub Release assets rather than committed to Git history:

1. Build with PUBLIC_BUILD=1 so no private key is embedded.
2. Verify package names, versions, startup flow, and signing state.
3. Upload binaries as Release assets.
4. Document the platform, version, signature state, and setup requirements in the Release notes.

Local temporary artifacts belong in the ignored release-assets/ directory.

## Contributing

Issues and pull requests are welcome. New features should document:

- the use case and permission impact;
- Android / iOS / Chrome platform differences;
- whether resumes, job content, or keys can enter logs;
- reproducible test steps and sanitized screenshots.

Do not commit real resumes, recruiting conversations, API keys, signing certificates, provisioning profiles, or production data.

## License

This project is released under the [MIT License](LICENSE). Third-party dependencies remain subject to their own licenses.
