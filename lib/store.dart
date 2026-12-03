import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio.dart';

const themeNames = ['بنفسجي', 'محيط', 'غروب', 'أسود'];
const themeColors = [
  [Color(0xFF0B0820), Colors.purpleAccent, Colors.cyan, Colors.pinkAccent],
  [Color(0xFF041A24), Colors.teal, Colors.blue, Colors.cyanAccent],
  [Color(0xFF25091A), Colors.deepOrange, Colors.pink, Colors.amber],
  [Color(0xFF000000), Color(0xFF444444), Color(0xFF222222), Color(0xFF333333)],
];
const sortNames = ['الاسم', 'الأحدث', 'المدة', 'الأكثر تشغيلاً'];

class Music extends ChangeNotifier {
  final equalizer = AndroidEqualizer();
  final loudness = AndroidLoudnessEnhancer();
  late final player = AudioPlayer(
      audioPipeline: AudioPipeline(androidAudioEffects: [loudness, equalizer]));
  late SharedPreferences prefs;
  Handler? handler;

  List<AssetEntity> all = [];
  List<AssetEntity> queue = [];
  AssetEntity? current;
  Set<String> favorites = {};
  Map<String, List<String>> playlists = {};
  Map<String, int> plays = {};
  List<String> recent = [];
  String message = 'جاري التحميل...';

  // الإعدادات
  int theme = 0, glass = 1, cover = 0, sort = 0;
  bool horizontal = false, grid = false, animated = true;
  bool resume = true, hideShort = false;
  bool shuffle = false;
  int repeat = 0; // 0 بدون، 1 الكل، 2 أغنية
  double speed = 1, boost = 0;
  bool eqOn = false;

  Timer? sleep;
  int sleepMinutes = 0;
  int _lastSaved = 0;

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    theme = prefs.getInt('theme') ?? 0;
    glass = prefs.getInt('glass') ?? 1;
    cover = prefs.getInt('cover') ?? 0;
    sort = prefs.getInt('sort') ?? 0;
    horizontal = prefs.getBool('horizontal') ?? false;
    grid = prefs.getBool('grid') ?? false;
    animated = prefs.getBool('animated') ?? true;
    resume = prefs.getBool('resume') ?? true;
    hideShort = prefs.getBool('hideShort') ?? false;
    shuffle = prefs.getBool('shuffle') ?? false;
    repeat = prefs.getInt('repeat') ?? 0;
    speed = prefs.getDouble('speed') ?? 1;
    favorites = (prefs.getStringList('favorites') ?? []).toSet();
    final p = jsonDecode(prefs.getString('playlists') ?? '{}') as Map;
    playlists = p.map((k, v) => MapEntry(k as String, List<String>.from(v)));
    final c = jsonDecode(prefs.getString('plays') ?? '{}') as Map;
    plays = c.map((k, v) => MapEntry(k as String, v as int));

    recent = prefs.getStringList('recent') ?? [];

    player.playingStream.listen((_) => notifyListeners());
    player.processingStateStream.listen((s) {
      if (s == ProcessingState.completed) next(auto: true);
    });
    player.positionStream.listen((d) {
      if ((d.inSeconds - _lastSaved).abs() >= 5) {
        _lastSaved = d.inSeconds;
        prefs.setInt('position', d.inSeconds);
      }
    });
    await player.setSpeed(speed);
    try {
      handler = await startNotification();
    } catch (e) {
      debugPrint('notification error: $e');
    }
    await load();
  }

  Future<void> load() async {
    final permission = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
            androidPermission: AndroidPermission(
                type: RequestType.audio, mediaLocation: false)));
    if (!permission.hasAccess) {
      message = 'اسمح بالوصول للأغاني من الإعدادات';
      notifyListeners();
      return;
    }
    final albums = await PhotoManager.getAssetPathList(
        type: RequestType.audio, onlyAll: true);
    if (albums.isNotEmpty) {
      all = await albums.first.getAssetListPaged(page: 0, size: 5000);
    }
    message = 'لا توجد أغاني';
    notifyListeners();
    final last = prefs.getString('last');
    if (resume && last != null) {
      for (final s in all) {
        if (s.id == last) {
          await play(s, songs,
              start: Duration(seconds: prefs.getInt('position') ?? 0),
              autoPlay: false);
          break;
        }
      }
    }
  }

  String name(AssetEntity s) => s.title ?? 'بدون اسم';

  String folder(AssetEntity s) {
    final parts =
        (s.relativePath ?? '').split('/').where((e) => e.isNotEmpty).toList();
    return parts.isEmpty ? 'أخرى' : parts.last;
  }

  List<AssetEntity> get songs {
    final list = all.where((s) => !hideShort || s.duration >= 30).toList();
    list.sort((a, b) {
      switch (sort) {
        case 1:
          return b.createDateTime.compareTo(a.createDateTime);
        case 2:
          return b.duration.compareTo(a.duration);
        case 3:
          return (plays[b.id] ?? 0).compareTo(plays[a.id] ?? 0);
        default:
          return name(a).toLowerCase().compareTo(name(b).toLowerCase());
      }
    });
    return list;
  }

  Future<void> play(AssetEntity song, List<AssetEntity> from,
      {Duration start = Duration.zero, bool autoPlay = true}) async {
    queue = List.of(from);
    current = song;
    notifyListeners();
    try {
      final file = await song.file;
      if (file == null) return;
      final item = MediaItem(
          id: song.id,
          title: name(song),
          album: folder(song),
          duration: Duration(seconds: song.duration));
      handler?.mediaItem.add(item);
      final length =
          await player.setFilePath(file.path, initialPosition: start);
      handler?.mediaItem.add(item.copyWith(duration: length));
      await player.setLoopMode(repeat == 2 ? LoopMode.one : LoopMode.off);
      prefs.setString('last', song.id);
      if (autoPlay) {
        plays[song.id] = (plays[song.id] ?? 0) + 1;
        prefs.setString('plays', jsonEncode(plays));
        recent.remove(song.id);
        recent.insert(0, song.id);
        if (recent.length > 50) recent.removeLast();
        prefs.setStringList('recent', recent);
        player.play();
      }
    } catch (_) {}
  }

  void next({bool auto = false}) {
    if (queue.isEmpty || current == null) return;
    var i = queue.indexWhere((s) => s.id == current!.id);
    if (shuffle && queue.length > 1) {
      var r = Random().nextInt(queue.length - 1);
      if (r >= i) r++;
      i = r;
    } else {
      if (auto && repeat == 0 && i == queue.length - 1) {
        player.pause();
        return;
      }
      i = (i + 1) % queue.length;
    }
    play(queue[i], queue);
  }

  void previous() {
    if (queue.isEmpty || current == null) return;
    if (player.position.inSeconds > 3) {
      player.seek(Duration.zero);
      return;
    }
    final i = queue.indexWhere((s) => s.id == current!.id);
    play(queue[(i - 1 + queue.length) % queue.length], queue);
  }

  List<AssetEntity> get recentlyPlayed {
    final map = {for (final s in all) s.id: s};
    return [
      for (final id in recent)
        if (map[id] != null) map[id]!
    ];
  }

  List<AssetEntity> get mostPlayed {
    final list = all.where((s) => (plays[s.id] ?? 0) > 0).toList();
    list.sort((a, b) => plays[b.id]!.compareTo(plays[a.id]!));
    return list.take(50).toList();
  }

  List<AssetEntity> get recentlyAdded {
    final list = List.of(all);
    list.sort((a, b) => b.createDateTime.compareTo(a.createDateTime));
    return list.take(50).toList();
  }

  void playNext(AssetEntity song) {
    if (current == null) {
      play(song, [song]);
      return;
    }
    if (song.id == current!.id) return;
    queue.removeWhere((s) => s.id == song.id);
    queue.insert(queue.indexWhere((s) => s.id == current!.id) + 1, song);
    notifyListeners();
  }

  void shuffleAll(List<AssetEntity> from) {
    if (from.isEmpty) return;
    change(() => shuffle = true);
    play(from[Random().nextInt(from.length)], from);
  }

  void toggle() => player.playing ? player.pause() : player.play();

  void change(VoidCallback action) {
    action();
    prefs.setInt('theme', theme);
    prefs.setInt('glass', glass);
    prefs.setInt('cover', cover);
    prefs.setInt('sort', sort);
    prefs.setBool('horizontal', horizontal);
    prefs.setBool('grid', grid);
    prefs.setBool('animated', animated);
    prefs.setBool('resume', resume);
    prefs.setBool('hideShort', hideShort);
    prefs.setBool('shuffle', shuffle);
    prefs.setInt('repeat', repeat);
    prefs.setDouble('speed', speed);
    prefs.setStringList('favorites', favorites.toList());
    prefs.setString('playlists', jsonEncode(playlists));
    notifyListeners();
  }

  void favorite(AssetEntity s) => change(() {
        if (!favorites.remove(s.id)) favorites.add(s.id);
      });

  void cycleRepeat() {
    change(() => repeat = (repeat + 1) % 3);
    player.setLoopMode(repeat == 2 ? LoopMode.one : LoopMode.off);
  }

  void setSpeed(double v) {
    change(() => speed = v);
    player.setSpeed(v);
  }

  void setBoost(double v) {
    boost = v;
    loudness.setEnabled(v > 0);
    loudness.setTargetGain(v);
    notifyListeners();
  }

  void setEqualizer(bool v) {
    eqOn = v;
    equalizer.setEnabled(v);
    notifyListeners();
  }

  void setSleep(int minutes) {
    sleep?.cancel();
    sleepMinutes = minutes;
    if (minutes > 0) {
      sleep = Timer(Duration(minutes: minutes), () {
        player.pause();
        sleepMinutes = 0;
        notifyListeners();
      });
    }
    notifyListeners();
  }
}

final music = Music();
