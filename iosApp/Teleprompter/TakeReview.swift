import TeleprompterCore
import AVKit
import SwiftUI

struct TakeReview: Equatable {
    let url: URL
    let droppedFrames: Int

    init?(take: FinishedRecording, requested: Bool, active: Bool) {
        guard RecordingFlow.shared.shouldReview(requested: requested, active: active,
                                                writerFailed: take.error != nil) else { return nil }
        url = take.url
        droppedFrames = take.droppedFrames
    }

    func delete() throws {
        try FileManager.default.removeItem(at: url)
    }
}

struct TakeReviewView: View {
    let take: TakeReview
    let finish: (Bool) -> Void
    @State private var player = AVPlayer()
    @State private var confirmDelete = false

    var body: some View {
        VStack(spacing: 12) {
            Text("Review take").font(.headline)
            VideoPlayer(player: player)
                .onAppear { player.replaceCurrentItem(with: AVPlayerItem(url: take.url)) }
                .onDisappear { player.pause() }
            if take.droppedFrames > 0 {
                Text("\(take.droppedFrames) dropped frames").font(.footnote)
            }
            HStack {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    player.pause()
                    confirmDelete = true
                }
                .confirmationDialog("Delete this take?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete take", role: .destructive) { resolve(keep: false) }
                    Button("Cancel", role: .cancel) {}
                }
                Spacer()
                Button("Keep in Photos", systemImage: "checkmark") { resolve(keep: true) }
                    .buttonStyle(.borderedProminent)
            }
            .controlSize(.large)
            .padding(.horizontal)
        }
        .padding(.vertical)
        .background(.black)
    }

    private func resolve(keep: Bool) {
        player.pause()
        player.replaceCurrentItem(with: nil)
        finish(keep)
    }
}
