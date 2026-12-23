import Contacts
import SwiftData
import SwiftUI

/// 아이폰 통화 화면 배치와 배경: 위에 번호·이름, 가운데 카드, 아래 메시지·전화·메모 버튼. 배경은 밝은 화면에서 흰 그라데이션, 어두운 테마에서는 전화 앱 배경.
/// 실제 통화는 시스템 전화 앱이 처리한다. (음소거·키패드 같은 통화 제어 버튼은 두지 않는다.)
struct CallCardView: View {
    let contact: ContactInfo

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query private var notes: [ContactNote]
    @Query private var calls: [CallLog]
    @Query private var profiles: [ContactProfile]

    @AppStorage("postCallEnabled") private var postCallEnabled = false
    @AppStorage("postCallMinutes") private var postCallMinutes = 10

    @State private var memoDraft = ""
    @FocusState private var memoFocused: Bool
    @State private var memoRequest = 0
    @State private var showTagEditor = false
    @State private var showPhoto = false
    @State private var showNumberPicker = false
    @State private var showMessagePicker = false

    // 오른쪽 스와이프·아래로 끌어내리기로 닫기
    @State private var dragOffset: CGSize = .zero
    @State private var dragMode = DragMode.undecided
    @State private var scrollY: CGFloat = 0

    private enum DragMode { case undecided, horizontal, vertical, ignored }

    init(contact: ContactInfo) {
        self.contact = contact
        let keys = contact.allKeys
        _notes = Query(filter: #Predicate<ContactNote> { keys.contains($0.phoneKey) },
                       sort: \.createdAt, order: .reverse)
        _calls = Query(filter: #Predicate<CallLog> { keys.contains($0.phoneKey) },
                       sort: \.calledAt, order: .reverse)
        _profiles = Query(filter: #Predicate<ContactProfile> { keys.contains($0.phoneKey) })
    }

    private var tags: [String] { profiles.first?.tags ?? [] }

    private var lastContact: Date? {
        [calls.first?.calledAt, notes.first?.createdAt].compactMap { $0 }.max()
    }

    var body: some View {
        ZStack {
            if colorScheme == .dark {
                PhoneDarkBackground()
            } else {
                LinearGradient(colors: [contact.tint.opacity(0.35), Color(.systemBackground)],
                               startPoint: .top, endPoint: .center)
                    .background(Color(.systemBackground))
                    .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                topBar
                ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 0) {
                    header
                    VStack(spacing: 20) {
                        MemoCard(notes: notes, draft: $memoDraft, focused: $memoFocused,
                                 onDelete: { context.delete($0) }, onSave: saveMemo)
                            .id("memo")
                        // 번호가 하나면 위 머리말에 보이므로, 여러 개일 때만 목록을 둔다.
                        if contact.phones.count > 1 { PhoneCard(phones: contact.phones, onCall: call) }
                        TagCard(tags: tags, onEdit: { showTagEditor = true })
                        if !calls.isEmpty { HistoryCard(calls: calls, onDelete: { context.delete($0) }) }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 32)
                    .padding(.bottom, 24)
                    }
                    .background(GeometryReader { proxy in
                        Color.clear.preference(key: ScrollOffsetKey.self,
                                               value: proxy.frame(in: .named("cardScroll")).minY)
                    })
                }
                .coordinateSpace(name: "cardScroll")
                .onPreferenceChange(ScrollOffsetKey.self) { scrollY = $0 }
                .scrollDismissesKeyboard(.interactively)
                // 아래 '메모' 버튼: 메모란으로 이동해 바로 입력
                .onChange(of: memoRequest) {
                    withAnimation(reduceMotion ? nil : .default) { scroller.scrollTo("memo", anchor: .top) }
                    memoFocused = true
                }
                }
                // 입력 중에는 키보드 위 공간을 메모에 쓴다.
                if !memoFocused { actionBar }
            }
        }
        .offset(dragOffset)
        .background(Color(.systemBackground).ignoresSafeArea())
        .simultaneousGesture(dismissGesture)
        .sensoryFeedback(.success, trigger: notes.count) { old, new in new > old }
        .sensoryFeedback(.impact, trigger: isFavorite)
        // 저장을 누르지 않고 벗어나거나 화면을 닫아도 적은 내용은 남긴다.
        .onChange(of: memoFocused) { _, isOn in if !isOn { saveMemo() } }
        .onDisappear(perform: saveMemo)
        .fullScreenCover(isPresented: $showPhoto) { PhotoViewer(contact: contact) }
        .sheet(isPresented: $showTagEditor) {
            TagEditorView(tags: tags) { newTags in
                if let profile = profiles.first {
                    profile.tags = newTags
                } else {
                    let profile = ContactProfile(phoneKey: contact.primaryKey)
                    profile.tags = newTags
                    context.insert(profile)
                }
            }
        }
        .confirmationDialog("전화할 번호", isPresented: $showNumberPicker, titleVisibility: .visible) {
            ForEach(contact.phones, id: \.self) { phone in
                Button("\(phone.label) \(phone.display)") { call(phone) }
            }
        }
        .confirmationDialog("메시지 보낼 번호", isPresented: $showMessagePicker, titleVisibility: .visible) {
            ForEach(contact.phones, id: \.self) { phone in
                Button("\(phone.label) \(phone.display)") { message(phone) }
            }
        }
    }

    private func saveMemo() {
        let text = memoDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        memoDraft = ""
        context.insert(ContactNote(phoneKey: contact.primaryKey, body: text))
    }

    /// 닫기는 왼쪽, 자주 쓰지 않는 공유·즐겨찾기는 오른쪽 위.
    private var topBar: some View {
        HStack(spacing: 0) {
            Button { dismiss() } label: { HeaderIcon(name: "chevron.down") }
                .accessibilityLabel("닫기")
            Spacer()
            ShareLink(item: ([contact.name] + contact.phones.map(\.number)).joined(separator: "\n")) {
                HeaderIcon(name: "square.and.arrow.up")
            }
            .accessibilityLabel("공유")
            Button(action: toggleFavorite) {
                HeaderIcon(name: isFavorite ? "star.fill" : "star")
                    .foregroundStyle(isFavorite ? .yellow : .primary)
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel(isFavorite ? L("즐겨찾기에서 제거") : L("즐겨찾기에 추가"))
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    /// 큰 이름이 맨 위, 그 아래 번호·회사, 생일 타일 3칸, 마지막 연락.
    private var header: some View {
        VStack(spacing: 10) {
            // 사진이 있는 연락처만 이름 위에 보여 준다.
            if contact.photo != nil {
                Button { showPhoto = true } label: { AvatarView(contact: contact, size: 96) }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("사진 크게 보기"))
            }
            Text(contact.name)
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
            if let phone = contact.phones.first {
                Text(verbatim: "\(phone.label) \(phone.display)")
                    .font(.title3.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.softText)
                    .contextMenu {
                        Button("번호 복사", systemImage: "doc.on.doc") { ContactActions.copy(phone.number) }
                    }
            }
            if !contact.company.isEmpty {
                Text(contact.company).font(.body).foregroundStyle(Color.softText)
            }
            birthdayTiles
                .padding(.top, 22)
            Text(lastContact.map { L("마지막 연락 \($0.formatted(.relative(presentation: .named).locale(LanguageManager.shared.locale)))") } ?? L("아직 연락 기록 없음"))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 10)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 28)
    }

    /// 생일(음력) · 나이(띠/별자리) · 남은 날. 출생 연도가 없으면 나이 칸에는 띠/별자리만 둔다.
    @ViewBuilder
    private var birthdayTiles: some View {
        if let next = contact.nextBirthday, let month = contact.birthday?.month, let day = contact.birthday?.day {
            let year = contact.birthday?.year.flatMap { $0 > 1900 ? $0 : nil }
            let age = year.flatMap {
                Calendar.current.dateComponents([.year], from: DateComponents(year: $0, month: month, day: day),
                                                to: Calendar.current.dateComponents([.year, .month, .day], from: .now)).year
            }
            let kind: String? = if SajuSetting.shared.isOn, let info = BirthInfo(contact.birthday) {
                "\(info.animal) \(info.animalName)"
            } else {
                StarSign(contact.birthday).map { "\($0.symbol) \($0.name)" }
            }
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 8))
                : AnyLayout(HStackLayout(spacing: 8))
            layout {
                BirthTile(title: L("생일") + (year.map { " \($0)" } ?? ""),
                          value: "\(month).\(day)", detail: contact.lunarEquivalent?.text)
                if let age {
                    BirthTile(title: L("나이"), value: "\(age)", detail: kind)
                } else if let kind {
                    BirthTile(title: SajuSetting.shared.isOn && year != nil ? L("띠") : L("별자리"), value: kind, detail: nil)
                }
                BirthTile(title: L("남은 날"), value: next.days == 0 ? L("오늘!") : "\(next.days)",
                          detail: next.days == 0 ? nil : L("unit.days"),
                          urgent: next.days <= 7)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var dismissGesture: some Gesture {
        DragGesture(minimumDistance: 40)
            .onChanged { value in
                let w = value.translation.width, h = value.translation.height
                if dragMode == .undecided {
                    // 방향이 분명할 때만 닫기 동작으로 본다(대각선·스크롤 중 오작동 방지)
                    if abs(w) > abs(h) * 2 {
                        dragMode = w > 0 ? .horizontal : .ignored
                    } else {
                        // 세로 스크롤은 닫기 동작으로 쓰지 않는다(스크롤 중 닫힘 방지). 닫기는 오른쪽 스와이프나 ⌄ 버튼.
                        dragMode = .ignored
                    }
                }
                switch dragMode {
                case .horizontal: dragOffset = CGSize(width: max(0, w), height: 0)
                case .vertical: dragOffset = CGSize(width: 0, height: max(0, h))
                default: break
                }
            }
            .onEnded { value in
                let close = (dragMode == .horizontal && (value.translation.width > 170 || value.predictedEndTranslation.width > 450))
                dragMode = .undecided
                if close {
                    dismiss()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3)) { dragOffset = .zero }
                }
            }
    }

    private var isFavorite: Bool { profiles.first?.isFavorite ?? false }

    private func toggleFavorite() {
        if let profile = profiles.first {
            profile.isFavorite.toggle()
        } else {
            let profile = ContactProfile(phoneKey: contact.primaryKey)
            profile.isFavorite = true
            context.insert(profile)
        }
    }

    private var actionBar: some View {
        HStack(alignment: .top, spacing: 28) {
            Button {
                if contact.phones.count > 1 {
                    showMessagePicker = true
                } else if let phone = contact.phones.first {
                    message(phone)
                }
            } label: { CircleLabel(symbol: "message.fill", title: "메시지") }
            .disabled(contact.phones.isEmpty)
            Button {
                // 탭하면 첫 번호로 바로 건다. 다른 번호는 길게 눌러 고른다.
                if let phone = contact.phones.first { call(phone) }
            } label: { CircleLabel(symbol: "phone.fill", title: "전화", fill: Color.callGreen) }
            .disabled(contact.phones.isEmpty)
            .contextMenu {
                if contact.phones.count > 1 {
                    ForEach(contact.phones, id: \.self) { phone in
                        Button("\(phone.label) \(phone.display)") { call(phone) }
                    }
                }
            }
            Button { memoRequest += 1 } label: { CircleLabel(symbol: "square.and.pencil", title: "메모") }
        }
        .buttonStyle(PressDimStyle())
        .padding(.top, 14)
        .padding(.bottom, 8)
    }

    /// 시스템 메시지 앱으로 넘긴다(앱은 문자를 읽거나 보내지 않는다).
    private func message(_ phone: PhoneEntry) {
        let number = phone.number.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "sms:\(number)") { openURL(url) }
    }

    private func call(_ phone: PhoneEntry) {
        let key = phone.key.isEmpty ? contact.primaryKey : phone.key
        PendingCall.shared.begin(key: key, name: contact.name)
        let dial = phone.number.filter { $0.isNumber || $0 == "+" }
        if let url = URL(string: "tel://\(dial)") { openURL(url) }
    }
}

private struct ScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// 연락처 사진 전체 화면. 손가락을 벌리거나 두 번 눌러 확대하고, ✕ 또는 아래로 밀어 닫는다.
private struct PhotoViewer: View {
    let contact: ContactInfo
    @Environment(\.dismiss) private var dismiss
    /// 원본을 읽기 전에는 목록용 작은 사진을 보여 준다.
    @State private var original: Data?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if let data = original ?? contact.photo, let image = UIImage(data: data) {
                ZoomableImage(image: image, label: contact.name) { dismiss() }
                    .ignoresSafeArea()
            }
            Button { dismiss() } label: { HeaderIcon(name: "xmark") }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .accessibilityLabel("닫기")
        }
        .accessibilityAction(.escape) { dismiss() }
        .task {
            let id = contact.id
            original = await Task.detached {
                let keys = [CNContactImageDataKey as CNKeyDescriptor]
                return (try? CNContactStore().unifiedContact(withIdentifier: id, keysToFetch: keys))?.imageData
            }.value
        }
    }
}

/// 사진 앱처럼 확대·이동되는 이미지. 확대하지 않은 상태에서 아래로 당기면 `onClose`.
private struct ZoomableImage: UIViewRepresentable {
    let image: UIImage
    let label: String
    let onClose: () -> Void

    func makeUIView(context: Context) -> ZoomScrollView { ZoomScrollView() }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        view.onClose = onClose
        view.imageView.accessibilityLabel = label
        view.show(image)
    }
}

private final class ZoomScrollView: UIScrollView, UIScrollViewDelegate {
    let imageView = UIImageView()
    var onClose: () -> Void = {}
    private var laidOutSize = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        maximumZoomScale = 5
        alwaysBounceVertical = true
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image
        addSubview(imageView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// 같은 크기의 사진이면 확대 상태를 그대로 둔다.
    func show(_ image: UIImage) {
        guard imageView.image?.size != image.size else { return }
        imageView.image = image
        laidOutSize = .zero
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != laidOutSize, let size = imageView.image?.size, size.width > 0, bounds.width > 0 {
            laidOutSize = bounds.size
            zoomScale = 1
            let ratio = min(bounds.width / size.width, bounds.height / size.height)
            imageView.frame = CGRect(x: 0, y: 0, width: size.width * ratio, height: size.height * ratio)
            contentSize = imageView.frame.size
        }
        center()
    }

    /// 화면보다 작은 방향은 가운데에 둔다.
    private func center() {
        let x = max(0, (bounds.width - imageView.frame.width) / 2)
        let y = max(0, (bounds.height - imageView.frame.height) / 2)
        contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { center() }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if zoomScale <= 1, contentOffset.y + contentInset.top < -90 { onClose() }
    }

    @objc private func toggleZoom(_ gesture: UITapGestureRecognizer) {
        let animated = !UIAccessibility.isReduceMotionEnabled
        if zoomScale > 1 {
            setZoomScale(1, animated: animated)
        } else {
            let point = gesture.location(in: imageView)
            let size = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
            zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2,
                            width: size.width, height: size.height), animated: animated)
        }
    }
}

/// 생일 정보 한 칸: 작은 제목, 큰 값, 작은 설명
private struct BirthTile: View {
    let title: String
    let value: String
    let detail: String?
    var urgent = false

    var body: some View {
        VStack(spacing: 4) {
            Text(verbatim: title).font(.footnote).foregroundStyle(Color.softText)
            Text(verbatim: value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(urgent ? Color.urgent : Color.primary)
            if let detail { Text(verbatim: detail).font(.footnote).foregroundStyle(Color.softText) }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, 6)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// 통화 화면의 원형 버튼: 유리 원(또는 색 원) 아래에 이름.
private struct CircleLabel: View {
    let symbol: String
    let title: LocalizedStringKey
    var fill: Color?
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(fill == nil ? Color.primary : .white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 76, height: 76)
                .background { circle }
            Text(title).font(.subheadline).foregroundStyle(.primary)
        }
        .frame(minWidth: 84)
        .contentShape(Rectangle())
        .opacity(isEnabled ? 1 : 0.4) // 번호가 없으면 흐리게
    }

    @ViewBuilder
    private var circle: some View {
        if let fill {
            Circle().fill(fill)
        } else if colorScheme == .light {
            Circle().fill(Color.primary.opacity(0.12))
        } else if #available(iOS 26.0, *) {
            Circle().fill(.clear).glassEffect(.regular, in: .circle)
        } else {
            Circle().fill(.white.opacity(0.14))
                .overlay(Circle().strokeBorder(.white.opacity(0.2)))
        }
    }
}

private struct PressDimStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
    }
}
