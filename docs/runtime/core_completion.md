# Core implementation and acceptance

## Laptop demo — 4 December 2026

The laptop served the Flutter preview and staff login from a copy of the rehearsal database and images.
With a disposable runtime, the V4 checkpoint detected the 50 km/h sign in the rehearsal photo at
0.387 confidence (threshold 0.35). This check used a previously seen photo. ARM64 debug APKs were
built for LAN and USB testing. Physical camera/GPS, denied permissions, draft recovery after restart
and an independent field-photo evaluation remain open.

Opening an approved contribution on the map now gives the sign detail its own scroll viewport.
Previously, Chrome could reuse the summary panel's hit-test bounds and send a click on
**Báo cáo / xác nhận** to the **Bản đồ** tab. The browser regression checks that the report button
can receive a click while the reviewed photo is loading, then opens and submits the report after the photo appears.

## Close-up detection and map layout — 3 December 2026
Detection adds a 416 px pass that contributes only large boxes, plus a rule-based check that reads the
digits of large 40–80 speed signs and corrects the catalog label (`model_class_id` keeps the raw output).
The two known failure photos that returned zero detections at .35 on 25 November now return 60 (.87) and
50 (.86) with the actual V4 checkpoint. MTSD pilot val (343 images) precision/recall are unchanged at
.866/.885. These are development images, not an independent field estimate. See
[images and detection](images_and_detection.md#ảnh-chụp-gần-và-biển-tốc-độ).

The Flutter map tab is now full-bleed: pill search with scope/account, filter shortcuts, a full-width
bottom sheet and a floating location button. On the web preview the basemap attribution is drawn by
Flutter because MapLibre's DOM controls drew above Flutter sheets.

Verification: Python **516 passed, 4 skipped**; JavaScript **126 passed**; Flutter **116 passed**, clean
analysis/formatting; web browser **34 passed**; Flutter preview **12 passed** on desktop/phone fixtures;
public-source policy zero findings. Release web build rebuilt. Native visual acceptance of the new layout,
physical camera/GPS and field accuracy remain pending.


## Driving presentation — 27 November 2026

Foreground journeys now use a damped camera heading, device-speed zoom and a look-ahead position,
with an explicit north-up/heading-up control. Raw GPS remains separate from camera smoothing and
route projection. The completed route is gray, the remaining route blue; a separate GeoJSON source
updates progress without rebuilding sign markers or resetting the selected route.

A single upcoming-sign card uses along-route distance, skips passed/inactive signs and limits its
look-ahead to 1,500 m. GPS interruption, off-route positions or pending/failed route-sign refresh
suppress that card. Scope changes retain progress; stopping restores the route preview. Off-route
positions freeze progress and show a message; automatic rerouting, live ETA, turn instructions and
background tracking remain outside this increment. The app does not infer lane/direction applicability.

Verification: 114 Flutter tests, clean analyzer/formatting, 126 JavaScript tests, 12 Flutter browser
tests across desktop/phone, release web build and ARM64 debug APK build. Native emulator integration
queries rendered GPS and completed-route layers with synthetic API/GPS and verifies compass mode,
scope, browse/recenter and stop. Browser acceptance also queries the rendered GPS dot after camera
animation. No personal runtime or real checkpoint is used by these tests. Physical driving/GPS and
iOS acceptance are still pending. See the [user guide](../getting-started/flutter_user_app.md).

## Current closeout — 25 November 2026

The laptop MVP includes Flutter user flows, staff web queues, contribution/report review, icon/photo
map records, foreground GPS tracking, destination routes that survive scope changes, draft/receipt
recovery and configurable revalidation. The demo runs CAR35 V4 with its bound catalog/mapping;
fine-tune candidates are not automatically activated.

New operational work: inference admission defaults to one request per process, with immediate
503/Retry-After when busy and release on failure; `inventory-runtime` audits SQLite/images read-only
and identifies old unused candidates without deleting evidence or drafts. See [deployment.md](deployment.md).

Verified on 25 November:

- Python: **526 passed, 4 skipped**; JavaScript: **126 passed**. Public-source policy: zero findings.
- Flutter unit/widget: **108 passed** in the tracking run; final analysis has no issues and formatting passes.
- Web browser: **34 passed**; Flutter preview: **12 passed**, both on desktop/phone fixtures. Current evidence is tracked in the [closeout checklist](../development/final_mvp_checklist_2026-11-19.md).
- Android emulator: the new native tracking test passed. A rendered GPS feature was queried from real
  MapLibre, with synthetic GPS/API, then browse/recenter, scope preservation and stop were checked.
  This is not physical GPS/camera or actual road navigation acceptance.
- Read-only audit of the private demo found seven orphan actor references and 16 valid images. On a
  separate copy only, nullable actor fields were marked unknown, retaining original values in a private
  repair report and untouched DB snapshot. Backup/restore verified all images, zero FK violations and
  revoked restored sessions. A further QA clone passed synthetic contribution → approval → exact record.
- Live OSRM/Photon smoke returned route geometry and validated search results over the local network.
- Actual V4 checkpoint HTTP detection on two supplied failure images had warm p50 about 90/126 ms
  on an RTX 3060 Laptop GPU, five samples each. Both still returned zero detections at confidence .35.
  These timings exclude phone/Wi-Fi and do not establish accuracy or representative tail latency.

The debug ARM64 APK and web build exist. Model field quality, physical Android camera/GPS/recovery,
trusted HTTPS/release signing, independent test data and final remote CI/release acceptance remain open.
The current implementation does not establish store/iOS release or production readiness.
Use [the demo runbook](../getting-started/demo.md) for the three core flows.

## Historical acceptance snapshot — 30 October 2026

Updated 30 October 2026. Staff use the web management UI; ordinary users use Flutter. The laptop hosts FastAPI, SQLite, managed images and YOLO. Code implementation, automated verification and physical acceptance are separate statuses below.

| Area | Implemented | Acceptance still needed |
| --- | --- | --- |
| Contribution | Camera/library, upload → detect → select bbox → optional catalog label correction/reason → confirm label/pin → submit, review and exact approved map record; correction persists in the native draft/history | Physical Android camera/gallery, GPS, denied permissions and a complete real-photo review |
| Reports | Flutter evidence reports: confirm, removed, damaged, location/class correction and new evidence; own history and revalidation queue | Physical-device usability; reports retain their form only while the page remains open |
| Data lifecycle | Backend review, audit trail, duplicate handling and configurable revalidation policy; native user entry points | Field checks; elapsed policy time means data needs revalidation, not legal expiry |
| Map | Native MapLibre/OpenFreeMap, sign pictograms/status halos, destinations, car routes, nearby radius and route corridor controls | Real network/provider availability and native visual acceptance; no turn-by-turn, lane/direction or legal applicability guarantee |
| Recovery | Account/API-scoped native photo draft, upload retry, clear on logout/submission/discard, Android lost-picker recovery | Force activity/process closure and disk-full recovery on a physical phone; web drafts remain RAM-only |
| Model | SupSign CAR35 EDA/train notebook with gdown/cache; stable catalog independent of model indices; reviewed hash-bound mappings; append-only DB registry and provenance migration; dynamic web/Flutter selectors; mapped candidate inspection/benchmark tooling | Finish training, provide best.pt/reports, review the semantic class-to-catalog mapping, smoke-test candidate and migrate a copied personal runtime, independent car-view field evaluation |
| Runtime | Verified SQLite + managed-image backup/restore into a new directory; restored sessions revoked | Operator recovery drill and private off-laptop backup retention |
| Deployment | Laptop launcher supports paired TLS files; Caddy example and release signing configuration | Certificate/trust/domain/network setup, supervised service, production signing key and actual HTTPS deployment |
| Android/iOS | Android debug build; iOS project/permission declarations | Physical Android acceptance; iOS requires macOS/Xcode/signing and has not been built here |

## Automated evidence

- Python regression: **327 passed, 4 skipped**. Two opt-in existing-checkpoint tests run separately: **2 passed**, on CPU with temporary database/image storage. The positive sample is a legacy GTSRB ROI; this does not measure Vietnam street-scene quality. New coverage includes mapping order/hash validation, preserving old inference rows, registered catalog identity, dynamic corrections and competing report decisions from two staff accounts.
- JavaScript regression: **95 passed**. Noncontiguous catalog IDs remain stable in selectors; changing accounts during report catalog lookup/upload stops subsequent writes.
- Flutter unit/widget tests: **44 passed**, analysis has no issues. Includes correction draft/history, required reason/reconfirmation, unknown restored labels, light/dark layouts at text scales 1.0/1.3, retaining the map host across user tabs, a picker-specific pin layer, offline recovery and account isolation.
- Browser end-to-end: **20 web tests + 8 Flutter preview tests**, each covering desktop and phone viewports. The Flutter suite includes delayed autofill and plain-textarea adoption regressions in addition to contribution/report/revalidation flows.
- Android emulator integration: the updated corrected-label flow passed on 30 October. Authenticated capture/upload/detect → catalog correction/reason → label/pin → contribution → staff approval → exact corrected map record → evidence report. The main map remains mounted across tabs; the short-lived picker uses one GeoJSON pin layer rather than annotation-manager initialization. MapLibre uses a local style; camera, GPS and inference are synthetic. An initial test-only keyboard call and asynchronous native map lifecycle errors were exposed and fixed before the successful run. This does not replace physical camera/GPS or real-provider acceptance.

The same native flow passed with system dark mode and font scale 1.3. The emulator displayed a separate **System UI isn't responding** dialog in the captured enlarged-text screen; that screenshot does not establish clean native visual acceptance. Original font scale 1.0/night mode off was restored afterward, followed by another passing flow and a clean light-mode capture. Widget layout checks passed in both themes/scales; physical visual and accessibility acceptance remains pending.

All automated contribution/review tests use disposable accounts, SQLite/images and synthetic inference. Existing personal runtime data is not used for browser/native fixtures.

CI audit on 30 October: [run 41016898532](https://github.com/TBNRGarret/signsight/actions/runs/41016898532) passed Python, JavaScript, web browser, Flutter unit/analysis/build and Android build, but failed both Flutter browser logins. Trace snapshots showed password fill preceding Flutter's autofill adoption: the focused placeholder briefly contained the value, then the configured `current-password` input was empty. The browser helper now waits for the configured autofill ID before filling and still asserts the value and successful server login. A delayed-replacement regression covers this race without increasing timeouts, adding retries or bypassing authentication.

[The recheck](https://github.com/TBNRGarret/signsight/actions/runs/41018879568) passed both logins and the full desktop flow, then exposed the same adoption race in the phone's plain report textarea. Its helper now also waits for the engine's `autocapitalize="off"` configuration on fields without an autofill ID. A separate delayed-textarea regression covers that path on both viewports.

Web release and Android debug builds completed locally. Release task selection rejects missing signing variables; signing validation also passed with a disposable test keystore, which was deleted afterward. No production keystore or signed store release was created. The Caddy example has not been validated with a local Caddy binary or deployed.

## Run the training notebook

Run [the EDA notebook](../../notebooks/SignSight_CAR35_EDA_Colab.ipynb) on CPU first and review its downloadable report ZIP. Then use [the training notebook](../../notebooks/SignSight_CAR35_YOLO11s_Train_Colab.ipynb) on GPU with the same verified CAR35 V4 ZIP; it does not audit or split the raw data again. See [the notebook guide](../training/car35_colab.md) for gdown, cross-account dataset transfer, label review, resume and export. Follow [model_activation.md](model_activation.md) to draft/review/bind the catalog mapping and test the candidate on a copied runtime. The currently served model is not automatically changed.

## Physical acceptance checklist

1. Start the laptop runtime following [deployment.md](deployment.md). Install a debug build configured for the laptop's LAN API. Use a user account; staff log in through the management web UI.
2. While parked, take a real road-scene photo. Check bbox/label and explicitly confirm the sign's location. Send it; confirm pending appears only in user history/staff queue.
3. Staff accept the contribution. Open it from user history; compare exact record, location and evidence on the map.
4. Send an evidence report. Confirm the original map record is unchanged before staff review, then inspect the reviewed result and report history.
5. Repeat with no signs, multiple signs, denied camera/location permission, offline upload/retry, application restart and logout. On Android, test OS destruction during the system photo picker.
6. Test destination search, car route and corridor/radius changes over the actual target network. Measure capture-to-result latency and per-class model errors using the independent field protocol; synthetic fixtures do not establish these measurements.

## Extensions outside the current core

Jetson capture/edge inference, continuous dashcam processing, full offline maps/synchronization, push notifications, turn-by-turn/voice guidance and scaled PostgreSQL/object storage are separate projects. No claim is made that these have been delivered. Docker is optional for the laptop setup.
