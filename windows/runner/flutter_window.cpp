#include "flutter_window.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

// True when the app runs as administrator ("Run as administrator").
bool IsProcessElevated() {
  HANDLE token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return false;
  }
  TOKEN_ELEVATION elevation{};
  DWORD size = 0;
  const bool ok = GetTokenInformation(token, TokenElevation, &elevation,
                                      sizeof(elevation), &size);
  CloseHandle(token);
  return ok && elevation.TokenIsElevated != 0;
}

std::string ToUtf8(const std::wstring& wide) {
  if (wide.empty()) return std::string();
  const int size = WideCharToMultiByte(CP_UTF8, 0, wide.data(),
                                       static_cast<int>(wide.size()), nullptr,
                                       0, nullptr, nullptr);
  std::string utf8(size, '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide.data(), static_cast<int>(wide.size()),
                      utf8.data(), size, nullptr, nullptr);
  return utf8;
}

}  // namespace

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
  SetChildContent(flutter_controller_->view()->GetNativeWindow());
  EnableElevatedFileDrop();
  security_ = std::make_unique<WindowsSecurity>(
      flutter_controller_->engine()->messenger(), GetHandle());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

// Drag and drop from the Windows explorer (desktop_drop) uses OLE, which
// Windows blocks between a normal-user explorer and an app running as
// administrator. In that case only, the view's OLE target is removed and the
// older WM_DROPFILES drop is accepted on this window instead (allowed through
// the message filter); a drop is passed to Dart on the plugin's own channel,
// as "entered" + "performOperation", so the drop zones work unchanged. There
// is no hover highlight in that mode: Windows reports the file only on drop.
void FlutterWindow::EnableElevatedFileDrop() {
  if (!IsProcessElevated()) return;
  HWND view = flutter_controller_->view()->GetNativeWindow();
  RevokeDragDrop(view);
  HWND window = GetHandle();
  DragAcceptFiles(window, TRUE);
  ChangeWindowMessageFilterEx(window, WM_DROPFILES, MSGFLT_ALLOW, nullptr);
  ChangeWindowMessageFilterEx(window, WM_COPYDATA, MSGFLT_ALLOW, nullptr);
  ChangeWindowMessageFilterEx(window, 0x0049 /* WM_COPYGLOBALDATA */,
                              MSGFLT_ALLOW, nullptr);
  drop_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "desktop_drop",
          &flutter::StandardMethodCodec::GetInstance());
}

void FlutterWindow::OnDropFiles(HDROP drop) {
  POINT point{};
  // Client coordinates of this window, where the Flutter view starts at 0,0
  // (physical pixels, as the plugin sends them).
  DragQueryPoint(drop, &point);
  flutter::EncodableList paths;
  const UINT count = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
  for (UINT i = 0; i < count; i++) {
    const UINT length = DragQueryFileW(drop, i, nullptr, 0);
    std::wstring path(length, L'\0');
    DragQueryFileW(drop, i, path.data(), length + 1);
    paths.push_back(flutter::EncodableValue(ToUtf8(path)));
  }
  DragFinish(drop);
  if (!drop_channel_ || paths.empty()) return;
  drop_channel_->InvokeMethod(
      "entered",
      std::make_unique<flutter::EncodableValue>(flutter::EncodableList{
          flutter::EncodableValue(static_cast<double>(point.x)),
          flutter::EncodableValue(static_cast<double>(point.y))}));
  drop_channel_->InvokeMethod(
      "performOperation", std::make_unique<flutter::EncodableValue>(paths));
}

void FlutterWindow::OnDestroy() {
  drop_channel_ = nullptr;
  security_ = nullptr;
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
    case WM_DISPLAYCHANGE:
      // A screen or projector was connected, removed or switched mode.
      if (security_) security_->OnDisplayChanged();
      break;
    case WM_DROPFILES:
      OnDropFiles(reinterpret_cast<HDROP>(wparam));
      return 0;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
