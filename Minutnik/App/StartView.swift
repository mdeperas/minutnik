import SwiftUI

struct StartView: View {
    let environment: AppEnvironment
    @State private var session: SessionModel?
    @State private var readingAbout = false
    @State private var musicTrack: MusicTrack = .none
    @State private var palette: Palette
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 48

    init(environment: AppEnvironment) {
        self.environment = environment
        _palette = State(initialValue: environment.palette)
    }

    private var tension: StageLook { palette.look(.tension) }
    private var relaxation: StageLook { palette.look(.relaxation) }

    var body: some View {
        NavigationStack {
            GeometryReader { screen in
                ScrollView {
                    content
                        .frame(minHeight: screen.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .background(StarrySky(still: session != nil || readingAbout))
            .navigationDestination(item: $session) { SessionView(model: $0) }
            .navigationDestination(isPresented: $readingAbout) { ReadingView(text: environment.about) }
        }
        .environment(\.palette, palette)
        .preferredColorScheme(palette.isDark ? .dark : .light)
        .tint(Color(palette.accent))
        .onAppear { musicTrack = environment.musicTrack }
        .task { await environment.notifier.requestAuthorization() }
        .loggedScreen("start")
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 20) {
            header
            Text("Wybierz zestaw")
                .font(.title3.bold())
                .foregroundStyle(Color(palette.text))
            setCards
            musicPicker
            palettePicker
            aboutButton
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Text(environment.version.label)
                .font(.footnote)
                .foregroundStyle(Color(palette.secondaryText))
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("start.version")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("TRENING ROZLUŹNIANIA")
                .font(.subheadline.bold())
                .tracking(1.5)
                .foregroundStyle(Color(tension.label))
            Text("Minutnik")
                .font(.system(size: titleSize, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(LinearGradient(colors: [Color(tension.label), Color(relaxation.label)], startPoint: .leading, endPoint: .trailing))
                .accessibilityIdentifier("start.title")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { legend }
                VStack(alignment: .leading, spacing: 4) { legend }
            }
            .font(.body)
            .foregroundStyle(Color(palette.text))
            .accessibilityElement(children: .combine)
        }
        .padding(.top, 12)
    }

    @ViewBuilder
    private var legend: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(tension.stroke)).frame(width: 12, height: 12)
            Text("napinanie")
        }
        HStack(spacing: 8) {
            Circle().fill(Color(relaxation.stroke)).frame(width: 12, height: 12)
            Text("rozluźnienie")
        }
    }

    private var musicPicker: some View {
        choiceRow("Muzyka") {
            ForEach(MusicTrack.allCases) { track in
                choice(track.label, chosen: track == musicTrack, id: "start.music.\(track.rawValue)") {
                    musicTrack = track
                    environment.musicTrack = track
                }
            }
        }
    }

    private var palettePicker: some View {
        choiceRow("Wygląd") {
            ForEach(Palette.allCases) { option in
                choice(option.label, chosen: option == palette, id: "start.palette.\(option.rawValue)") {
                    palette = option
                    environment.palette = option
                }
            }
        }
    }

    private func choiceRow<Choices: View>(_ title: String, @ViewBuilder choices: () -> Choices) -> some View {
        let label = Text(title).font(.headline).foregroundStyle(Color(palette.text))
        let options = choices()
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) { label; options }
            VStack(alignment: .leading, spacing: 6) {
                label
                HStack(spacing: 6) { options }
            }
            VStack(alignment: .leading, spacing: 6) {
                label
                VStack(alignment: .leading, spacing: 6) { options }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private func choice(_ label: String, chosen: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.subheadline.bold())
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Color(chosen ? palette.text : palette.secondaryText))
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .background(Capsule().fill(chosen ? Color(tension.fill).opacity(0.3) : Color(palette.card)))
                .overlay(Capsule().strokeBorder(chosen ? Color(tension.stroke) : Color(palette.cardLine), lineWidth: 1))
        }
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private var aboutButton: some View {
        Button { readingAbout = true } label: {
            Text("O ćwiczeniu ›")
                .font(.headline)
                .foregroundStyle(Color(tension.label))
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .background(Capsule().fill(Color(palette.card)))
                .overlay(Capsule().strokeBorder(Color(palette.cardLine), lineWidth: 1))
        }
        .accessibilityIdentifier("start.about")
    }

    @ViewBuilder
    private var setCards: some View {
        switch environment.catalog {
        case .success(let catalog):
            ForEach(Array(catalog.sets.enumerated()), id: \.offset) { index, set in
                let look = index.isMultiple(of: 2) ? tension : relaxation
                Button { session = environment.makeSession(set) } label: {
                    SetCard(name: set.name, facts: [PhaseText.minutes(of: set)], look: look, palette: palette)
                }
                .buttonStyle(PressedCardStyle(color: Color(look.fill)))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(set.name), \(PhaseText.summary(of: set))")
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("start.set.\(index)")
            }
        case .failure(let error):
            Text(error.localizedDescription).foregroundStyle(.red)
        }
    }
}

private struct SetCard: View {
    let name: String
    let facts: [String]
    let look: StageLook
    let palette: Palette
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title) private var nameSize: CGFloat = 32

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            VStack(alignment: .leading, spacing: 10) {
                Text(name)
                    .font(.system(size: nameSize, weight: .heavy))
                    .foregroundStyle(Color(palette.text))
                HStack(spacing: 8) {
                    ForEach(facts, id: \.self) { fact in
                        Text(fact)
                            .font(.headline)
                            .foregroundStyle(Color(look.label))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color(look.fill).opacity(0.2)))
                    }
                }
            }
            Spacer(minLength: 0)
            Text("Start ›")
                .font(.title3.weight(.heavy))
                .foregroundStyle(Color(palette.onFill))
                .padding(.horizontal, 18)
                .frame(minHeight: 48)
                .background(Capsule().fill(Color(look.fill)))
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 24).fill(Color(palette.surface))
                RoundedRectangle(cornerRadius: 24)
                    .fill(LinearGradient(colors: [Color(look.fill).opacity(0.28), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
        )
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color(look.stroke), lineWidth: 2))
        .contentShape(RoundedRectangle(cornerRadius: 24))
    }
}

private struct PressedCardStyle: ButtonStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(color.opacity(0.45))
                    .offset(y: configuration.isPressed ? 2 : 6)
            )
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

extension SessionModel: Hashable {
    nonisolated static func == (lhs: SessionModel, rhs: SessionModel) -> Bool { lhs === rhs }
    nonisolated func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}
