import SwiftUI

struct SessionView: View {
    let model: SessionModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase
    @State private var figureZoomed = false
    @State private var zoomToken = 0
    @State private var instructionsExpanded = false
    @State private var dragOffset = 0.0
    @State private var cardWidth = 390.0
    @State private var turning = false
    @FocusState private var cardFocused: Bool
    @Namespace private var figureSpace

    var body: some View {
        VStack(spacing: 16) {
            header
                .frame(maxWidth: .infinity)
                .layoutPriority(3)
            ring
                .frame(minHeight: 120, maxHeight: model.currentBreath == nil ? 192 : 320)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("session.ring")
                .layoutPriority(2)
            HStack(spacing: 16) {
                figure
                relaxationClock
            }
            .layoutPriority(2)
            upcoming
            instructions
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("session.instructions")
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding()
        .contentShape(Rectangle())
        .onTapGesture { model.pausePreview() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("session.card")
        .offset(x: dragOffset)
        .gesture(swipe)
        .overlay(alignment: .leading) { chevron(.previous) }
        .overlay(alignment: .trailing) { chevron(.next) }
        .onGeometryChange(for: Double.self) { $0.size.width } action: { cardWidth = $0 }
        .focusable()
        .focusEffectDisabled()
        .focused($cardFocused)
        .onKeyPress(.leftArrow) { turnByKey(.previous) }
        .onKeyPress(.rightArrow) { turnByKey(.next) }
        .onAppear { cardFocused = true }
        .onChange(of: scenePhase, initial: true) { _, phase in model.sceneChanged(isActive: phase == .active) }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                carouselDots
                controls
            }
            .padding()
        }
        .overlay { expandedInstructions }
        .overlay { zoomedFigure }
        .onChange(of: model.currentStep) { instructionsExpanded = false }
        .background(StarrySky())
        .foregroundStyle(Color(palette.text))
        .navigationTitle(model.setName)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!model.allowsLeaving)
        .toolbar { musicToggle }
        .onChange(of: model.currentFigureName) { closeFigure() }
        .onDisappear { model.stop() }
        .loggedScreen("sesja")
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 20) {
                if let position = model.currentGroupPosition {
                    Text(position).accessibilityIdentifier("session.groupPosition")
                }
                Text("Zostało \(ClockText.minutesSeconds(model.remainingInSession))")
                    .monospacedDigit()
                    .accessibilityLabel("Cała sesja: \(ClockText.minutesSeconds(model.remainingInSession))")
                    .accessibilityIdentifier("session.remainingSession")
            }
            .font(.subheadline)
            .foregroundStyle(Color(palette.secondaryText))
            if let group = model.currentGroupName {
                Text(group).font(.title.bold())
                    .accessibilityIdentifier("session.group")
            }
        }
        .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private var upcoming: some View {
        if let text = model.currentPreview?.summary ?? model.upcomingGroup?.teaser {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Color(palette.secondaryText))
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("session.upcoming")
        }
    }

    @ViewBuilder
    private var ring: some View {
        if let step = model.currentStep, model.currentPreview != nil, let duration = model.currentPhaseDuration {
            PhaseRing(
                look: PhaseLook(phaseName: GroupPreview.label, remaining: model.remainingInPhase, duration: duration, reduceMotion: true),
                phaseName: GroupPreview.label,
                remainingLabel: GroupPreview.startsIn(model.remainingInPhase)
            )
            .appearsAtOnce(id: step)
        } else if let step = model.currentStep, let breath = model.currentBreath {
            BreathRing(breath: breath, reduceMotion: reduceMotion)
                .appearsAtOnce(id: step)
        } else if let step = model.currentStep, let phase = model.currentPhaseName, let duration = model.currentPhaseDuration {
            PhaseRing(
                look: PhaseLook(phaseName: phase, remaining: model.remainingInPhase, duration: duration, reduceMotion: reduceMotion),
                phaseName: phase,
                remainingLabel: "Zostało \(ClockText.minutesSeconds(model.remainingInPhase))"
            )
            .appearsAtOnce(id: step)
        } else {
            IdleRing(label: stateLabel)
        }
    }

    @ViewBuilder
    private var relaxationClock: some View {
        if model.currentBreath != nil, let phase = model.currentPhaseName, let duration = model.currentPhaseDuration {
            VStack(spacing: 8) {
                Text(phase.uppercased())
                    .font(.headline.bold())
                    .tracking(1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityLabel(phase)
                    .foregroundStyle(Color(palette.look(.relaxation).label))
                    .accessibilityIdentifier("session.phase")
                ZStack {
                    SmallPhaseRing(
                        remainingFraction: PhaseLook(phaseName: phase, remaining: model.remainingInPhase, duration: duration, reduceMotion: true).remainingFraction,
                        color: Color(palette.look(.relaxation).stroke)
                    )
                    .appearsAtOnce(id: model.currentStep)
                    Text(ClockText.minutesSeconds(model.remainingInPhase))
                        .font(.title2.bold())
                        .monospacedDigit()
                        .accessibilityLabel("Zostało \(ClockText.minutesSeconds(model.remainingInPhase))")
                        .accessibilityIdentifier("session.remainingPhase")
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var figure: some View {
        if let name = model.currentFigureName {
            Image(name)
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .frame(maxWidth: .infinity)
                .modifier(FigureMatch(id: name, space: figureSpace, isSource: !figureZoomed, enabled: !reduceMotion))
                .opacity(figureZoomed ? 0 : 1)
                .id(name)
                .transition(reduceMotion ? .identity : .opacity)
                .onTapGesture { toggleFigure() }
                .accessibilityRemoveTraits(.isButton)
                .accessibilityAddTraits(.isImage)
                .accessibilityAction { toggleFigure() }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: name)
                .accessibilityLabel(model.currentFigureKind == .tension ? "Rycina: napięcie" : "Rycina: rozluźnienie")
                .accessibilityValue(name)
                .accessibilityIdentifier("session.figure")
        }
    }

    @ViewBuilder
    private var zoomedFigure: some View {
        if figureZoomed, let name = model.currentFigureName {
            ZStack {
                Color.black.opacity(0.75).ignoresSafeArea()
                    .transition(.opacity)
                Image(name)
                    .resizable()
                    .scaledToFit()
                    .modifier(FigureMatch(id: name, space: figureSpace, isSource: true, enabled: !reduceMotion))
                    .padding(24)
                    .transition(reduceMotion ? .opacity : .identity)
                    .accessibilityIdentifier("session.figureZoomed")
            }
            .onTapGesture { closeFigure() }
        }
    }

    private var figureAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.5, dampingFraction: 0.72)
    }

    private func toggleFigure() {
        guard !figureZoomed else { return closeFigure() }
        withAnimation(figureAnimation) { figureZoomed = true }
        zoomToken += 1
        let token = zoomToken
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if token == zoomToken { closeFigure() }
        }
    }

    private func closeFigure() {
        guard figureZoomed else { return }
        zoomToken += 1
        withAnimation(figureAnimation) { figureZoomed = false }
    }

    private var instructions: some View {
        ViewThatFits(in: .vertical) {
            instructionLines(font: .body)
            instructionLines(font: .system(size: 15))
            collapsedInstructions
        }
    }

    private func instructionLines(font: Font) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(model.currentInstructions, id: \.label) { line in
                VStack(alignment: .leading, spacing: 4) {
                    Text(line.label).bold().foregroundStyle(labelColor(line.label))
                    Text(line.text).foregroundStyle(Color(palette.secondaryText))
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(font)
    }

    private var collapsedInstructions: some View {
        Button { instructionsExpanded = true } label: {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(model.currentInstructions, id: \.label) { line in
                    (Text(line.label + "  ").bold().foregroundColor(labelColor(line.label))
                        + Text(line.text).foregroundColor(Color(palette.secondaryText)))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Text("Więcej").bold().foregroundStyle(Color(palette.secondaryText))
            }
            .font(.system(size: 15))
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("session.instructionsMore")
    }

    @ViewBuilder
    private var expandedInstructions: some View {
        if instructionsExpanded {
            ZStack(alignment: .bottom) {
                Color.black.opacity(0.75).ignoresSafeArea()
                instructionLines(font: .system(size: 15))
                    .padding(20)
                    .background(Color(palette.surface), in: RoundedRectangle(cornerRadius: 16))
                    .padding()
                    .accessibilityIdentifier("session.instructionsExpanded")
            }
            .onTapGesture { instructionsExpanded = false }
            .accessibilityAction(.escape) { instructionsExpanded = false }
        }
    }

    private func labelColor(_ label: String) -> Color {
        guard let kind = model.shownPhaseName.map(PhaseKind.init), kind.highlights(label) else { return Color(palette.text) }
        return Color(palette.look(kind).label)
    }

    @ViewBuilder
    private var controls: some View {
        switch model.player.state {
        case .ready:
            wideButton("Start", id: "session.start", prominent: true) { model.start() }
        case .running, .paused:
            let paused = if case .paused = model.player.state { true } else { false }
            VStack(spacing: 12) {
                if paused {
                    wideButton("Wznów", id: "session.resume", prominent: true) { model.resume() }
                } else {
                    wideButton("Pauza", id: "session.pause", prominent: true) { model.pause() }
                }
                wideButton("Przerwij", id: "session.stop", role: .destructive) { model.stop() }
                    .opacity(paused ? 1 : 0)
                    .disabled(!paused)
                    .accessibilityHidden(!paused)
            }
        case .finished, .stopped:
            wideButton("Wróć do listy", id: "session.done", prominent: true) { dismiss() }
        }
    }

    @ViewBuilder
    private func wideButton(_ title: String, id: String, prominent: Bool = false, role: ButtonRole? = nil, action: @escaping () -> Void) -> some View {
        let button = Button(role: role, action: action) {
            Text(title).font(.title3.bold()).frame(maxWidth: .infinity).padding(.vertical, 8)
                .foregroundStyle(Color(prominent ? palette.buttonText : palette.text))
        }
        .accessibilityIdentifier(id)
        if prominent { button.buttonStyle(.borderedProminent).tint(Color(palette.button)) } else { button.buttonStyle(.bordered) }
    }

    private var stateLabel: String {
        switch model.player.state {
        case .finished: SessionModel.finishedTitle
        case .stopped: "Przerwano"
        default: "Gotowe"
        }
    }
}

extension SessionView {
    @ToolbarContentBuilder
    private var musicToggle: some ToolbarContent {
        if model.hasMusic {
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.toggleMusic() } label: {
                    MusicNote(muted: model.musicMuted)
                        .foregroundStyle(model.musicMuted ? AnyShapeStyle(Color(LookColor(hex: 0x6B6E76))) : AnyShapeStyle(.tint))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(model.musicMuted ? "Włącz muzykę" : "Wycisz muzykę")
                .accessibilityIdentifier("session.music")
            }
        }
    }
}

extension SessionView {
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard !turning else { return }
                dragOffset = GroupSwipe.offset(dx: value.translation.width, dy: value.translation.height, carousel: model.carousel)
            }
            .onEnded { value in
                guard !turning else { return }
                let move = model.carousel.flatMap {
                    GroupSwipe.move(dx: value.translation.width, dy: value.translation.height,
                                    predictedDx: value.predictedEndTranslation.width, width: cardWidth, carousel: $0)
                }
                turn(move)
            }
    }

    private func turn(_ move: CarouselMove?) {
        guard let move, let group = model.carousel?.target(of: move), !reduceMotion else {
            withoutAnimation {
                if let move { model.move(move) }
            }
            withAnimation(reduceMotion ? nil : .spring(duration: 0.3)) { dragOffset = 0 }
            return
        }
        turning = true
        let away = move.direction * cardWidth
        withAnimation(.easeIn(duration: 0.15)) { dragOffset = away } completion: {
            withoutAnimation {
                model.goTo(group: group)
                dragOffset = -away
            }
            withAnimation(.spring(duration: 0.35, bounce: 0.1)) { dragOffset = 0 } completion: { turning = false }
        }
    }

    private func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }

    private func turnByKey(_ move: CarouselMove) -> KeyPress.Result {
        guard !turning, model.carousel?.target(of: move) != nil else { return .ignored }
        turn(move)
        return .handled
    }

    @ViewBuilder
    private func chevron(_ move: CarouselMove) -> some View {
        if model.carousel?.target(of: move) != nil {
            Image(systemName: move == .next ? "chevron.compact.right" : "chevron.compact.left")
                .font(.title)
                .foregroundStyle(Color(palette.secondaryText).opacity(0.4))
                .padding(.horizontal, 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var carouselDots: some View {
        if let carousel = model.carousel {
            HStack(spacing: carousel.count > 12 ? 5 : 7) {
                ForEach(1...carousel.count, id: \.self) { position in
                    Circle()
                        .fill(Color(position == carousel.position ? palette.text : palette.track))
                        .frame(width: 6, height: 6)
                }
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Ćwiczenie")
            .accessibilityValue(carousel.label)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: model.move(.next)
                case .decrement: model.move(.previous)
                @unknown default: break
                }
            }
            .accessibilityActions {
                if carousel.nextGroup != nil { Button("Następne") { model.move(.next) } }
                if carousel.previousGroup != nil { Button("Poprzednie") { model.move(.previous) } }
            }
            .accessibilityIdentifier("session.carousel")
        }
    }
}

extension View {
    func appearsAtOnce<ID: Hashable>(id: ID) -> some View {
        self.id(id).transaction { $0.animation = nil }
    }
}
