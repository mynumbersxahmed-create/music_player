import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:photo_manager/photo_manager.dart';
import 'store.dart';
import 'widgets.dart';

void open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

class Library extends StatefulWidget {
  const Library({super.key});
  @override
  State<Library> createState() => _LibraryState();
}

class _LibraryState extends State<Library> {
  String query = '';

  Widget groups(Map<String, List<AssetEntity>> map, {bool editable = false}) =>
      ListView(children: [
        if (editable)
          ListTile(
              leading: const Icon(Icons.add),
              title: const Text('قائمة جديدة'),
              onTap: () async {
                final n = await askName(context);
                if (n != null && n.isNotEmpty) {
                  music.change(() => music.playlists.putIfAbsent(n, () => []));
                }
              }),
        for (final e in map.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.white.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(20),
              child: ListTile(
                leading: Icon(editable ? Icons.queue_music : Icons.folder),
                title: Text(e.key),
                subtitle: Text('${e.value.length} أغنية'),
                trailing: editable
                    ? IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            music.change(() => music.playlists.remove(e.key)))
                    : null,
                onTap: () => open(context,
                    GroupPage(e.key, playlist: editable)),
              ),
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Background(
          child: ListenableBuilder(
            listenable: music,
            builder: (context, _) {
              final songs = music.songs
                  .where((s) => music
                      .name(s)
                      .toLowerCase()
                      .contains(query.toLowerCase()))
                  .toList();
              final folders = <String, List<AssetEntity>>{};
              for (final s in songs) {
                folders.putIfAbsent(music.folder(s), () => []).add(s);
              }
              final lists = {
                for (final e in music.playlists.entries)
                  e.key: music.all.where((s) => e.value.contains(s.id)).toList()
              };
              return Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Row(children: [
                    const Expanded(
                        child: Text('مكتبتي',
                            style: TextStyle(
                                fontSize: 32, fontWeight: FontWeight.bold))),
                    PopupMenuButton<int>(
                      icon: const Icon(Icons.sort),
                      onSelected: (v) => music.change(() => music.sort = v),
                      itemBuilder: (_) => [
                        for (var i = 0; i < sortNames.length; i++)
                          CheckedPopupMenuItem(
                              value: i,
                              checked: music.sort == i,
                              child: Text(sortNames[i]))
                      ],
                    ),
                    IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: music.load),
                    IconButton(
                        icon: const Icon(Icons.auto_awesome),
                        onPressed: () => open(context, const SmartPage())),
                    IconButton(
                        icon: const Icon(Icons.settings),
                        onPressed: () => open(context, const SettingsPage())),
                  ]),
                  Glass(
                      child: TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: const InputDecoration(
                        hintText: 'ابحث عن أغنية',
                        prefixIcon: Icon(Icons.search),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(14)),
                  )),
                  const TabBar(tabs: [
                    Tab(text: 'الأغاني'),
                    Tab(text: 'المفضلة'),
                    Tab(text: 'القوائم'),
                    Tab(text: 'المجلدات'),
                  ]),
                  TextButton.icon(
                      icon: const Icon(Icons.shuffle),
                      label: const Text('تشغيل عشوائي للكل'),
                      onPressed: () => music.shuffleAll(songs)),
                  Expanded(
                    child: TabBarView(children: [
                      SongList(songs),
                      SongList(songs
                          .where((s) => music.favorites.contains(s.id))
                          .toList()),
                      groups(lists, editable: true),
                      groups(folders),
                    ]),
                  ),
                  const MiniPlayer(),
                ]),
              );
            },
          ),
        ),
      );
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});
  @override
  Widget build(BuildContext context) {
    final s = music.current;
    if (s == null) return const SizedBox.shrink();
    return Glass(
      child: ListTile(
        leading: const Cover(44),
        title:
            Text(music.name(s), maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
            icon: Icon(music.player.playing ? Icons.pause : Icons.play_arrow),
            onPressed: music.toggle),
        onTap: () => open(context, const PlayerPage()),
      ),
    );
  }
}

class GroupPage extends StatelessWidget {
  final String title;
  final bool playlist;
  const GroupPage(this.title, {super.key, required this.playlist});
  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) {
            final songs = music.songs
                .where((s) => playlist
                    ? (music.playlists[title]?.contains(s.id) ?? false)
                    : music.folder(s) == title)
                .toList();
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                Header(title),
                Expanded(
                    child: SongList(songs, playlist: playlist ? title : null)),
                const MiniPlayer(),
              ]),
            );
          },
        ),
      );
}

class Header extends StatelessWidget {
  final String title;
  const Header(this.title, {super.key});
  @override
  Widget build(BuildContext context) => Row(children: [
        const BackButton(),
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold))),
      ]);
}

class PlayerPage extends StatelessWidget {
  const PlayerPage({super.key});

  String time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget button(IconData icon, VoidCallback tap,
          {double size = 28, bool on = false}) =>
      IconButton(
          iconSize: size,
          color: on ? Colors.cyanAccent : Colors.white,
          icon: Icon(icon),
          onPressed: tap);

  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) {
            final s = music.current;
            if (s == null) return const Header('المشغل');
            final info = Text(music.name(s),
                maxLines: 3,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold));
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                const Header('يتم التشغيل الآن'),
                const SizedBox(height: 20),
                Glass(
                  radius: 48,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: music.horizontal
                        ? Row(children: [
                            const Cover(100),
                            const SizedBox(width: 16),
                            Expanded(child: info)
                          ])
                        : Column(children: [
                            const Cover(210),
                            const SizedBox(height: 16),
                            info
                          ]),
                  ),
                ),
                const SizedBox(height: 20),
                Glass(
                  radius: 36,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Column(children: [
                        StreamBuilder<Duration>(
                          stream: music.player.positionStream,
                          builder: (_, snap) {
                            final total =
                                music.player.duration ?? Duration.zero;
                            var pos = snap.data ?? music.player.position;
                            if (pos > total) pos = total;
                            return Column(children: [
                              Slider(
                                  activeColor: Colors.white,
                                  max: max(total.inMilliseconds.toDouble(), 1),
                                  value: pos.inMilliseconds.toDouble(),
                                  onChanged: (v) => music.player.seek(
                                      Duration(milliseconds: v.toInt()))),
                              Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [Text(time(pos)), Text(time(total))]),
                            ]);
                          },
                        ),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              button(
                                  Icons.shuffle,
                                  () => music.change(
                                      () => music.shuffle = !music.shuffle),
                                  on: music.shuffle),
                              button(Icons.skip_previous_rounded,
                                  music.previous,
                                  size: 40),
                              button(
                                  music.player.playing
                                      ? Icons.pause_circle
                                      : Icons.play_circle,
                                  music.toggle,
                                  size: 64),
                              button(Icons.skip_next_rounded, music.next,
                                  size: 40),
                              button(
                                  music.repeat == 2
                                      ? Icons.repeat_one
                                      : Icons.repeat,
                                  music.cycleRepeat,
                                  on: music.repeat > 0),
                            ]),
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              button(
                                  music.favorites.contains(s.id)
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  () => music.favorite(s)),
                              button(Icons.replay_10, () {
                                final p = music.player.position -
                                    const Duration(seconds: 10);
                                music.player
                                    .seek(p.isNegative ? Duration.zero : p);
                              }),
                              button(
                                  Icons.forward_10,
                                  () => music.player.seek(music.player.position +
                                      const Duration(seconds: 10))),
                              button(Icons.queue_music,
                                  () => open(context, const QueuePage())),
                              button(Icons.playlist_add,
                                  () => addToPlaylist(context, s)),
                              button(Icons.equalizer,
                                  () => open(context, const EqualizerPage())),
                            ]),
                      ]),
                    ),
                  ),
                ),
              ]),
            );
          },
        ),
      );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Widget card(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 10), child: Glass(child: child));

  Widget toggle(String title, bool value, ValueChanged<bool> set) => card(
      SwitchListTile(
          title: Text(title),
          value: value,
          onChanged: (v) => music.change(() => set(v))));

  Widget choices<T>(String title, Map<T, String> items, T selected,
          ValueChanged<T> pick) =>
      card(Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final e in items.entries)
              ChoiceChip(
                  label: Text(e.value),
                  selected: e.key == selected,
                  onSelected: (_) => pick(e.key))
          ]),
        ]),
      ));

  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) =>
              ListView(padding: const EdgeInsets.all(12), children: [
            const Header('الإعدادات'),
            choices('لون الثيم', themeNames.asMap(), music.theme,
                (v) => music.change(() => music.theme = v)),
            choices('شدة الزجاج', {0: 'خفيف', 1: 'متوسط', 2: 'قوي'},
                music.glass, (v) => music.change(() => music.glass = v)),
            choices('شكل الغلاف', {0: 'مستدير', 1: 'دائري', 2: 'مربع'},
                music.cover, (v) => music.change(() => music.cover = v)),
            toggle('تخطيط مشغل أفقي', music.horizontal,
                (v) => music.horizontal = v),
            toggle('عرض المكتبة كشبكة', music.grid, (v) => music.grid = v),
            toggle('خلفية متحركة', music.animated, (v) => music.animated = v),
            toggle('استكمال آخر أغنية', music.resume, (v) => music.resume = v),
            toggle('إخفاء المقاطع الأقصر من 30 ثانية', music.hideShort,
                (v) => music.hideShort = v),
            choices(
                'سرعة التشغيل',
                {0.75: '0.75x', 1.0: '1x', 1.25: '1.25x', 1.5: '1.5x', 2.0: '2x'},
                music.speed,
                music.setSpeed),
            choices(
                'مؤقت النوم',
                {0: 'إيقاف', 15: '15 د', 30: '30 د', 60: '60 د'},
                music.sleepMinutes,
                music.setSleep),
            card(ListTile(
                leading: const Icon(Icons.equalizer),
                title: const Text('الإيكولايزر وتقوية الصوت'),
                onTap: () => open(context, const EqualizerPage()))),
          ]),
        ),
      );
}

class EqualizerPage extends StatelessWidget {
  const EqualizerPage({super.key});
  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) =>
              ListView(padding: const EdgeInsets.all(12), children: [
            const Header('الإيكولايزر'),
            Glass(
                child: SwitchListTile(
                    title: const Text('تشغيل الإيكولايزر'),
                    value: music.eqOn,
                    onChanged: music.setEqualizer)),
            const SizedBox(height: 10),
            Glass(
                child: Column(children: [
              const SizedBox(height: 10),
              const Text('تقوية الصوت'),
              Slider(max: 1, value: music.boost, onChanged: music.setBoost),
            ])),
            const SizedBox(height: 10),
            FutureBuilder<AndroidEqualizerParameters>(
              future: music.equalizer.parameters,
              builder: (_, snap) {
                final p = snap.data;
                if (p == null) {
                  return const Center(child: Text('شغّل أغنية أولاً'));
                }
                return Glass(
                  child: Column(children: [
                    for (final band in p.bands)
                      StreamBuilder<double>(
                        stream: band.gainStream,
                        builder: (_, g) => Row(children: [
                          const SizedBox(width: 12),
                          SizedBox(
                              width: 70,
                              child: Text('${band.centerFrequency.round()} Hz')),
                          Expanded(
                            child: Slider(
                                min: p.minDecibels,
                                max: p.maxDecibels,
                                value: (g.data ?? band.gain)
                                    .clamp(p.minDecibels, p.maxDecibels),
                                onChanged: band.setGain),
                          ),
                        ]),
                      ),
                  ]),
                );
              },
            ),
          ]),
        ),
      );
}

class SmartPage extends StatelessWidget {
  const SmartPage({super.key});
  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) {
            final total = music.plays.values.fold<int>(0, (a, b) => a + b);
            final lists = {
              'شغلتها مؤخراً': music.recentlyPlayed,
              'الأكثر تشغيلاً': music.mostPlayed,
              'المضافة حديثاً': music.recentlyAdded,
            };
            return ListView(padding: const EdgeInsets.all(12), children: [
              const Header('قوائم ذكية وإحصائيات'),
              Glass(
                  child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                          'عدد الأغاني: ${music.all.length}\n'
                          'المفضلة: ${music.favorites.length}\n'
                          'القوائم: ${music.playlists.length}\n'
                          'مرات التشغيل: $total',
                          style: const TextStyle(fontSize: 18, height: 1.8)))),
              for (final e in lists.entries)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Glass(
                      child: ListTile(
                    title: Text(e.key),
                    subtitle: Text('${e.value.length} أغنية'),
                    onTap: () => open(context, SongsPage(e.key, e.value)),
                  )),
                ),
            ]);
          },
        ),
      );
}

class SongsPage extends StatelessWidget {
  final String title;
  final List<AssetEntity> songs;
  const SongsPage(this.title, this.songs, {super.key});
  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Header(title),
              Expanded(child: SongList(songs)),
              const MiniPlayer(),
            ]),
          ),
        ),
      );
}

class QueuePage extends StatelessWidget {
  const QueuePage({super.key});
  @override
  Widget build(BuildContext context) => Background(
        child: ListenableBuilder(
          listenable: music,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              const Header('قائمة الانتظار'),
              Expanded(
                child: ListView.builder(
                  itemCount: music.queue.length,
                  itemBuilder: (_, i) {
                    final s = music.queue[i];
                    final playing = s.id == music.current?.id;
                    return ListTile(
                      leading: const Cover(40),
                      title: Text(music.name(s),
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      selected: playing,
                      trailing: playing
                          ? const Icon(Icons.graphic_eq)
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () =>
                                  music.change(() => music.queue.removeAt(i))),
                      onTap: () => music.play(s, music.queue),
                    );
                  },
                ),
              ),
              const MiniPlayer(),
            ]),
          ),
        ),
      );
}
