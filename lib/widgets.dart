import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'store.dart';

class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  const Glass({super.key, required this.child, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    final strength = [.07, .15, .27][music.glass];
    // زجاج بدون BackdropFilter عشان الحركة تفضل سلسة
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Colors.white.withValues(alpha: .25)),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white.withValues(alpha: strength + .07),
              Colors.white.withValues(alpha: strength / 2)
            ]),
      ),
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class Background extends StatefulWidget {
  final Widget child;
  const Background({super.key, required this.child});
  @override
  State<Background> createState() => _BackgroundState();
}

class _BackgroundState extends State<Background>
    with SingleTickerProviderStateMixin {
  late final anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 4));
  late final curve = CurvedAnimation(parent: anim, curve: Curves.easeInOut);

  @override
  void dispose() {
    curve.dispose();
    anim.dispose();
    super.dispose();
  }

  // الدائرة بترسم مرة واحدة وبنحركها بس
  Widget blob(Color c, Alignment at, Offset move) => Align(
        alignment: at,
        child: AnimatedBuilder(
          animation: curve,
          builder: (_, child) =>
              Transform.translate(offset: move * curve.value, child: child),
          child: RepaintBoundary(
            child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient:
                        RadialGradient(colors: [c, c.withValues(alpha: 0)]))),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: music,
        builder: (context, _) {
          if (music.animated && !anim.isAnimating) anim.repeat(reverse: true);
          if (!music.animated && anim.isAnimating) anim.stop();
          final c = themeColors[music.theme];
          return Scaffold(
            backgroundColor: c[0],
            body: Stack(children: [
              RepaintBoundary(
                child: Stack(children: [
                  blob(c[1], const Alignment(-1.5, -.8), const Offset(160, 90)),
                  blob(c[2], const Alignment(1.5, 0), const Offset(-170, -100)),
                  blob(c[3], const Alignment(-.5, 1.2), const Offset(110, -180)),
                ]),
              ),
              RepaintBoundary(child: SafeArea(child: widget.child)),
            ]),
          );
        },
      );
}

class Cover extends StatelessWidget {
  final double size;
  const Cover(this.size, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular([.25, .5, .04][music.cover] * size),
            gradient: const LinearGradient(
                colors: [Colors.deepPurpleAccent, Colors.pinkAccent])),
        child: Icon(Icons.music_note_rounded, size: size * .5),
      );
}

Future<String?> askName(BuildContext context) {
  var text = '';
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('اسم القائمة'),
      content: TextField(autofocus: true, onChanged: (v) => text = v),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        TextButton(
            onPressed: () => Navigator.pop(c, text.trim()),
            child: const Text('حفظ')),
      ],
    ),
  );
}

void addToPlaylist(BuildContext context, AssetEntity song) {
  showModalBottomSheet(
    context: context,
    builder: (c) => ListView(shrinkWrap: true, children: [
      ListTile(
          leading: const Icon(Icons.add),
          title: const Text('قائمة جديدة'),
          onTap: () async {
            final n = await askName(c);
            if (n != null && n.isNotEmpty) {
              music.change(() {
                final list = music.playlists.putIfAbsent(n, () => []);
                if (!list.contains(song.id)) list.add(song.id);
              });
            }
            if (c.mounted) Navigator.pop(c);
          }),
      for (final n in music.playlists.keys)
        ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text(n),
            onTap: () {
              music.change(() {
                if (!music.playlists[n]!.contains(song.id)) {
                  music.playlists[n]!.add(song.id);
                }
              });
              Navigator.pop(c);
            }),
    ]),
  );
}

void showInfo(BuildContext context, AssetEntity s) {
  showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(music.name(s)),
      content: Text('المدة: ${s.duration ~/ 60}:'
          '${(s.duration % 60).toString().padLeft(2, '0')}\n'
          'المجلد: ${music.folder(s)}\n'
          'تاريخ الإضافة: ${s.createDateTime.toString().split(' ').first}\n'
          'مرات التشغيل: ${music.plays[s.id] ?? 0}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إغلاق'))
      ],
    ),
  );
}

class SongList extends StatelessWidget {
  final List<AssetEntity> songs;
  final String? playlist;
  const SongList(this.songs, {super.key, this.playlist});

  Widget menu(BuildContext context, AssetEntity s) => PopupMenuButton<int>(
        onSelected: (v) {
          if (v == 0) music.favorite(s);
          if (v == 1) addToPlaylist(context, s);
          if (v == 2) music.change(() => music.playlists[playlist]?.remove(s.id));
          if (v == 3) music.playNext(s);
          if (v == 4) showInfo(context, s);
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 3, child: Text('تشغيل تالياً')),
          const PopupMenuItem(value: 4, child: Text('تفاصيل الأغنية')),
          PopupMenuItem(
              value: 0,
              child: Text(music.favorites.contains(s.id)
                  ? 'إزالة من المفضلة'
                  : 'إضافة للمفضلة')),
          const PopupMenuItem(value: 1, child: Text('إضافة لقائمة')),
          if (playlist != null)
            const PopupMenuItem(value: 2, child: Text('حذف من القائمة')),
        ],
      );

  Color tile(AssetEntity s) => Colors.white
      .withValues(alpha: s.id == music.current?.id ? .22 : .08);

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) {
      return Center(
          child: Text(music.all.isEmpty ? music.message : 'لا توجد أغاني هنا'));
    }
    if (music.grid) {
      return GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, mainAxisSpacing: 8, crossAxisSpacing: 8),
        itemCount: songs.length,
        itemBuilder: (_, i) {
          final s = songs[i];
          return Material(
            color: tile(s),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => music.play(s, songs),
              child: Column(children: [
                Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: menu(context, s)),
                const Cover(60),
                Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(music.name(s),
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          );
        },
      );
    }
    return ListView.builder(
      itemCount: songs.length,
      itemBuilder: (_, i) {
        final s = songs[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: tile(s),
            borderRadius: BorderRadius.circular(20),
            child: ListTile(
              leading: const Cover(46),
              title: Text(music.name(s),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                  '${music.folder(s)}${music.favorites.contains(s.id) ? '  ♥' : ''}'),
              trailing: menu(context, s),
              onTap: () => music.play(s, songs),
            ),
          ),
        );
      },
    );
  }
}
