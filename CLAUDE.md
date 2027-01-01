# Coursaty Student & Teacher App — project context

> Written 2026-10-17 from the actual code, corrected the same day after a full review of the three
> projects. Facts marked **(verified live)** were confirmed against the real backend. Everything else
> describes code that can change — check the code before relying on a specific line.

## What this is

`coursaty_student_and_teacher` is the **end-user** Flutter app of Coursaty, an Arabic (RTL) e-learning
platform for Syrian universities. **One binary, two roles:**

- **Student:** browses their college/year content (subjects, programs, teachers), subscribes to courses
  with an activation code, watches lectures (videos with resolutions, files, MCQ questions), downloads
  content for offline use, rates courses, likes teachers.
- **Teacher:** creates and manages courses, lectures, videos (resumable upload), files and questions,
  sees revenue/withdrawals, sends notifications, manages affiliations (college/department).

**Workspace layout** (`C:\Users\Mahmoud\Desktop\coursaty modified\`): `coursaty/` = NestJS + Prisma
backend (GitHub `besher0/coursaty`, deploy branch `main`), `coursaty_a/` = admin dashboard (same
backend), `flutter/` = this app. This app is the **design/source-of-truth reference** that the admin
app copies from (cards, chips, players, response shapes).

Scale: ~334 Dart files, ~42.5k lines under `lib/`.

## Repo facts

- Git repo, remote `github.com/besher0/flutter`, working branch **`fix/video-security-integration`**
  (plus `main`), version `2.1.0+6`. Releases are distributed outside Google Play too
  (`RELEASING_OUTSIDE_PLAY.md`).
- Toolchain (2026-12-04): **Flutter 3.50.1 / Dart 3.14.0**, Gradle wrapper **9.9.3**, Android Gradle
  Plugin **9.3.1**, Kotlin **2.4.20**, `compileSdk 37`. `pubspec.lock` needs this SDK.
- `flutter analyze`: keep errors at 0; don't mass-fix the pre-existing infos/warnings.
- **Tests exist** under `test/` (`core/`, `app/`, `features/…`, `fixtures/device_proof_contract.json`):
  `/v2` routing + device header, revenue models/widgets, screen-capture policy, downloads expiry,
  resumable upload, subscriptions. Run `flutter test` (or a single file) before finishing.
  `test/flutter_test_config.dart` loads Cairo (bundled in `assets/google_fonts/`) before every file:
  since Flutter 3.50 a font that loads in the middle of a widget test fails it («An animation is
  still running…»). It starts the test binding, whose HTTP mock answers 400: a test that needs real
  local connections sets `HttpOverrides.global = null` in `setUpAll`.

## Stack

- Dart SDK `^3.11.1`, Flutter, Material 3, `MaterialApp.router`
- **State:** `flutter_bloc` 9 + `hydrated_bloc` (persisted `AppBloc`), `bloc_concurrency`, `stream_transform`
- **DI:** `get_it` + **`injectable` with code generation** (`lib/core/di/di_container.dart` and the
  generated `di_container.config.dart`). ⚠️ Adding an `@injectable` class or a new constructor
  parameter requires `dart run build_runner build --delete-conflicting-outputs`. To avoid codegen,
  add a *method* to an existing injected class and resolve inline with `GetIt.I<X>()` — that is already
  the pattern inside `AppBloc`.
- **Routing:** `go_router` 17 — `lib/core/routes/router.dart` (tree) + `router_config.dart`
  (`_ApplicationRoutes` holds every path string). Deep links via `app_links`.
- **HTTP:** `dio`, but calls go through a small client abstraction (below), not raw `dio` in features
- **Errors:** `dartz` `Either<Failure, T>` + `HandlingExceptionRequest` mixin (`core/api/handling_exception.dart`)
- **Storage:** `shared_preferences` behind `PrefsRepository` (keys are obfuscated strings in
  `core/common/constant/configuration/prefs_key.dart`), `flutter_cache_manager`
- **Push:** `firebase_core` + `firebase_messaging` (`lib/services/notification_service/`)
- **Media:** `better_player_plus`, `pdfrx`, `get_thumbnail_video`, `tusc` (resumable/TUS video upload)
- **i18n:** `easy_localization` with `assets/languages/`
- **Sizing:** `flutter_screenutil`, `kDesignSize = Size(375, 812)` — `.r/.h/.w/.sp` are used throughout
  (unlike the admin app, which uses its own context extensions)
- **Fonts:** `google_fonts` (Cairo)
- **Security / anti-tamper:** `no_screenshot` (screenshots off app-wide), `root_checker_plus`,
  `device_safety_info`, simulator detection, and an NTP check
  (`services/network_time_protocol_service.dart`) that routes to `fraud_date_page.dart` when the device
  clock is faked. Dedicated gate pages at `lib/`: `blocked_account_page.dart`, `outdated_app.dart`,
  `the_device_is_rooted_page.dart`, `application_run_in_simulator_page.dart`.

## Startup

`lib/main.dart`: Firebase init → `HydratedBloc.storage` → `Future.wait([EasyLocalization.ensureInitialized(),
configureDependencies(), NotificationProcess.init(), DeviceInfoService.init()])` → date-fraud check →
`runApp(CoursatyApp())`. `lib/coursaty_app.dart` wraps `ScreenUtilInit` → `LocalizationService` →
`ServiceProvider` (global bloc providers) → `MaterialApp.router` with `AppTheme.light/dark` chosen from
`AppBloc.state.isThemeLight`, and `textScaler: TextScaler.noScaling`.

Test accounts are noted in a comment at the top of `main.dart` (student / teacher phones).

## Architecture

Per feature under `lib/features/<feature>/`: `data/{model,source,repository}`,
`domain/{repository,use_case}`, `presentation/{bloc,pages|screens,widgets}`.

Top level also has: `lib/app/widgets/` (shared dialogs, players, text fields, chips),
`lib/app/blocs/sensitive_connectivity/`, `lib/core/`, `lib/services/`.

### The request pattern (important — not plain dio)

`core/api/`:
- `base_api.dart` — `BaseApi<T>`: pulls the bearer token from `GetIt.I<PrefsRepository>().token`, adds a
  `User-Agent`, exposes `client` (`GetIt.I<Dio>()`) and `options`.
  ⚠️ The token goes in that request's `options` only, never into the shared Dio's defaults: it
  used to stay there after sign-out (guest requests got 401 until a restart) and went with file
  downloads to the CDN. Direct `GetIt.I<Dio>()` calls (file fetches) therefore carry no app token.
- `client_config.dart` — `RequestConfig<T>{endpoint, response, queryParameters, data, timeouts}` and
  `ResponseValue<T>{fromJson | returnValueOnSuccess}` (exactly one must be non-null).
- `methods/get.dart`, `methods/post.dart`, … — `GetClient<T>` / `PostClient<T>`, constructed with a
  `serverName` + `requestPrams`, then **called like a function**.
- `detect_server.dart` — `enum ServerName { master, bunny }`; base URI/token per server.
  Master API paths are prefixed with **`/v2`** (`MasterUrlRoutes.apiPath`, `apiPathFor`); a
  `DeviceHeaderInterceptor` sends `X-Coursaty-Device` (student single-device login) to the backend
  host only. `BunnyUrlRoutes.baseUrl = 'https://video.bunnycdn.com/'` (video library / TUS upload, no
  app token).
- ⚠️ `GetClient` builds a Dart `Uri`, which **throws on non-`String` query values**. `get.dart` now
  stringifies them, but keep sending strings (`'$page'`) — an `int` year/month is what broke every
  teacher-revenue period filter except «كل الفترات».

A data source method therefore looks like:

```dart
final GetClient<CourseRatingModel> req = GetClient(
  serverName: ServerName.master,
  requestPrams: RequestConfig(
    endpoint: EndPoints.getCourseRating(id: id),
    response: ResponseValue(fromJson: (json) => CourseRatingModel.fromJson(json)),
  ),
);
return req();
```

### Endpoints

All in `core/common/constant/configuration/url_routes.dart`. Paths are composed with **String scope
extensions**: `'me/summary'.teachersScope` → `teachers/me/summary`; also `authScope`, `usersScope`,
`studentsScope`, `academicsScope`, `coursesScope`, `dashboardScope`, `interactionsScope`,
`lecturesScope`, `uploadsVideosScope`, `noScope`. Add new endpoints there, not inline in features.
Bunny endpoints live in `bunny_url_routes.dart`.

### Blocs

All feature blocs are **globally provided** in `lib/services/service_provider.dart`
(`MultiBlocProvider` of `GetIt.I<XBloc>()` for Auth, Home, Teachers, Courses, App,
CourseContentManagement, DownloadingMedia, MyDownloads, Notifications, SalesPoints, plus a locally
constructed `SensitiveConnectivityBloc`) — a new bloc must be registered there too, or
`context.read<XBloc>()` will throw.

One bloc per feature, annotated `@LazySingleton()` (so they survive navigation and are injected),
use cases are `@injectable` and extend `UseCase<T, Params>` (`core/use_case/use_case.dart`) returning
`Either<Failure, T>`. Request state uses `RequestStatus` (`core/enums/request_status.dart`).

### Pagination (this app's own pattern — predates the admin app's)

`core/models/pagination_model.dart`: `const int kPageSize = 15;`, `enum PaginationStatus
{initial, success, failure, loading}`, and `PaginationModel<T>{items, page, paginationStatus,
hasReachedMax}` with `copyWith` + `isLoading/isSuccess/...`.
State fields are `PaginationModel<X>` (e.g. `coursesOfSubject`, `teacherActiveCourses`), the bloc sends
`page`/`limit: kPageSize` and sets `hasReachedMax: returnedCount < kPageSize`, and screens trigger the
next page with

```dart
NotificationListener<ScrollNotification>(
  onNotification: (scrollInfo) {
    if (scrollInfo.metrics.pixels >= 0.7 * scrollInfo.metrics.maxScrollExtent) { /* add LoadMore event */ }
    ...
```

Note the backend added `pagination` objects to several admin endpoints on 2026-09-27 (see
BACKEND_API.md); teacher/student endpoints that already paged (`teachers/me/courses/active|expired`,
withdrawals, `dashboard/*`) are the ones this app consumes.

## Design system (what the admin app mirrors)

- `core/theme/app_colors.dart` + `app_theme.dart` (light & dark), `core/common/constant/design/constant_design.dart`
  (`kBr8/kBr10/kBr12`, `kbrCardRounded = 15.r`, `kDesignSize`, `kTextFieldHeight`…)
- `lib/app/widgets/chip_widget.dart` — `ChipWidget(iconPath, text, iconColor)`: padding 8/8, radius 11,
  `AppColors.chipBackground`, SVG icon height 12.5, text 10/w600 Cairo, color `primaryDarkActive`
- `features/courses/presentation/widgets/course_card.dart` — `width: 0.8.sw`, radius 10, padding 10/15,
  `Expanded` image, title 20/w700 ellipsis, chips in a horizontal `SingleChildScrollView`, optional footer
- Course pictures are made about 2:1 (the course page shows them 375×180). Cards keep that ratio
  (2026-12-30): `CourseCard.heightForWidth(width)` gives the height whose cover is
  `CourseCard.coverAspect`; the teacher's «كورساتي» uses it for the phone row and, through
  `AdaptiveCardRow.cardHeightForWidth`, for the desktop grid (a fixed height made the stretched
  cards' covers thin strips). «اشتراكاتي»'s `SubscriptionCourseCard` has a 2:1 `AspectRatio` cover
  and no fixed height (it was an 83 high strip).
- `features/home/presentation/widgets/subject_card.dart` — height 110, image 157×83 radius 12,
  title 16/w700, horizontally scrolling chips (semester / year / teacher)
- Shared dialogs & players in `lib/app/widgets/`: `my_video_widget_better_player.dart`,
  `video_quality_dialog.dart` / `pick_resolution_dialog.dart`, `activate_code_dialog.dart`,
  `subscribe_to_course.dart`, `paid_content_dialog.dart`, `you_are_guest_dialog.dart`,
  `question_info_dialog.dart`, `zoomable_image.dart`, `try_again_widget.dart`

## Feature map (`lib/features/`)

| folder | what's in it |
|---|---|
| `courses` (56 files) | course/lecture/video details, courses by subject & year, teacher course pages, MCQ screen, decrypted-PDF viewer, `course_card`, `lecture_item`, rating |
| `auth` (39) | login, signup (student/teacher), guest creation, edit profile, change password, change university/year, blocked account |
| `home` (36) | student home + content, subjects, programs, search, subscriptions, ads preview, **teacher home** with metric cards |
| `teachers` (29) | teachers list, teacher detail/profile, affiliations (+add), revenue, withdrawals |
| `course_content_management` (29) | teacher-side creation: add course, upsert lecture, add video (TUS), add file, upsert question, select subject |
| `norifications` (14) | ⚠️ directory name is misspelled in the repo — notifications list, teacher notifications, add notification |
| `app` (13) | about app (now API-driven), contact us, customer service, `AppBloc` (theme, app-level data) |
| `sales_points` (11) | points-of-sale list + detail |
| `my_downloads` (11) | offline downloads, downloading-media bloc, downloaded course/lecture details |
| `onboarding`, `common` | intro slides; shared models/use cases |

## Conventions & gotchas

- **Arabic-first, RTL.** User-facing strings are Arabic literals or `easy_localization` keys
  (`assets/languages/`). Keep identifiers English.
- Use **ScreenUtil units** (`.r/.h/.w/.sp`) and the `constant_design` constants — do not hardcode raw
  pixels in new UI here (the admin app's `context.hX` scale does **not** exist in this project).
- **Codegen boundary:** anything that changes injectable graph wiring needs `build_runner`. Prefer
  adding methods to existing classes (`AppRepository`, `AppBloc`) and `GetIt.I<...>()` inline.
- Screenshots are disabled app-wide (`no_screenshot`) — screen recording/capture during manual QA won't work.
- Downloaded content is stored encrypted/decrypted through the downloads feature; there is a dedicated
  `pdf_viewer_for_decrypted_files_page.dart`. Don't route offline files through the normal viewer.
- Videos (video-security update): the backend no longer sends `videoUrl` in lecture details. Playback
  goes through `POST videos/{id}/playback-session` (challenge + device-key proof for students, see
  `my_downloads/data/services/video_access_service.dart`) and returns an HLS URL — for teachers and
  gateway-mode students a Bunny edge-gateway URL that needs the `X-Coursaty-Playback-Session` header
  on every request. Downloads use `download-session` + an offline license. Qualities come from
  `uploads/videos/{id}/resolutions`, `playlistResolutions` first. Players hold a wake lock
  (`app/widgets/playback_wakelock.dart`).
- Online playback goes through a loopback proxy (`my_downloads/data/services/online_playback_proxy.dart`)
  that runs **in its own isolate** (every segment byte passes through it; on the UI isolate that made the
  player feel heavy). The player opens one local URL for the whole viewing and a session renewal only
  swaps the proxy's upstream token/header (`await updateUpstream`). ⚠️ Never renew by calling
  `setupDataSource` while playing — better_player hides the video until the next play event, which was
  the black flash every ~4 minutes (signed URLs live 300 s).
- Video qualities offered (`selectableResolutions`, `selectHlsVariant`): 360p up to below 1080p.
  240p was turned off on Bunny on 2026-12-25 and is hidden for older videos too (a video with
  only hidden qualities keeps them; a saved «240p» plays the lowest allowed one).
- Player performance rules (`app/widgets/my_video_widget_better_player.dart`): the controller is a
  `SmoothSeekBetterPlayerController` (`smooth_seek_controller.dart`) — better_player's progress bars seek
  on every drag update (~60/s), so seeks are merged (one at a time, ≥300 ms apart, ending at the last
  position). Every data source carries `_buffering` (max 50 s ahead): better_player's default max buffer
  is ~109 minutes, which let ExoPlayer hold ~130 MB in Java heap and could close the app (OOM).
- Pinch zoom (Android and iOS) scales only the picture; better_player draws no controls inside the
  player (`BetterPlayerTheme.custom` + empty builder) and `_zoomable` draws the platform's controls
  (`CoursatyMaterialControls` — a copy of better_player's material controls in `app/widgets/player_controls/` whose play/pause button reacts only to the icon + 8 px — / `BetterPlayerCupertinoControls`) above it.
  No ±10 s buttons on phones (`enableSkips: false`): a double tap on the right / left half of the
  video seeks 10 s forward / back (`DoubleTapSeekLayer`, `app/widgets/double_tap_seek.dart`, between
  the zoom layer and the controls; quick repeats add up, shown in a bubble). A small reset button sits
  at the top right while zoomed (below the cupertino top bar on iOS). iOS zoom transforms a platform
  view (UiKitView) and has not been checked on an iPhone yet.
- Crash reporting: Firebase Crashlytics (`services/crash_reporting.dart`, started in `main.dart` right
  after `Firebase.initializeApp`; off in debug builds). Native crashes come from the SDK (Android NDK
  library included, same BoM as `firebase_core`); Dart framework/zone/isolate errors from
  `CrashReporting.init`. Use `CrashReporting.log` for breadcrumbs and `recordError` for handled errors;
  the player logs open/ready/exception/close. Never send personal data (only the `role` key is set).
  iOS: symbol (dSYM) upload needs the Crashlytics run-script build phase in Xcode — not added yet.
- Real-device gate (`services/device_info_service.dart` + native `EmulatorSignals.kt`): **only emulators
  are refused, never a real device.** Android refuses on proof only: an emulator build/name, QEMU
  kernel/hardware properties, a desktop emulator's own files (BlueStacks, Nox, LDPlayer, MEmu,
  Genymotion, VirtualBox), an x86 CPU under a hypervisor (a PC virtual machine; Chromebooks excepted),
  or a QEMU trace/emulated sensor together with x86 or a hypervisor. No accelerometer, an x86 CPU alone,
  a generic fingerprint, QEMU leftovers or a failed check never refuse. iOS refuses the Simulator and
  iPhone apps on a Mac. Tests list both sides in `test/features/mobile_reliability_test.dart`.
- Studied videos (online and downloads, students/guests): local store
  `features/study_progress/data/study_progress_store.dart` (`StudyProgressStore.instance`, a
  `ChangeNotifier` over SharedPreferences, key per account; marks survive deleting a download). A
  lecture is studied when **all** its videos are: the full video list is remembered from the server's
  lecture details when the online lecture page loads (`rememberLectureVideos`, overwrite); a download's
  snapshot only fills a gap (`overwrite: false`). A video the teacher deleted (gone from the server list) is dropped from the
  studied marks, so 5 of 5 stays studied; a new video makes the lecture unstudied. UI in `study_progress/presentation/widgets/studied_toggle.dart`:
  `VideoStudiedToggle` (cards + the video page, on the video name's line under the player), `LectureStudiedBadge` (lecture lists via
  `LectureItem.trailing`), `LectureStudyProgress` (under lecture titles, «درست X من Y فيديو»). Not in
  `MyDownloadsState`. ⚠️ Never filter the saved `LectureDetailsModel` lists in place (copy them first).
- iOS universal links: `ios/Runner/Runner.entitlements` (`applinks:coursay.duckdns.org`, linked via
  `CODE_SIGN_ENTITLEMENTS`); server file `.well-known/apple-app-site-association` (paths `/teacher`,
  `/course`, `/lecture`; app id `XT693D4UPT.com.YamanKartal.coursatyApp`). The App ID needs the
  Associated Domains capability in the Apple Developer portal.
- Course pages (online `course_details_screen.dart` and downloaded `downloaded_course_details.dart`)
  show three links as plain icon + label (`CourseLinkTile`, vector `AppAssets.telegramLogo`): Coursaty's
  Telegram channel and Instagram page (`CoursatySocialLinks` in
  `core/common/constant/configuration/social_links.dart`), then the course's teacher group
  (`telegramUrl`). The teacher chooses in the course form whether the group is open to everyone
  or to subscribers only (`isDiscussionGroupPublic`, default subscribers only, changeable any
  time); for a subscribers-only group the server sends the link only to those who have the
  course (`hasDiscussionGroup` tells the app a group exists, the tile then offers to subscribe;
  hidden on the iPhone with paid content). A teacher who sets a Telegram username in their
  profile (`telegramUsername`, without «@», rules in `core/utils/telegram_username.dart` = the
  backend's) gets a «راسل الأستاذ» button on the online course page, for everyone. That button
  and the group's («غروب المناقشة») sit on one line under the chips (`CourseTelegramButtons` in
  `courses/presentation/widgets/course_telegram_buttons.dart`, in the app's colours since
  2026-12-27, not Telegram's blue: teacher filled with `colorScheme.primary`, group in a light
  tint of it with a border; the Telegram mark is drawn in those colours by `TelegramMark`; one
  alone takes the whole line). The forgotten-password page uses the same button and mark.
- **Windows desktop** (branch `feat/windows-desktop`, teachers and students; plan and status in
  `WINDOWS_STUDENT_PLAN.md`): one codebase. Ask
  `AppPlatform` (`core/platform/app_platform.dart`) before using a phone-only plugin — no Windows
  version: better_player, fluttertoast, firebase_messaging/crashlytics, no_screenshot,
  root_checker_plus, device_safety_info, get_thumbnail_video, cryptography_flutter. Startup skips
  Firebase, the emulator gate and the update check there. Video: `DesktopVideoPlayer` (media_kit,
  libmpv bundled for Windows only) inside `MyVideoWidgetBetterPlayer`; never add
  `media_kit_libs_android_*`/`_ios_*` (would bundle libmpv into the phone apps, which play with
  better_player). Layout: ScreenUtil is 1:1 on
  desktop and measures the centred frame (≤1920 px) (`coursaty_app.dart`), so `.w/.h/.sp` are plain
  pixels and `1.sw` is the frame width; use `AppLayout.isWide`, `AdaptiveCardRow`, `DesktopFormWidth`,
  `AppLayout.courseCardWidth` for desktop-aware sizes. ⚠️ Mouse drag is **not** on app-wide: it made scrolling pages swallow clicks on the
  desktop video controls; wrap a horizontal list in `HorizontalMouseDrag` instead. Plain-file/URL
  players (upload preview, ad preview) use `SimpleDesktopVideo` on desktop. ⚠️ HTTPS on Windows needs the bundled Mozilla
  roots (`DesktopTls`, loaded in `main` and passed to the proxy isolate): a new isolate that makes
  HTTPS requests must call `DesktopTls.trustInThisIsolate`. Build: `flutter build windows`.
  Desktop look: the app fills the window up to 1920 px (`AppLayout.maxContentWidth`; wider monitors
  get a tinted backdrop). Both roles get a desktop shell (`features/home/presentation/widgets/desktop_shell.dart`).
  Teachers:
  a sidebar with the logo, the account card (photo, name, phone, edit), the sections (home, courses,
  notifications, revenue, withdrawals, universities — `TeacherSection`, shown beside it, no «ملفي» tab)
  and the profile's actions (password, contact, theme, logout). Every other page keeps the sidebar too
  (`DesktopSidebarFrame`, applied in `GRouter._builderPage` and `context.pushPage`, either role); a click
  there goes home on that section (`TeacherShellNavigation` / `StudentShellNavigation`). Students and
  guests: `StudentDesktopShell` (sections = the phone tabs in the same order + notifications,
  `StudentSection`; the drawer's items — code, university, year, password, contact, about — in the
  sidebar; the home gets a `DesktopPageHeader` with search and refresh). Pages shown inside the shell
  get no back arrow and a large start-aligned title (`EmbeddedInDesktopShell`, read by `TitleAppBar`).
  **No videos for students/guests on Windows** (`LessonContentPolicy.videosAvailable`): lessons use
  `lectures/:id/desktop-details` (falls back to `details` minus videos on a 404 from an older server),
  no video tab / counts / durations / studied marks. Sign-up (student; teacher by a 5 s hold) and
  guest mode work on Windows; the device id there is `windows_<MachineGuid hash>` (one PC slot per
  student beside the phone). `WindowsContentGuard` hides non-teacher sessions from screenshots and
  blanks the app on an extra display. Forms
  are a card on a tinted page (`DesktopFormWidth`, 820 px), `AdaptiveCardRow` stretches cards to fill
  each row (min 300 px; `AdaptiveCardList` / `AdaptiveCardGrid` turn the phone's vertical course lists
  into grids, `LectureGrid` the lessons), and login/sign-up have a brand panel (`DesktopAuthLayout`). Adding/editing a video or
  a PDF file also takes drag and drop (`FileDropZone` in `app/widgets/file_drop_zone.dart`, package
  `desktop_drop`, used by `CustomChooseFileButton` on desktop): one file of the page's kind only, the
  picker button stays, a running upload locks it, and it listens only while its route is current.
  ⚠️ The video picker on desktop is `file_picker` (dialog on its own thread), not image_picker:
  image_picker's dialog runs on the main thread, which media_kit blocks while it creates or frees a
  video picture, and choosing another video with the button sometimes froze the page for good.
  ⚠️ Run as administrator, Windows blocks OLE drag and drop from the (normal-user) explorer: the
  runner (`windows/runner/flutter_window.cpp`, `EnableElevatedFileDrop`) then revokes the view's OLE
  target, accepts `WM_DROPFILES` through the message filter and forwards drops on the `desktop_drop`
  channel ("entered" + "performOperation"). No hover highlight in that mode.
- ⚠️ **Windows data folder**: `%APPDATA%\Coursaty` (session, downloads, notes and the key that
  decrypts them). `path_provider` builds it from `windows/runner/Runner.rc`: no `CompanyName` and
  `ProductName "Coursaty"`. Never add a company or change the product name there: the folder moves,
  users are signed out and their downloads stop opening. The visible name is `FileDescription`.
- **Tablets** (the phone app on a screen whose shortest side is ≥ 600 dp, `AppLayout.isTablet`):
  drawn 1:1 like the desktop (`AppLayout.designSizeFor`; the 375 design stretched to a tablet was
  about twice too large) with the wide layouts, but the phone's shell (bottom bar, drawer, app bars).
  Use `AppLayout.isLargeScreen` (desktop or tablet) for sizes, `AppLayout.isWide(context)` for
  columns/grids, `AppLayout.hasSidebar(context)` for the desktop shell only, and
  `AppLayout.pick(phone:, tablet:, desktop:)` for a size per kind of screen (`HomeSizes` holds the
  student home's). `AppPlatform.isDesktop` is for plugins and the mouse, not for layout. Forms get the
  `DesktopFormWidth` card on tablets too, sign-in/sign-up are centred (`DesktopAuthLayout`), text lists
  keep a readable width (`ReadableWidth`). To look at it without a tablet: `AppLayout.debugTablet`
  (tests) with the app in a box of the tablet's size.
- Teacher video upload: **one at a time** (the bloc holds one file). The page that starts it sets
  `CourseContentManagementBloc.uploadOrigin` (`VideoUploadOrigin`: lesson, course, edited video);
  `VideoUploadBanner` (teacher home, course page, lesson pages) opens that page. ⚠️ Another video's
  add/edit page must not touch a running upload (`hasActiveVideoUpload`): resetting the chosen file
  there cancelled it, and saving there would attach the uploading file to the wrong video; it shows
  `OtherVideoUploadNotice` instead and reacts to save results only once it saved (`_mine`).
- Empty course/lesson tabs: `EmptyContentState` (`app/widgets/empty_content_state.dart`, inline SVG
  drawings coloured from the theme). A free course shows `FreeCourseChip(large: true)` where a paid one
  shows its price. The payment page's Telegram video: the backend's `paymentVideoUrl` (system
  setting) when set, else `CoursatySocialLinks.paymentVideo`.
- Payment page (`payment_qr_screen.dart`): its texts come from the server (`paymentPageTexts`
  in the course details and in a bundle's `payment`; `PaymentPageTexts`, whose defaults are the
  old built-in texts, the same as the backend's `DEFAULT_PAYMENT_PAGE_TEXTS`). Up to two account
  images (`paymentQrUrls`, either may be unset; an older server's single `paymentQrUrl` still
  works): two scroll in a `PageView` at full size with dots under them (`PaymentAccountImages`),
  and the download button saves the one shown. «رفع الإيصال الآن» is fixed at the bottom of
  the page (`_ReceiptBar`, 2026-12-27), for courses too without «اهتماماتي» first (sending a
  receipt saves the course there on the server); no «لاحقًا»
  button and no QR caption box any more (2026-12-25; the admin's `qrCaption` text is unused). Admin: `PATCH system-settings/payment-page`
  (texts, video), `PATCH|DELETE system-settings/payment-qr/:slot` (1 or 2; the server refuses
  deleting the last account image left). The page lifts the screenshot block while open; a
  screenshot itself does nothing (it used to save the course to «اهتماماتي» with a snackbar —
  removed 2026-12-25 at the user's request; `InterestSource.qrScreenshot` stays only to read old
  saves). «اهتماماتي» is saved by its button or by downloading the account image.
- Receipt upload page (`receipt_upload_screen.dart`): up to two example receipts the admin sets
  (`receiptExampleUrls` from `GET system-settings/payment-page`, both optional), loaded by the page
  itself (`ReceiptExamplesSection`, `widgets/receipt_examples.dart`): nothing when none or on an
  error, a shimmer card while loading, one full width, two in a carousel with dots; a tap opens it
  full screen (`ZoomableImage`). Admin: `PATCH|DELETE system-settings/receipt-example/:slot`.
- Admin-set app updates (`app/widgets/app_update_gate.dart`): the dialog is drawn by
  `AppUpdateLayer` in `MaterialApp.builder`, above the router. ⚠️ Don't show it with `showDialog`:
  the check answers while the splash is up and the splash's `context.go(home)` removed the dialog.
- Teacher file edit sends `fileUrl` only for a newly uploaded file: with protected files the lesson
  gives every file the «update the app» PDF as its link, and sending it back replaced the file.
- Windows installer: `tool/build_windows_installer.ps1` (Flutter release build + Inno Setup 6,
  script `windows/installer/coursaty.iss`, VC++ runtime copied next to the exe) →
  `build/windows/installer/Coursaty-Setup-<version>.exe`. Per-user install, no admin. ⚠️ Never
  change the `AppId` in the .iss (updates would install a second copy).
- **Bundles (الباقات)**, `features/bundles/`: a tab between courses and subscriptions (phone
  `StudentTab.bundles`, desktop `StudentSection.bundles`), a home row (first 5 + «المزيد»), details
  `/bundle_details/:id`. No «باقاتي» block in «اشتراكاتي» (removed 2026-12-27): a bundle's
  courses are normal course subscriptions and are listed there like any course, once each
  (`uniqueCourses`). The bundle's `expiresAt` is only the offer's end (listing, new purchases);
  each course subscription ends at the course's own date. Cards show no teacher/year/semester
  chips; the details page has no count cards, and a student who owns every course sees
  `BundleAllOwnedNotice` instead of the buy button. Hidden with `PaidContentPolicy.hidePaid`.
  Backend: `GET bundles` (year/season filters), `GET bundles/:id` (personal price, owned courses),
  `GET bundles/me/subscriptions`, receipts `POST financials/bundle-requests/with-receipt`. No
  codes for bundles (2026-12-27): the server refuses new bundle code batches and the bundle page
  has no «فعّل الكود» link; a bundle code sold before still works through the normal code endpoint
  (answers with `bundleId`, `activate_code_dialog` opens the bundle). `BundleCard`: the cover is
  `BundleSizes.coverAspect` (2:1) of the card's width and the text under it is fixed
  (`cardTextHeight`: name, one line of description, price and date on one line), so the bundles
  page's cards have no empty space; the home row gives every card `homeCardHeight`. A bundle grants normal course
  subscriptions, so downloads expire per course as usual.
- Replaced videos: a teacher who changes a video's file keeps its id and the server raises
  `contentVersion`. `MyDownloadsBloc` (`RefreshReplacedVideos`: at start, on the downloads page, and
  when a lesson loads online) compares downloads with `POST videos/content-versions`, deletes outdated
  ones and downloads them again at the saved quality; downloads of deleted videos are removed.
- Forgotten password (2026-12-27): «نسيت كلمة المرور؟» on the sign-in screen opens
  `ForgotPasswordScreen` (`auth/presentation/screens/forgot_password_screen.dart`, data in
  `auth/data/sources/password_reset_remote.dart`, no bloc/DI). Free, through the backend's Telegram
  bot: open the bot (`GET auth/password-reset/telegram` gives its link; the page says it is
  unavailable when the bot is off), share the number, type the 6-digit code (`verify` → reset
  token), then the new password (`complete`; the server ends every older session). Pops with the
  phone, which the sign-in screen fills in. Server side and bot setup: the backend's
  `TELEGRAM_PASSWORD_RESET.md`.
  The code is typed in `ResetCodeField` (`auth/presentation/widgets/reset_code_field.dart`,
  package `pinput`, six boxes read left to right, the sixth digit sends it): boxes turn green on a
  right code (the password step follows 0.7 s later) and red with a shake on a wrong one
  (`ResetCodeStatus`, `errorCount`). ⚠️ Keep `pinput` on **6.x**: 7.x is built on the separate
  `material_ui` package, whose `Material`/`Theme` are not the app's (`flutter/material`) — it threw
  «No Material widget found» inside our Scaffold.
  The bot sends the code alone with a «📋 نسخ الرمز» button (2026-12-31). Back from the bot (opened
  from this page), Android and Windows read the clipboard and fill a code that is 6 digits alone
  (`resetCodeIn`), once per code; the iPhone reads it only through «لصق الرمز» (it would show a
  paste prompt on every read). Signed-in users change their password with the new one only
  (`ChangePasswordPage`; the server ignores `currentPassword` from older apps).
  A reset ends every older session of the account (phone and Windows). The device that was
  not used signs out by itself (`services/session/session_guard.dart`, 2027-01-01):
  `SessionEndedInterceptor` on the shared Dio signs out on a backend 401 of the current
  session whose `code` is none (passport, older server) or `AUTH_SESSION_ENDED` /
  `AUTH_SESSION_DEVICE_MISMATCH` — never on sign-in/sign-up, another host, an older token or
  another code (a student-only feature answers teachers `UNAUTHENTICATED`) — like «تسجيل الخروج»
  (downloads stay) and opens the sign-in page with the server's reason. `SessionWatcher`
  (started in `main`) asks `GET auth/session` on coming back and every 3 minutes in front, so
  an idle open app signs out too; a closed one does at start (the splash's profile request).
  Offline nothing is known until the connection is back.
- Sign-up's university step: `missingUniversityData` (`auth/presentation/widgets/
  university_data_check.dart`) decides whether it is complete, against the lists shown now. ⚠️ The
  form's validators are not enough: a list still loading or failed shows no field, and students
  reached the review page without a university.
- Light/dark theme for both roles (`AppBloc.isThemeLight`, saved per device): students switch in the
  drawer, teachers on «ملفي» (phone, `_ThemeSwitchTile` in `teacher_profile.dart`) or the desktop
  sidebar. Use theme colours (`colorScheme.surface/onSurface/outline/primary`), not `AppColors`
  light-only ones (`primaryLightTrack`, `greyLight`, `textLight`…), for backgrounds, borders and text.
  The dark scheme sets `secondary` to Coursaty's amber (Material's default was a bright cyan).
- Besides the unit tests, the practical way to validate a change against the real backend is the same
  one used in the admin project: have the user log in and save the token, then drive the app's real
  data sources from a throwaway `test/zz_tmp_*.dart` (Dio + token in headers) and delete it afterwards.
  See BACKEND_API.md.
