import AppKit
import SwiftUI
private typealias ViewState<T> = SwiftUI.State<T>

private extension Color {
    static let paper = Color(nsColor: .textBackgroundColor)
    static let ink = Color(nsColor: .labelColor).opacity(0.90)
    static let muted = Color(nsColor: .labelColor).opacity(0.70)
    static let faint = Color(nsColor: .labelColor).opacity(0.11)
    static let tintInk = Color(nsColor: NSColor(name: nil) { style in
        style.bestMatch(from: [.aqua,.darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 0.65, green: 0.79, blue: 1.0, alpha: 1)
            : NSColor(srgbRed: 0.14, green: 0.33, blue: 0.68, alpha: 1)
    })
    static let action = Color(red: 0.20, green: 0.40, blue: 0.81)
    static let tintFill = Color(red: 0.32, green: 0.55, blue: 1.0).opacity(0.15)
    static let wash = Color(nsColor: .labelColor).opacity(0.055)
}

struct EditorView: View {
    @ObservedObject var model: Editor
    @FocusState private var addingSite: Bool
    @ViewState<String?> private var hoverSite = nil
    @Namespace private var selection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    private let fullDays = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
    private let title = Font.system(size: 17, weight: .semibold)

    var body: some View {
        VStack(spacing: 0) {
            if let error = model.readFailure {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle").font(.largeTitle)
                    Text("Couldn’t open the schedule").font(.headline)
                    Text(error).multilineTextAlignment(.center)
                    Button("Try Again") { model.load() }
                }.padding(30)
            } else {
                VStack(alignment: .leading, spacing: 30) {
                    workSection
                    siteSection
                }.padding(.horizontal, 28).padding(.top, 19).padding(.bottom, 14)
                Color.faint.frame(height: 1)
                actions
            }
        }
        .font(.system(size: 13)).foregroundStyle(Color.ink)
        .frame(width: 482)
        .fixedSize(horizontal: false, vertical: true)
        .background(Color.paper)
        .disabled(model.saving)
        .onReceive(Timer.publish(every: 10, on: .main, in: .common).autoconnect()) { model.now = $0 }
        .onChange(of: model.entry) { _,_ in model.errorText = nil }
        .onChange(of: model.value) { _,_ in if model.notice == "Schedule saved" { model.notice = nil } }
    }

    private func property(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).frame(width: 16).accessibilityHidden(true)
            Text(text)
        }.foregroundStyle(Color.muted).frame(width: 92, alignment: .leading)
    }

    private var workSection: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("Work schedule").font(title)
                Spacer()
                let work = model.original.isWork(model.now)
                HStack(spacing: 5) {
                    Image(systemName: model.active ? (work ? "sun.max" : "moon") : "pause.circle").foregroundStyle(Color.tintInk)
                    Text(model.active ? (work ? "Work hours now" : "Off hours now") : "Schedule inactive")
                }.font(.system(size: 12)).foregroundStyle(Color.muted).accessibilityElement(children: .combine)
            }.padding(.bottom, 4)
            HStack(spacing: 6) {
                property("calendar", "Days")
                ForEach(0..<7, id: \.self) { i in
                    let chosen = model.value.days.contains(i+1)
                    Button { model.toggleDay(i+1) } label: {
                        Text(days[i]).font(.system(size: 12, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(InkButton(kind: chosen ? .selected : .outline))
                    .accessibilityLabel(fullDays[i]).accessibilityValue(chosen ? "Workday" : "Off day")
                    .accessibilityAddTraits(chosen ? [.isSelected] : [])
                    .help(chosen ? "Make \(fullDays[i]) an off day" : "Make \(fullDays[i]) a workday")
                }
            }
            HStack(spacing: 6) {
                property("clock", "Hours")
                time("Work starts", $model.value.start)
                Image(systemName: "arrow.right").font(.system(size: 12)).foregroundStyle(Color.muted)
                    .padding(.horizontal, 4).accessibilityHidden(true)
                time("Work ends", $model.value.end)
                if model.value.start > model.value.end {
                    Text("Next day").font(.system(size: 11)).foregroundStyle(Color.muted)
                }
            }
        }
    }

    private func time(_ name: String, _ minutes: Binding<Int>) -> some View {
        // Anchor to a normal local day. AppKit's accessibility value uses the
        // system time zone even when a DatePicker overrides the display zone.
        let calendar = Calendar(identifier: .gregorian)
        let bind = Binding<Date>(get: {
            calendar.date(from: DateComponents(year: 2024, month: 1, day: 15,
                                               hour: minutes.wrappedValue / 60,
                                               minute: minutes.wrappedValue % 60))!
        }, set: {
            minutes.wrappedValue = calendar.component(.hour, from: $0) * 60 + calendar.component(.minute, from: $0)
        })
        return HStack(spacing: 5) {
            TimeField(value: bind, name: name).fixedSize()
            Menu {
                ForEach(0..<24, id: \.self) { hour in
                    Menu(String(format: "%02d:00", hour)) {
                        ForEach([0,15,30,45],id: \.self) { min in
                            Button(String(format: "%02d:%02d", hour, min)) { minutes.wrappedValue = hour*60+min }
                        }
                    }
                }
            } label: {
                Image(systemName: "chevron.down").font(.system(size: 10,weight: .medium))
                    .foregroundStyle(Color.muted).frame(width: 16,height: 24)
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
             .accessibilityLabel("Choose a time for \(name.lowercased())")
        }
        .frame(width: 98, height: 33)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Color.faint, lineWidth: 1))
        .help("Edit the hour and minute, or choose a time from the menu.")
    }

    private var siteSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Blocked websites").font(title).padding(.bottom, 7)
            HStack(spacing: 24) {
                ForEach(Group.allCases) { group in
                    let chosen = model.list == group
                    Button { model.select(group) } label: {
                        HStack(spacing: 7) {
                            Text(group.name).fontWeight(chosen ? .semibold : .regular)
                            Text("\(model.value[group].count)").font(.system(size: 12)).foregroundStyle(Color.muted)
                        }
                        .foregroundStyle(chosen ? Color.tintInk : Color.muted)
                        .padding(.horizontal, 2).frame(height: 36)
                        .overlay(alignment: .bottom) {
                            if chosen { Color.tintInk.frame(height: 2).matchedGeometryEffect(id: "tab", in: selection) }
                        }
                    }.buttonStyle(InkButton(kind: .plain))
                        .accessibilityAddTraits(chosen ? [.isSelected] : [])
                }
                Spacer(minLength: 0)
            }.background(alignment: .bottom) { Color.faint.frame(height: 1) }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: model.list)
            let sites = model.value[model.list]
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if sites.isEmpty {
                            Text("No websites in this list").foregroundStyle(Color.muted)
                                .frame(height: 35).padding(.leading, 3)
                        }
                        ForEach(sites, id: \.self) { site in
                            siteRow(site).id(site)
                        }
                    }
                }.frame(height: CGFloat(35 * min(2, max(1, sites.count)))).padding(.top, 5)
                .onChange(of: sites.first) { _, first in if let first { reader.scrollTo(first, anchor: .top) } }
                .id(model.list)
            }
            entryRow
            if sites.count < 2 { Color.clear.frame(height: 35) }
        }
    }

    private var entryRow: some View {
        HStack(spacing: 9) {
            Image(systemName: "plus").foregroundStyle(Color.tintInk).frame(width: 18)
            TextField("", text: $model.entry, prompt: Text("Add a website…").foregroundColor(.muted))
                .textFieldStyle(.plain).focused($addingSite)
                .onSubmit { if model.add() { addingSite = true } }
                .accessibilityLabel("Add a website to \(model.list.name)")
                .help("Paste a domain or URL. The rule applies to the whole website.")
            if !model.entry.isEmpty {
                Button { if model.add() { addingSite = true } } label: {
                    HStack(spacing: 5) {
                        Text("Add")
                        Image(systemName: "return").font(.system(size: 10))
                    }.font(.system(size: 12,weight: .medium)).padding(.horizontal, 8).frame(height: 23)
                }.buttonStyle(InkButton(kind: .outline))
            }
        }.padding(.horizontal, 5).frame(height: 35)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(addingSite ? Color.wash : .clear))
        .contentShape(Rectangle()).onTapGesture { addingSite = true }
    }

    private func siteRow(_ site: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: "globe").foregroundStyle(Color.muted).frame(width: 18).accessibilityHidden(true)
            Text(site).lineLimit(1).truncationMode(.middle).help(site)
            Spacer(minLength: 2)
            Menu {
                ForEach(Group.allCases.filter { $0 != model.list }) { group in
                    Button("Move to \(group.name)") {
                        model.value.move(site, to: group)
                        model.announce("Moved to \(group.name)")
                    }
                }
            } label: {
                Image(systemName: "ellipsis").frame(width: 22,height: 24).contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("Move \(site)").help("Move \(site) to another list")
            Button { model.value.move(site, to: nil) } label: {
                Image(systemName: "xmark").font(.system(size: 11,weight: .medium)).foregroundStyle(Color.muted)
                    .frame(width: 23, height: 23)
            }.buttonStyle(InkButton(kind: .plain))
                .accessibilityLabel("Remove \(site)").help("Remove \(site)")
        }.frame(height: 35).padding(.horizontal, 5)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(hoverSite == site ? Color.wash : .clear))
            .onHover { hoverSite = $0 ? site : nil }
    }

    @ViewBuilder private var hint: some View {
        if let message = model.errorText ?? model.validation {
            Text(message).foregroundStyle(.red)
        } else if model.saving {
            HStack { ProgressView().controlSize(.small); Text("Saving…") }
        } else if let notice = model.notice {
            Text(notice)
        } else if model.dirty {
            Text("Unsaved changes")
        } else {
            Label(model.active ? "Schedule active" : "Applies to this Mac", systemImage: model.active ? "checkmark.circle" : "desktopcomputer")
        }
    }
    private var actions: some View {
        HStack(spacing: 10) {
            hint.font(.system(size: 12)).foregroundStyle(Color.muted).lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 3)
            if model.dirty {
                Button { model.reset() } label: {
                    Text("Revert").padding(.horizontal, 10).frame(height: 32)
                }.buttonStyle(InkButton(kind: .plain))
            }
            Button {
                addingSite = false
                model.save()
            } label: {
                Text(model.active ? "Save changes" : "Enable schedule").fontWeight(.medium)
                    .padding(.horizontal, 16).frame(height: 34)
            }
            .keyboardShortcut("s", modifiers: .command)
            .buttonStyle(InkButton(kind: .solid)).disabled(!model.canSave)
            .help("Save for all users on this Mac with administrator approval")
        }.padding(.horizontal, 28).frame(height: 68)
    }
}

private struct InkButton: ButtonStyle {
    enum Kind { case plain, outline, selected, solid }
    let kind: Kind
    @Environment(\.isEnabled) private var enabled
    @ViewState<Bool> private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        let fill: Color = switch kind {
        case .selected: .tintFill
        case .solid: enabled ? .action : .wash
        default: hovering && enabled ? .wash : .clear
        }
        let text: Color = switch kind {
        case .selected: .tintInk
        case .solid: enabled ? .white : .muted
        case .outline: .muted
        case .plain: .ink
        }
        configuration.label
            .foregroundStyle(text)
            .background(shape.fill(fill))
            .overlay(shape.strokeBorder(kind == .outline ? Color.faint : .clear))
            .opacity(configuration.isPressed ? 0.68 : hovering && enabled ? 0.86 : 1)
            .contentShape(shape).onHover { hovering = $0 }
    }
}

private struct TimeField: NSViewRepresentable {
    @Binding var value: Date
    let name: String
    func makeCoordinator() -> Coordinator { Coordinator($value) }
    func makeNSView(context: Context) -> NSDatePicker {
        let picker = NSDatePicker()
        picker.datePickerStyle = .textField
        picker.datePickerElements = .hourMinute
        picker.locale = Locale(identifier: "en_GB")
        picker.isBezeled = false
        picker.isBordered = false
        picker.drawsBackground = false
        picker.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        picker.setAccessibilityLabel(name)
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.edit(_:))
        return picker
    }
    func updateNSView(_ picker: NSDatePicker, context: Context) {
        context.coordinator.value = $value
        if picker.dateValue != value { picker.dateValue = value }
    }
    @MainActor final class Coordinator: NSObject {
        var value: Binding<Date>
        init(_ value: Binding<Date>) { self.value = value }
        @objc func edit(_ sender: NSDatePicker) { value.wrappedValue = sender.dateValue }
    }
}
