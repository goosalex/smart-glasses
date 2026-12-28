import Flutter
import MediaPlayer
import UIKit

/// The parts Flutter cannot do itself: the Music app, romanizing, and storage.
enum NativeBridge {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "halo_lyrics/native", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "authorize":
        MPMediaLibrary.requestAuthorization { status in
          DispatchQueue.main.async { result(status == .authorized) }
        }
      case "nowPlaying":
        result(nowPlaying())
      case "keepScreenOn":
        UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool ?? false
        result(nil)
      case "storageDirectory":
        do {
          let url = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
          result(url.path)
        } catch {
          result(FlutterError(code: "storage", message: error.localizedDescription, details: nil))
        }
      case "romanize":
        guard let arguments = call.arguments as? [String: Any],
          let lines = arguments["lines"] as? [String], let mode = arguments["mode"] as? String
        else {
          result(FlutterError(code: "arguments", message: "Expected lines and mode", details: nil))
          return
        }
        result(lines.map { Romanizer.romanize($0, japanese: mode == "japanese") })
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func nowPlaying() -> [String: Any]? {
    let player = MPMusicPlayerController.systemMusicPlayer
    guard let item = player.nowPlayingItem, let title = item.title, !title.isEmpty else { return nil }
    let position = player.currentPlaybackTime
    return [
      "title": title,
      "artist": item.artist ?? "",
      "album": item.albumTitle ?? "",
      "duration": item.playbackDuration,
      // The player reports NaN while a song is loading.
      "position": position.isFinite ? max(0, position) : 0,
      "playing": player.playbackState == .playing,
    ]
  }
}
