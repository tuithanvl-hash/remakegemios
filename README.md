# GeminiClient (Native iOS C++ App -> `.ipa`)

Ứng dụng iOS native thuần (không WebView, không HTML, không mở Safari):
- **Core C++17 (`src/GeminiClientCore.hpp`, `src/GeminiClientCore.cpp`)**: quản lý hội thoại, tệp/ảnh đính kèm, Base64, escape JSON, build endpoint & payload REST API Gemini, parse phản hồi.
- **Native UIKit iOS (`src/GeminiApp.mm`)**: giao diện native trên iPhone/iPad (nút `+` kẹp nhiều ảnh/tệp, chọn model, nhập API key, gọi `NSURLSession`).
- **GitHub Actions (`.github/workflows/build-ipa.yml`)**: tự động build trên runner `macos-14` với iOS SDK và xuất ra artifact **`GeminiClient.ipa`** để tải về cài qua Sideloadly / ESign / TrollStore.
