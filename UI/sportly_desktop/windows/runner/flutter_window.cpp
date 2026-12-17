#include "flutter_window.h"

#include <optional>
#include <commdlg.h>
#include <shellapi.h>
#pragma comment(lib, "Shell32.lib")
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include "utils.h"
#pragma comment(lib, "Comdlg32.lib")

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  flutter::MethodChannel<flutter::EncodableValue> images(
      flutter_controller_->engine()->messenger(), "sportly/images",
      &flutter::StandardMethodCodec::GetInstance());
  images.SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() != "select") {
      result->NotImplemented();
      return;
    }
    wchar_t path[32768] = {};
    OPENFILENAMEW dialog = {};
    dialog.lStructSize = sizeof(dialog);
    dialog.hwndOwner = GetHandle();
    dialog.lpstrFilter = L"JPEG / PNG\0*.jpg;*.jpeg;*.png\0";
    dialog.lpstrFile = path;
    dialog.nMaxFile = 32768;
    dialog.Flags = OFN_FILEMUSTEXIST | OFN_NOCHANGEDIR | OFN_PATHMUSTEXIST;
    if (GetOpenFileNameW(&dialog)) {
      result->Success(flutter::EncodableValue(Utf8FromUtf16(path)));
    } else if (CommDlgExtendedError()) {
      result->Error("picker", "Neuspjelo otvaranje dijaloga.");
    } else {
      result->Success();
    }
  });
  flutter::MethodChannel<flutter::EncodableValue> reports(
      flutter_controller_->engine()->messenger(), "sportly/reports",
      &flutter::StandardMethodCodec::GetInstance());
  reports.SetMethodCallHandler([this](const auto& call, auto result) {
    const auto* value = std::get_if<std::string>(call.arguments());
    wchar_t path[32768] = {};
    if (!value || !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS,
                                         value->c_str(), -1, path, 32768)) {
      result->Error("path", "Invalid path");
      return;
    }
    if (call.method_name() == "save") {
      OPENFILENAMEW dialog = {};
      dialog.lStructSize = sizeof(dialog);
      dialog.hwndOwner = GetHandle();
      dialog.lpstrFilter = L"PDF dokument\0*.pdf\0";
      dialog.lpstrDefExt = L"pdf";
      dialog.lpstrFile = path;
      dialog.nMaxFile = 32768;
      dialog.Flags = OFN_OVERWRITEPROMPT | OFN_NOCHANGEDIR | OFN_PATHMUSTEXIST;
      if (GetSaveFileNameW(&dialog)) {
        result->Success(flutter::EncodableValue(Utf8FromUtf16(path)));
      } else if (CommDlgExtendedError()) {
        result->Error("save", "Save dialog unavailable");
      } else {
        result->Success();
      }
    } else if (call.method_name() == "open") {
      const auto* extension = wcsrchr(path, L'.');
      if (!extension || _wcsicmp(extension, L".pdf") != 0 ||
          reinterpret_cast<INT_PTR>(ShellExecuteW(GetHandle(), L"open", path,
              nullptr, nullptr, SW_SHOWNORMAL)) <= 32) {
        result->Error("open", "PDF viewer unavailable");
      } else {
        result->Success();
      }
    } else {
      result->NotImplemented();
    }
  });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
