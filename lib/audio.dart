import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'store.dart';

/// يربط المشغل بإشعار النظام وشاشة القفل
class Handler extends BaseAudioHandler with SeekHandler {
  bool _stopped = false;

  Handler() {
    music.player.playbackEventStream
        .listen((_) => broadcast(), onError: (Object _, StackTrace __) {});
    music.player.playingStream.listen((_) => broadcast());
  }

  void broadcast() {
    final player = music.player;
    if (player.playing) _stopped = false;
    final state = switch (player.processingState) {
      ProcessingState.idle => AudioProcessingState.ready,
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
    };
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        player.playing ? MediaControl.pause : MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: _stopped ? AudioProcessingState.idle : state,
      playing: player.playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
    ));
  }

  @override
  Future<void> play() async {
    _stopped = false;
    music.player.play();
  }

  @override
  Future<void> pause() => music.player.pause();

  @override
  Future<void> seek(Duration position) => music.player.seek(position);

  @override
  Future<void> skipToNext() async => music.next();

  @override
  Future<void> skipToPrevious() async => music.previous();

  @override
  Future<void> stop() async {
    _stopped = true;
    await music.player.pause();
    broadcast();
  }
}

Future<Handler> startNotification() => AudioService.init(
      builder: () => Handler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.example.music_player.audio',
        androidNotificationChannelName: 'تشغيل الموسيقى',
        androidStopForegroundOnPause: false,
      ),
    );
