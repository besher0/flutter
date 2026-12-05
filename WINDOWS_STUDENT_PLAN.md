# Windows student version — plan (started 2026-11-22)

Decisions by the owner:
- Files get the same protection as videos, on Windows **and** phones (edge gateway + short session).
- Downloaded PDFs are encrypted on every platform (phones too; old plain downloads are encrypted on next start).
- PDF notes (pen / highlighter / eraser / colours / undo) are a separate encrypted notes file per student and file, drawn over the page; the PDF itself never changes.
- Guest browsing comes back on Windows.
- A student may use one phone **and** one Windows PC; a second phone or a second PC is refused.
- Windows has **no videos** at all: lessons show files and quizzes only (a desktop-only lesson request, no video data fetched).

## Status (2026-11-22)
- Phase 1 DONE (backend branch `feat/windows-student`, uncommitted; 436 tests pass):
  device slots, video refusal on PCs, `GET lectures/:id/desktop-details`, file access sessions
  (`POST lectures/files/:fileId/access-session`, `internal/file-edge/authorize`, table FileAccessSession,
  flag FILE_EDGE_GATEWAY_ENABLED off by default), edge script `/files/<id>` (storage key in the edge env),
  admin reset frees both slots and revokes file sessions. Rollout steps in infra/bunny-video-edge/README.md.
- Phase 3 DONE (flutter, uncommitted): runner `windows_security.cpp` (MachineGuid, WDA_EXCLUDEFROMCAPTURE,
  display paths / remote session, WM_DISPLAYCHANGE), `lib/core/security/windows_security.dart`
  (`WindowsContentGuard` at the app root: protects everyone but a signed-in teacher, covers the app while
  an extra display or remote session is active), login id `windows_<hash of MachineGuid>`, Windows guest id
  = the same per-PC id. Verified live: id `windows_…`, a real screen capture skips the window when protected,
  display state 1/false. Not testable here: a real second screen.
- Phase 2 DONE (flutter, uncommitted; verified live on Windows with a local PDF: encrypt 113 KB in
  107 ms, decrypt 24 ms, pen/highlighter/undo/redo, notes reload encrypted after restart, page bar,
  zoom. Not checked: a real lecture PDF through the gateway (no PDFs on the test course, backend not
  deployed) and the phone migration on a device): files keyed by `FileElement.downloadKey` (`file:<id>`),
  `FileAccessService` (session; falls back to the stored link while the server has no sessions),
  `SecureFileStore` (CSF1 + nonce + ChaCha20, key per device in secure storage, chunk-at-offset writes,
  decrypt in an isolate), `_downloadSecureFile` in DownloadingMediaBloc (no plain bytes on disk, resumes),
  `MigrateLectureFileDownloads` (re-key + encrypt old plain PDFs on start), reader `LectureViewer`
  (memory only, zoom, page bar, go-to page, notes toolbar) + `pdf_notes.dart` (strokes in page fractions,
  undo/redo, eraser, encrypted `secure_notes/<account>/<fileId>.cnote`).
- Phase 4 DONE (flutter, uncommitted; checked live on Windows as a guest with in-memory settings):
  login offers sign-up + guest (teacher form by a 5 s hold, cancelled on drag-off), sign-up and the
  guest form framed for desktop, the "student unavailable" page and route removed, brand panel for both
  roles. `StudentDesktopShell` + `DesktopSidebarFrame` for students/guests (sections, drawer items,
  theme, sign in/out, version). `LessonContentPolicy`: lesson request `desktop-details` (verified: 404
  on the current server → falls back to `details` with videos dropped), two lesson tabs (files, quizzes),
  no video/duration chips or studied marks; lessons grid (`LectureGrid`), downloads grid, banner capped
  at 760 px. Not checked live: a signed-in student (needs the new server first: the old one would bind
  the PC as the phone), a lesson with PDF files, offline start (`/downloads`) on Windows.
- Next: deploy the backend (`feat/windows-student`), then a signed-in student check.

## Phase 1 — backend (`coursaty/`, branch from origin/main)
1. Device slots: `loginDeviceId` stays the phone slot; new `loginDesktopDeviceId` + `loginDesktopDeviceBoundAt`
   for ids starting with `windows_`. Login, registration, the JWT check, admin reset and the auth response
   (strip the new fields) follow the slot of the id.
2. Video sessions refused for desktop device ids.
3. `GET lectures/:id/desktop-details`: lecture, files, questions; videos never read.
4. File access sessions (`FileAccessSession` table) — `POST lectures/files/:fileId/access-session`:
   same access rules as the lesson; with `FILE_EDGE_GATEWAY_ENABLED` on → gateway URL `/files/<fileId>`
   + token in `X-Coursaty-Playback-Session`; off → the stored URL (rollout).
   Lesson details stop sending `fileUrl` when the gateway is on.
5. Edge script: `/files/<fileId>` → backend authorize (kind `file`) → signed origin URL on a private
   pull zone with token auth. Bunny setup steps written for the owner.

## Phase 2 — Flutter, all platforms
6. Files through access sessions (view online + download).
7. Encrypted PDF downloads (fast cipher, key per device in secure storage), decrypt to memory only
   (`PdfDocument.openData`), «جارٍ تجهيز الملف…» while decrypting; migrate old plain downloads.
8. Pro PDF reader: zoom, page navigation, thumbnails/search where possible, notes layer saved encrypted.

## Phase 3 — Windows native
9. Stable Windows device id (`windows_` + hash of MachineGuid).
10. Screen protection: `SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)` for students; hide content while
    an extra display (extend / duplicate / wireless) or a remote session is active.

## Phase 4 — Windows student UI
11. Sign-up back (student; teacher by 5 s hold), guest back, the "student unavailable" gate removed.
12. Student desktop shell like the teacher's (sidebar, account card, sections) and desktop layouts.
13. No videos anywhere on Windows (lesson tabs: files + quizzes; no video chips/counts).
14. Offline mode on Windows: downloads (files only), downloaded course / lesson pages.
