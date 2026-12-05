#include "windows_security.h"

#include <flutter/standard_method_codec.h>

#include <string>
#include <vector>

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

namespace {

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

// HKLM\SOFTWARE\Microsoft\Cryptography\MachineGuid (64-bit view), or "".
std::string ReadMachineGuid() {
  wchar_t buffer[128] = {};
  DWORD size = sizeof(buffer);
  const LSTATUS status = RegGetValueW(
      HKEY_LOCAL_MACHINE, L"SOFTWARE\\Microsoft\\Cryptography", L"MachineGuid",
      RRF_RT_REG_SZ | RRF_SUBKEY_WOW6464KEY, nullptr, buffer, &size);
  if (status != ERROR_SUCCESS) return std::string();
  return ToUtf8(buffer);
}

// Active display paths: 1 normally; 2 or more while a second screen,
// projector or wireless display is connected (extended or duplicated: each
// target is its own path). -1 when Windows does not answer.
int ActiveDisplayPaths() {
  UINT32 paths = 0;
  UINT32 modes = 0;
  if (GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, &paths, &modes) !=
      ERROR_SUCCESS) {
    return -1;
  }
  std::vector<DISPLAYCONFIG_PATH_INFO> path_info(paths);
  std::vector<DISPLAYCONFIG_MODE_INFO> mode_info(modes);
  if (QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, &paths, path_info.data(),
                         &modes, mode_info.data(), nullptr) != ERROR_SUCCESS) {
    return -1;
  }
  return static_cast<int>(paths);
}

flutter::EncodableValue DisplayState() {
  flutter::EncodableMap state;
  state[flutter::EncodableValue("activeDisplays")] =
      flutter::EncodableValue(ActiveDisplayPaths());
  state[flutter::EncodableValue("monitors")] =
      flutter::EncodableValue(GetSystemMetrics(SM_CMONITORS));
  state[flutter::EncodableValue("remoteSession")] =
      flutter::EncodableValue(GetSystemMetrics(SM_REMOTESESSION) != 0);
  return flutter::EncodableValue(state);
}

}  // namespace

WindowsSecurity::WindowsSecurity(flutter::BinaryMessenger* messenger,
                                 HWND window)
    : window_(window) {
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "coursaty/windows_security",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        HandleMethodCall(call, std::move(result));
      });
}

void WindowsSecurity::OnDisplayChanged() {
  if (!channel_) return;
  channel_->InvokeMethod("displayChanged",
                         std::make_unique<flutter::EncodableValue>(
                             DisplayState()));
}

void WindowsSecurity::HandleMethodCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  if (method == "getMachineId") {
    result->Success(flutter::EncodableValue(ReadMachineGuid()));
    return;
  }
  if (method == "getDisplayState") {
    result->Success(DisplayState());
    return;
  }
  if (method == "setCaptureProtection") {
    const auto* on = std::get_if<bool>(call.arguments());
    const bool protect = on != nullptr && *on;
    std::string mode = "none";
    if (protect) {
      // Blank in captures, still visible on the screen (Windows 10 2004+).
      if (SetWindowDisplayAffinity(window_, WDA_EXCLUDEFROMCAPTURE)) {
        mode = "exclude";
      } else if (SetWindowDisplayAffinity(window_, WDA_MONITOR)) {
        // Older Windows: the window shows black in captures instead.
        mode = "monitor";
      } else {
        mode = "failed";
      }
    } else {
      SetWindowDisplayAffinity(window_, WDA_NONE);
    }
    result->Success(flutter::EncodableValue(mode));
    return;
  }
  result->NotImplemented();
}
