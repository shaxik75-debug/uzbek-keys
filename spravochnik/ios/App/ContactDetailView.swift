import SwiftUI
import UIKit

struct ContactDetailView: View {
    @EnvironmentObject var store: Store
    @Environment(\.openURL) private var openURL
    let contact: Contact
    @State private var copied: String?

    var body: some View {
        let st = store.state(of: contact)
        ScrollView {
            VStack(spacing: 14) {
                // шапка
                VStack(spacing: 10) {
                    Avatar(name: contact.name, colorKey: contact.department, size: 96, state: st)
                    Text(contact.name)
                        .font(.title2.weight(.bold)).foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    if !contact.position.isEmpty {
                        Text(contact.position).font(.subheadline).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
                    }
                    HStack(spacing: 8) {
                        if !contact.department.isEmpty {
                            Text(contact.department)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.color(for: contact.department))
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(Capsule().fill(Theme.color(for: contact.department).opacity(0.15)))
                        }
                        if st != .unknown {
                            HStack(spacing: 5) {
                                Circle().fill(st.color).frame(width: 7, height: 7)
                                Text(st.title)
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(st.color)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Capsule().fill(st.color.opacity(0.15)))
                        }
                    }
                }
                .padding(.top, 8)

                quickActions

                if !contact.ext.isEmpty {
                    NumberCard(title: "Внутренний", value: contact.ext, icon: "phone.connection.fill", color: Theme.accent) {
                        if store.pbxConfigured && !store.myExt.isEmpty && store.myExt != contact.ext {
                            ActionButton(title: "С рабочего", icon: "desktopcomputer", color: Theme.accent) {
                                Task { await store.dialFromDesk(contact.ext) }
                            }
                        }
                        ActionButton(title: "Копировать", icon: "doc.on.doc", color: Theme.text2) { copy(contact.ext) }
                    }
                }
                if !contact.city.isEmpty {
                    NumberCard(title: "Городской", value: contact.city, icon: "building.2.fill", color: Theme.green) {
                        ActionButton(title: "Позвонить", icon: "phone.fill", color: Theme.green) { call(contact.city) }
                        if store.pbxConfigured && !store.myExt.isEmpty {
                            ActionButton(title: "С рабочего", icon: "desktopcomputer", color: Theme.accent) {
                                Task { await store.dialFromDesk(contact.city) }
                            }
                        }
                        ActionButton(title: "Копировать", icon: "doc.on.doc", color: Theme.text2) { copy(contact.city) }
                    }
                }
                if !contact.mobile.isEmpty {
                    NumberCard(title: "Мобильный", value: contact.mobile, icon: "iphone", color: Theme.cyan) {
                        ActionButton(title: "Позвонить", icon: "phone.fill", color: Theme.green) { call(contact.mobile) }
                        ActionButton(title: "SMS", icon: "message.fill", color: Theme.cyan) { open("sms:" + dialable(contact.mobile)) }
                        ActionButton(title: "Telegram", icon: "paperplane.fill", color: Theme.accent) {
                            open("https://t.me/+" + dialable(contact.mobile).replacingOccurrences(of: "+", with: ""))
                        }
                        ActionButton(title: "Копировать", icon: "doc.on.doc", color: Theme.text2) { copy(contact.mobile) }
                    }
                }
                if !contact.email.isEmpty {
                    NumberCard(title: "Почта", value: contact.email, icon: "envelope.fill", color: Theme.orange) {
                        ActionButton(title: "Написать", icon: "envelope.fill", color: Theme.orange) { open("mailto:" + contact.email) }
                        ActionButton(title: "Копировать", icon: "doc.on.doc", color: Theme.text2) { copy(contact.email) }
                    }
                }
                if !contact.note.isEmpty {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Заметка").font(.caption.weight(.semibold)).foregroundStyle(Theme.text3)
                            Text(contact.note).foregroundStyle(Theme.text)
                        }
                    }
                }
                if contact.ext.isEmpty && contact.city.isEmpty && contact.mobile.isEmpty && contact.email.isEmpty {
                    Text("Нет номеров").foregroundStyle(Theme.text2).padding(.top, 20)
                }
            }
            .padding(16)
        }
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let c = copied {
                Text("Скопировано: \(c)")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Capsule().fill(Theme.card2))
                    .overlay(Capsule().stroke(Theme.border))
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay {
            if store.dialing {
                ProgressView("Соединяю…")
                    .padding(20)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card2))
            }
        }
    }

    // большие круглые кнопки: позвонить, сообщение, почта
    @ViewBuilder private var quickActions: some View {
        let phone = contact.mobile.isEmpty ? contact.city : contact.mobile
        HStack(spacing: 14) {
            if !phone.isEmpty {
                RoundAction(title: "Позвонить", icon: "phone.fill", color: Theme.green) { call(phone) }
            }
            if !contact.ext.isEmpty && store.pbxConfigured && !store.myExt.isEmpty && store.myExt != contact.ext {
                RoundAction(title: "С рабочего", icon: "phone.arrow.up.right.fill", color: Theme.accent) {
                    Task { await store.dialFromDesk(contact.ext) }
                }
            }
            if !contact.mobile.isEmpty {
                RoundAction(title: "SMS", icon: "message.fill", color: Theme.cyan) { open("sms:" + dialable(contact.mobile)) }
            }
            if !contact.email.isEmpty {
                RoundAction(title: "Почта", icon: "envelope.fill", color: Theme.orange) { open("mailto:" + contact.email) }
            }
        }
    }

    private func dialable(_ s: String) -> String { s.filter { $0.isNumber || $0 == "+" } }

    private func call(_ number: String) { open("tel:" + dialable(number)) }

    private func open(_ s: String) {
        if let u = URL(string: s) { openURL(u) }
    }

    private func copy(_ s: String) {
        UIPasteboard.general.string = s
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation { copied = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { withAnimation { if copied == s { copied = nil } } }
    }
}

struct RoundAction: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(LinearGradient(colors: [color, color.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .shadow(color: color.opacity(0.45), radius: 10, y: 4)
                Text(title).font(.caption).foregroundStyle(Theme.text2)
            }
        }
        .buttonStyle(.plain)
    }
}

struct NumberCard<Actions: View>: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    @ViewBuilder var actions: Actions

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: icon)
                        .foregroundStyle(color)
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 10).fill(color.opacity(0.15)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.text3)
                        Text(value).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(.white)
                            .textSelection(.enabled).monospacedDigit()
                    }
                    Spacer()
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { actions }
                }
            }
        }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(Capsule().fill(color.opacity(0.14)))
        }
        .buttonStyle(.plain)
    }
}
