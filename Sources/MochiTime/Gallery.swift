#if DEV
import SwiftUI

/// Dev page: every shared part next to the design values, for pixel comparison.
struct GalleryView: View {
    private let poses: [(id: String, bg: String, title: String, sub: String, dark: Bool)] = [
        ("flight", "#8CC0FF", "Sẵn sàng bay", "Vali đã xếp xong", false),
        ("tea", "#9CCFA3", "Giờ uống trà", "Hít một hơi thật sâu", false),
        ("party", "#FF8FC2", "Ăn mừng!", "Hôm nay là ngày vui", false),
        ("sleep", "#C9B8FF", "Ngủ gật", "Năm phút nữa thôi", false),
        ("birthday", "#FFC27A", "Sinh nhật", "Thổi nến nào", false),
        ("gift", "#F2A3B5", "Có quà!", "Mở thử xem nào", false),
        ("run", "#FFE98A", "Chạy thôi", "Sáng nay 5 cây số", false),
        ("read", "#E6CDAF", "Đọc sách", "Thêm một chương nữa", false),
        ("stars", "#3B2F7A", "Ngắm sao", "Đêm nay trời trong", true),
        ("rain", "#9FD8E8", "Trời mưa", "Có ô thì không sợ", false),
    ]

    var body: some View {
        VStack(spacing: 0) {
            band(.world) {
                HStack(spacing: 12) {
                    MochiCard(number: "21:36", color: .violet, caption1: "T5 | UTC+7", caption2: "🇻🇳 Hà Nội", selected: true, theme: .world)
                    MochiCard(number: "23:36", color: .blue, caption1: "T5 | UTC+9", caption2: "🇯🇵 Tokyo", accessory: .hat, sleeping: true, theme: .world)
                    MochiCard(number: "01:36", color: .blue, caption1: "T6 | UTC+11", caption2: "🇦🇺 Sydney", accessory: .glasses, sleeping: true, theme: .world)
                    MochiCard(number: "14:36", color: .orange, caption1: "T5 | UTC+0", caption2: "🇬🇧 London", accessory: .band, theme: .world)
                    MochiCard(number: "10:36", color: .yellow, caption1: "T5 | UTC-4", caption2: "🇺🇸 New York", accessory: .bow, theme: .world)
                    MochiCard(number: "15:36", color: .orange, caption1: "T5 | UTC+1", caption2: "🇫🇷 Paris", theme: .world)
                }
            }
            band(.countdown) {
                HStack(spacing: 12) {
                    MochiCard(number: "16", numberSize: 44, color: .orange, caption1: "15 Th11 | CN", caption2: "📝 Hạn nộp báo cáo", accessory: .band, theme: .countdown)
                    MochiCard(number: "56", numberSize: 44, color: .green, caption1: "25 Th12 | T6", caption2: "🎄 Giáng sinh", theme: .countdown)
                    MochiCard(number: "99", numberSize: 44, color: .red, caption1: "6 Th2 '27 | T7", caption2: "🧧 Tết Nguyên Đán", accessory: .bow, selected: true, theme: .countdown)
                    MochiCard(number: "107", numberSize: 44, color: .pink, caption1: "14 Th2 '27 | CN", caption2: "💝 Valentine", accessory: .band, theme: .countdown)
                }
            }
            band(.timer) {
                HStack(spacing: 12) {
                    MochiCard(number: "01:24", color: .green, caption1: "3 phút", caption2: "🍵 Pha trà", accessory: .bow, selected: true, theme: .timer)
                    MochiCard(number: "25:00", color: .red, caption1: "25 phút", caption2: "🍅 Pomodoro", accessory: .glasses, theme: .timer)
                    MochiCard(number: "04:00", color: .yellow, caption1: "4 phút", caption2: "🍜 Mì gói", accessory: .hat, theme: .timer)
                }
            }
            band(.alarm) {
                HStack(spacing: 12) {
                    MochiCard(number: "06:30", color: .orange, caption1: "T2–T6 | Bật", caption2: "🏃 Dậy chạy bộ", accessory: .band, selected: true, theme: .alarm)
                    MochiCard(number: "08:30", color: .pink, caption1: "T7, CN | Tắt", caption2: "🛌 Ngủ nướng", accessory: .band, sleeping: true, dimmed: true, theme: .alarm)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(170), spacing: 12), count: 5), spacing: 12) {
                ForEach(poses, id: \.id) { p in
                    VStack(spacing: 0) {
                        if let doc = MochiArt.pose(p.id) { SVGView(doc: doc).aspectRatio(280.0 / 240.0, contentMode: .fit).padding(.horizontal, 6) }
                        Text(p.title).font(MochiFont.baloo(15, 800))
                        Text(p.sub).font(MochiFont.nunito(11, 700)).opacity(0.75)
                    }
                    .foregroundStyle(p.dark ? Color.white : Color(hex: "#1b1b1b")!)
                    .padding(.vertical, 8)
                    .frame(width: 170)
                    .background(Color(hex: p.bg)!, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            }
            .padding(14)
            .background(.white)
            HStack(spacing: 10) {
                ForEach(["flight", "tea", "party", "sleep", "birthday", "gift", "run", "read", "stars", "rain"], id: \.self) { MochiLogo(pose: $0) }
            }
            .padding(14).frame(maxWidth: .infinity).background(TabTheme.world.bg)
        }
        .frame(width: 920)
    }

    private func band<C: View>(_ t: TabTheme, @ViewBuilder _ c: () -> C) -> some View {
        c().padding(.top, 22).padding(.bottom, 44).frame(maxWidth: .infinity).background(t.bg)
    }
}
#endif
