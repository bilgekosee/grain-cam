import SwiftUI

struct ContentView: View {
    @StateObject private var model = CameraViewModel()
    @State private var flash = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 18) {
                header

                MetalPreview(renderer: model.renderer)
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay { if flash { Color.white.transition(.opacity) } }
                    .overlay(alignment: .bottom) { messageBadge }
                    .gesture(swipeToChangePreset)
                    .padding(.horizontal, 8)

                presetStrip

                controls
            }
            .padding(.vertical, 12)

            if model.status == .denied { deniedOverlay }
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    // MARK: Parts

    private var header: some View {
        HStack {
            Text(model.preset.name.uppercased())
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .tracking(2)
                .contentTransition(.opacity)
                .animation(.easeOut(duration: 0.15), value: model.presetIndex)
            Spacer()
            if model.status == .simulated {
                Text("SİMÜLATÖR")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .background(.orange.opacity(0.25), in: Capsule())
            }
        }
        .foregroundStyle(.white.opacity(0.85))
        .padding(.horizontal, 20)
    }

    private var presetStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(model.presets.enumerated()), id: \.element.id) { index, preset in
                        Button {
                            model.presetIndex = index
                        } label: {
                            Text(preset.name)
                                .font(.system(size: 13, weight: .medium))
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(index == model.presetIndex ? Color.white : Color.white.opacity(0.1),
                                            in: Capsule())
                                .foregroundStyle(index == model.presetIndex ? Color.black : Color.white)
                        }
                        .id(index)
                    }
                }
                .padding(.horizontal, 16)
            }
            .onChange(of: model.presetIndex) { _, index in
                withAnimation { proxy.scrollTo(index, anchor: .center) }
            }
        }
    }

    private var controls: some View {
        HStack {
            Color.clear.frame(width: 52, height: 52)
            Spacer()
            Button(action: shoot) {
                ZStack {
                    Circle().stroke(.white, lineWidth: 4).frame(width: 76, height: 76)
                    Circle().fill(.white).frame(width: 62, height: 62)
                        .scaleEffect(model.isSaving ? 0.85 : 1)
                        .animation(.spring(duration: 0.2), value: model.isSaving)
                }
            }
            .disabled(!model.canShoot)
            .opacity(model.status == .starting || model.status == .denied ? 0.4 : 1)
            .sensoryFeedback(.impact(weight: .medium), trigger: model.isSaving) { _, saving in saving }
            Spacer()
            Button(action: model.switchCamera) {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 22))
                    .frame(width: 52, height: 52)
                    .background(.white.opacity(0.1), in: Circle())
            }
            .foregroundStyle(.white)
            .disabled(model.status != .live)
        }
        .padding(.horizontal, 32)
    }

    @ViewBuilder private var messageBadge: some View {
        if let message = model.message {
            Text(message)
                .font(.system(size: 14, weight: .medium))
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.bottom, 14)
                .transition(.opacity)
        }
    }

    private var deniedOverlay: some View {
        VStack(spacing: 12) {
            Text("Kamera izni kapalı").font(.headline)
            Text("Ayarlar > GrainCam > Kamera'yı aç.")
                .font(.subheadline).foregroundStyle(.secondary)
            Button("Ayarları Aç") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: Actions

    private var swipeToChangePreset: some Gesture {
        DragGesture(minimumDistance: 30).onEnded { value in
            guard abs(value.translation.width) > abs(value.translation.height) else { return }
            if value.translation.width < 0 { model.nextPreset() } else { model.previousPreset() }
        }
    }

    private func shoot() {
        model.capture()
        withAnimation(.easeOut(duration: 0.05)) { flash = true }
        withAnimation(.easeIn(duration: 0.25).delay(0.08)) { flash = false }
    }
}
