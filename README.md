# OCR Translator

Press **Command–Shift–O** to capture a screen region. Click the scope icon in the menu bar for results and settings; right-click it for Settings and Quit.

If the menu bar icon is hidden, open `/Applications/OCRTranslator.app` again from Finder or Spotlight. Reopening brings up the app window with Settings and a Quit button, even while the app is already running. If you use Thaw, check **Thaw Settings → Layout** and move **OCR Translator** from **Hidden** to **Visible** to keep its icon in the menu bar.

In **Settings → Translation**, enter an OpenAI-compatible **API Base URL** (including its version prefix, such as `https://api.openai.com/v1`), **Model ID**, and **API Key**, then click **Save Provider**. The app uses the Chat Completions endpoint. Full URLs ending in `/chat/completions` also work. Use HTTPS for remote providers; local servers can use `http://localhost:port/v1` without a key. Keys are stored separately for each API root; returning to a previous root reuses its saved key. Existing OpenAI credentials remain available. The blank key field preserves a saved key; **Clear Key** deletes the key for the endpoint shown.

Only the saved provider is active. Model IDs must be supported by that provider's Chat Completions API. Providers requiring a different API protocol or custom authentication headers need an adapter.

Run `./tests/check.sh` for isolated request and configuration checks (no real credentials or paid API calls).

Build with `xcodebuild -project OCRTranslator.xcodeproj -scheme OCRTranslator -configuration Debug -derivedDataPath /tmp/ocr-translator-build CODE_SIGN_IDENTITY=- build`.
