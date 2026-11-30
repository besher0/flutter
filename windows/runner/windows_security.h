#ifndef RUNNER_WINDOWS_SECURITY_H_
#define RUNNER_WINDOWS_SECURITY_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Student content protection on Windows, on the "coursaty/windows_security"
// channel (see lib/core/security/windows_security.dart):
// - getMachineId: Windows' MachineGuid, the base of the PC's login device id
//   (it survives reinstalling the app);
// - setCaptureProtection(bool): the window shows blank in every screenshot,
//   recording and screen share (WDA_EXCLUDEFROMCAPTURE; WDA_MONITOR, a black
//   window, on Windows older than 10 2004);
// - getDisplayState: how many displays show the desktop (a second screen,
//   projector or wireless display, extended or duplicated) and whether this
//   is a remote session; "displayChanged" is sent to Dart when it changes.
class WindowsSecurity {
 public:
  WindowsSecurity(flutter::BinaryMessenger* messenger, HWND window);

  // WM_DISPLAYCHANGE: a display was added, removed or switched mode.
  void OnDisplayChanged();

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  HWND window_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_WINDOWS_SECURITY_H_
