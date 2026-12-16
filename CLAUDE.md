# Mochi Time

Ứng dụng macOS (SwiftUI, SwiftPM, không dùng Xcode GUI) gồm 4 tính năng thời gian: giờ thế giới, đếm ngược, hẹn giờ, báo thức, theo phong cách mochi dễ thương. Giao diện song ngữ Việt/Anh. Yêu cầu macOS 14 trở lên.

## Build
- `scripts/build.sh` build bản phát hành, ra `build/Mochi Time.app` (ký ad-hoc, strip symbol). `--open` để mở sau khi build.
- `scripts/build.sh --dev` thêm self-test (`--selftest`), hook chụp ảnh (`MOCHI_SNAPSHOT`, `MOCHI_TAB`, xem `DevSnapshot.swift`) và Gallery. Bản thường bỏ qua mọi biến `MOCHI_*`.
- `swift build -c release` để kiểm tra biên dịch nhanh (có cảnh báo `NSEvent Sendable`, bình thường, Swift language mode v5).
- Tạo lại icon: `tools/make-icon.sh` (cần app đã build). Nhạc chuông: `python3 tools/make-ringtones.py`. Tranh SVG từ thiết kế: `tools/extract-poses.py` (cần file thiết kế `Logo.dc.html`, không có trong repo; SVG đã sinh sẵn trong `Resources/Svg`).

## Cấu trúc thư mục
- `Sources/MochiTime/`: mã Swift. Mỗi tab một cặp file (`TimerTab`/`TimerModel`, `AlarmTab`/`AlarmModel`, `CountdownView`/`Countdown`, `WorldView`/`City`). `App.swift` là điểm vào (+ `AppDelegate`), `MenuBar.swift` là mục thanh menu, `About.swift` là cửa sổ "Về Mochi Time", `Updater.swift` là kiểm tra/cài cập nhật.
- `Sources/MochiTime/UI`: Theme, Components, Mochi, MochiFont. `SVG/`: bộ đọc SVG riêng. `Art/`: tranh vẽ bằng code.
- `Resources/`: `AppIcon.icns`, `Fonts` (Baloo2, Nunito), `Sounds` (m4a), `Svg` (pose mochi). Được chép vào `.app` bởi `build.sh`.
- `Info.plist.in`: nguồn của `Info.plist`; phiên bản app nằm ở `CFBundleShortVersionString` và `CFBundleVersion`.
- `design-preview/`: ảnh đối chiếu thiết kế. `build/` và `.build/` là sản phẩm build, không sửa tay.
- `scripts/` (build, release), `tools/` (sinh icon, âm thanh, SVG).

## Phát hành
- Một repo public duy nhất **`carterariane20/mochi-time`**: mã nguồn + `README.md` song ngữ, `latest.json`, `RELEASE_NOTES.md`, `TERMS.md`, `PRIVACY.md`, `screenshots/`; file `.dmg` nằm trong GitHub Releases của repo này. (Trước 16/12/2026 bản build ở repo riêng `mochi-time-releases`, đã gộp vào đây và xóa repo đó; v1.0.0–1.2.0 được chép lại sang Releases của repo này, tag trỏ vào commit mã nguồn 1.2.0.)
- Đóng gói là **`.dmg`** (app + lối tắt Applications), tạo bằng `hdiutil`, không cần công cụ ngoài.
- `scripts/release.sh <phiên bản> ["vi" "en" "zh" "ko" "ja" "th"]` (ghi chú một dòng, vừa dòng phụ của About; biến `RELEASE_BODY` là nội dung trang release): tăng số bản dựng, build, tạo DMG trong `build/`, `gh release create`, ghi `latest.json` (url + sha256 của DMG), commit `latest.json` + `Info.plist.in` và push (chạy trên `main`). `--build-only` chỉ build DMG ra `build/`, không đăng gì. Script không xử lý release đã tồn tại: muốn thay file phải dùng `gh release upload`/`delete-asset` thủ công.
- README hướng dẫn cài: kéo app vào Applications, rồi gõ `xattr -cr ` và kéo thả file app vào Terminal (hoặc Open Anyway / chuột phải → Mở). Repo không để file zip/dmg ở thư mục gốc, bản tải chỉ nằm trong Releases.
- Commit dùng email ẩn `carterariane20@users.noreply.github.com`. **Không bao giờ lộ email thật** trong repo hay tài liệu; liên hệ chỉ qua trang Issues.
- Đã phát hành 1.0.0, 1.1.0 (thêm tiếng Anh), 1.2.0 (thêm Trung giản thể, Hàn, Nhật, Thái; build 3, 30/10/2026). README và `RELEASE_NOTES.md` sửa tay rồi commit riêng sau khi chạy `release.sh`.
- Bản 1.0.0 đã phát hành. Từng có file zip, đã thay bằng DMG (không tăng phiên bản). App 1.0.0 cài từ zip cũ không tự cập nhật được từ DMG, phải cài đè một lần.

## Cập nhật tự động
- `Updater.swift` đọc `https://raw.githubusercontent.com/carterariane20/mochi-time/main/latest.json`, so sánh phiên bản, tải DMG (hoặc zip), kiểm tra sha256, chép app ra thư mục tạm, rồi một script `sh` thay `.app` sau khi app thoát.
- Bật "Tự động cập nhật": kiểm tra khi mở app, tối đa 1 lần mỗi **48 giờ**, tải sẵn và cài khi người dùng thoát app (không ngắt báo thức đang chạy). Tắt: chỉ báo có bản mới, bấm "Cập nhật" thì thoát và mở lại.
- Ba chữ Ghi chú phát hành / Điều khoản / Quyền riêng tư trong About mở file tương ứng trên GitHub.
- Chưa thử cập nhật thật (chưa có bản mới hơn 1.0.0). Thử bằng cách phát hành 1.0.1 hoặc sửa `latest.json`.
- App 1.0.0–1.2.0 đọc `latest.json` ở repo `mochi-time-releases` (đã xóa) nên **không tự cập nhật** được nữa; người dùng các bản này phải tải tay bản mới. Từ bản build sau ngày gộp repo mới đọc ở `mochi-time`.

## Ngôn ngữ (6: Việt, Anh, Trung giản thể, Hàn, Nhật, Thái)
- `L10n.swift`: `AppLanguage` (`vi, en, zh, ko, ja, th`), `Lang.shared` (`@Observable`, lưu key `"language"`; chưa chọn thì theo ngôn ngữ hệ thống, `zh-Hant`/TW/HK rơi về English) và `tr("bản Việt", "English", args…)`. View đọc `tr` trong `body` nên đổi ngôn ngữ là vẽ lại ngay, không cần khởi động lại. Chọn ngôn ngữ chỉ ở About (lưới 3×2, chữ xanh đậm).
- Việt và Anh viết ngay tại chỗ gọi `tr`. Bốn ngôn ngữ còn lại tra **chuỗi tiếng Anh** (làm khóa) trong `Strings/{Zh,Ko,Ja,Th}Strings.swift`; thiếu khóa thì rơi về tiếng Anh. Chỗ có giá trị chèn vào dùng `{0}`, `{1}` (không dùng `\(x)` trong chuỗi `tr`), mỗi ngôn ngữ đổi thứ tự được.
- Chuỗi mới: thêm vào `tr(...)` rồi thêm khóa vào cả 4 bảng. `python3 tools/check-strings.py` báo khóa thiếu/thừa và `{n}` lệch (`--dump` liệt kê khóa). Bản dịch zh/ko/ja/th do AI viết, cần người bản ngữ rà.
- Locale: `Lang.shared.locale`; mọi lịch dùng Gregorian (Thái hiện 2026, không phải Phật lịch). Ngày giờ, thứ trong `TimeText` (City.swift), tên thứ ngắn `AlarmLogic.dayNames`, nối đơn vị `Lang.joiner`.
- Tên thành phố: `Strings/PlaceNames.swift` (zh/ko/ja/th); quốc gia lấy từ hệ thống qua mã ISO. Thêm thành phố mới vào catalog thì thêm dòng ở đó (và `PlaceText` cho Anh).
- Font: `MochiFont` đặt cascade theo ngôn ngữ (zh PingFang SC, ja Hiragino Maru Gothic, ko Apple SD Gothic Neo, th Thonburi); chữ số vẫn là Baloo/Nunito.
- Dữ liệu lưu giữ khóa tiếng Việt (nhạc chuông "Chuông nhẹ"/"Gà gáy"/"Im lặng", `rawValue` của `AppTab`): chỉ nhãn hiển thị được dịch (`RingTones.label`, `AppTab.title`). Thẻ dựng sẵn (hẹn giờ, sự kiện, thành phố mẫu) lưu theo ngôn ngữ lúc tạo lần đầu, không dịch lại.
- Số nhiều (vi/en) viết bằng `tr("…", n == 1 ? "1 day" : "{0} days", n)`; cả hai vế đều là khóa trong bảng.
- Release notes: `latest.json` có thể thêm `notes_zh/ko/ja/th`, thiếu thì dùng `notes_en`. Điều khoản/Quyền riêng tư vẫn chỉ Việt–Anh.
- Bản `--dev`: `MOCHI_LANG=vi|en|zh|ko|ja|th` chụp ảnh theo ngôn ngữ (không ghi đè lựa chọn đã lưu); `--selftest` có `LangSelfTest`. Chạy snapshot/selftest ghi vào dữ liệu thật ở `~/Library/Application Support/MochiTime`.

## Quyết định và lưu ý
- App ký ad-hoc, **chưa notarize** (không có Apple Developer ID): chấp nhận. Hướng dẫn mở lần đầu: macOS 15+ vào Privacy & Security → Open Anyway; macOS 14 chuột phải → Mở; hoặc `xattr -dr com.apple.quarantine`. Máy dev là macOS 15.8.
- Mã nguồn, tranh, font, âm thanh đều công khai trên GitHub (quyết định 30/11/2026).
- Dựng lại môi trường: `gh auth login`, `gh auth setup-git`, `gh repo clone carterariane20/mochi-time`. Commit bằng email `carterariane20@users.noreply.github.com`.
- Văn bản (README, ghi chú, điều khoản, quyền riêng tư) luôn viết song ngữ Việt–Anh. Điều khoản và quyền riêng tư là bản nháp, không phải tư vấn pháp lý.
- App không thu thập dữ liệu; chỉ gọi mạng để kiểm tra/tải cập nhật từ GitHub. Nếu thêm tính năng dùng mạng, phải sửa `PRIVACY.md`.
