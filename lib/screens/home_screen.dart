import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../models/project.dart';
import '../services/ai_spot_service.dart';
import '../services/ffmpeg_service.dart';
import '../services/higgsfield_service.dart';
import '../services/spot_service.dart';
import '../state/history.dart';
import '../widgets/ai_spot_sheet.dart';
import '../widgets/spot_sheet.dart';
import 'editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Project? _last;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final p = await ProjectStore.load();
    if (mounted) setState(() => _last = p);
  }

  Future<void> _createAiSpot() async {
    var key = await HiggsfieldKeyStore.load();
    if (!mounted) return;
    if (key == null) {
      key = await showHiggsfieldKeySheet(context);
      if (key == null || !mounted) return;
    }
    final res = await FilePicker.platform.pickFiles(type: FileType.image, allowMultiple: true);
    final paths = res?.files.map((f) => f.path).whereType<String>().toList() ?? const <String>[];
    if (paths.isEmpty || !mounted) return;
    if (paths.length > 7) paths.removeRange(7, paths.length);
    final req = await showAiSpotSheet(context, paths);
    if (req == null || !mounted) return;

    final state = ValueNotifier<(List<AiShot>, String)>((AiSpotService.plan(req.photos), 'Preparo…'));
    var cancelled = false;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Spot IA'),
        content: ValueListenableBuilder<(List<AiShot>, String)>(
          valueListenable: state,
          builder: (_, v, __) => AiSpotProgress(shots: v.$1, phase: v.$2),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cancelled = true;
              Navigator.of(ctx).pop();
            },
            child: const Text('Annulla'),
          ),
        ],
      ),
    );
    try {
      final service = AiSpotService(HiggsfieldClient(key), FFmpegService());
      final project = await service.run(
        req,
        onUpdate: (shots, phase) => state.value = (List.of(shots), phase),
        cancelled: () => cancelled,
      );
      if (!mounted || cancelled) return;
      Navigator.of(context).pop();
      final failed = state.value.$1.where((s) => s.file == null).length;
      await _open(project, pick: false);
      if (failed > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$failed riprese non sono riuscite: lo spot usa quelle pronte.')));
      }
    } catch (e) {
      if (!mounted) return;
      if (!cancelled) Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Spot IA non riuscito: $e')));
    } finally {
      state.dispose();
    }
  }

  static const _imageExt = {'.jpg', '.jpeg', '.png', '.webp', '.heic', '.heif', '.bmp', '.gif'};

  Future<void> _createSpot() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.media, allowMultiple: true);
    final all = res?.files.map((f) => f.path).whereType<String>().toList() ?? const <String>[];
    if (all.isEmpty || !mounted) return;
    final paths = all.where((f) => _imageExt.contains(p.extension(f).toLowerCase())).take(8).toList();
    final videos = <SpotVideo>[];
    final ffmpeg = FFmpegService();
    for (final f in all.where((f) => !_imageExt.contains(p.extension(f).toLowerCase())).take(6)) {
      try {
        final info = await ffmpeg.probe(f);
        if (!info.hasVideo || info.duration <= Duration.zero) continue;
        videos.add(SpotVideo(
            path: f, duration: info.duration, width: info.width, height: info.height, hasAudio: info.hasAudio));
      } catch (_) {
        // File non leggibile: lo salto.
      }
    }
    if (!mounted) return;
    if (paths.isEmpty && videos.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Scegli almeno una foto o una clip video')));
      return;
    }
    final options = await showSpotSheet(context, paths, videos: videos);
    if (options == null || !mounted) return;
    final phase = ValueNotifier<(String, double)>(('Preparo…', 0));
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Creo lo spot'),
        content: ValueListenableBuilder<(String, double)>(
          valueListenable: phase,
          builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            LinearProgressIndicator(value: v.$2),
            const SizedBox(height: 12),
            Text(v.$1),
          ]),
        ),
      ),
    );
    try {
      final project = await SpotService().build(options, onProgress: (t, v) => phase.value = (t, v));
      if (!mounted) return;
      Navigator.of(context).pop();
      await _open(project, pick: false);
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Non sono riuscito a creare lo spot: $e')));
    } finally {
      phase.dispose();
    }
  }

  Future<void> _open(Project p, {bool pick = true, bool meme = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditorScreen(project: p, pickOnStart: pick, memeOnStart: meme)),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final last = _last;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Chiave Higgsfield',
                onPressed: () => showHiggsfieldKeySheet(context),
                icon: const Icon(Icons.key_rounded),
              ),
            ),
            Icon(Icons.movie_filter_rounded, size: 52, color: accent),
            const SizedBox(height: 12),
            Text('D. Clip maker Lab',
                style: theme.textTheme.headlineLarge?.copyWith(fontFamily: 'Sora', fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Editor video per i tuoi reel',
                style: theme.textTheme.bodyLarge?.copyWith(color: Colors.white60)),
            const SizedBox(height: 32),

            // Nuovo progetto (grande, come CapCut).
            Material(
              color: accent,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _open(Project()),
                child: const SizedBox(
                  height: 110,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.add_circle_rounded, size: 36, color: Colors.black),
                    SizedBox(width: 12),
                    Text('Nuovo progetto',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.black)),
                  ]),
                ),
              ),
            ),

            const SizedBox(height: 12),
            Material(
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFF2B2416), Color(0xFF15161A)]),
                ),
                child: InkWell(
                  onTap: _createAiSpot,
                  child: const SizedBox(
                    height: 84,
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Icons.auto_awesome_rounded, size: 28, color: Color(0xFFE6C77A)),
                      SizedBox(width: 10),
                      Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Spot IA', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        Text('pubblicità da foto con Higgsfield', style: TextStyle(fontSize: 12, color: Colors.white60)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: const Color(0xFF1C1D22),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _createSpot,
                child: const SizedBox(
                  height: 60,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.watch_rounded, size: 24),
                    SizedBox(width: 10),
                    Text('Spot prodotto', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text('gratis, da foto e video',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.white54)),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: const Color(0xFF1C1D22),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _open(Project(aspect: AspectRatioPreset.square), meme: true),
                child: const SizedBox(
                  height: 72,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.sentiment_very_satisfied_rounded, size: 28),
                    SizedBox(width: 10),
                    Text('Crea meme', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text('fasce sopra e sotto con il testo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: Colors.white54)),
                    ),
                  ]),
                ),
              ),
            ),

            if (last != null) ...[
              const SizedBox(height: 28),
              Text('Riprendi', style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              Material(
                color: const Color(0xFF1C1D22),
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('Ultimo progetto'),
                  subtitle: Text('${last.clips.length} clip · ${_fmt(last.totalDuration)} · ${last.aspect.label}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _open(last, pick: false),
                ),
              ),
            ],

            const SizedBox(height: 28),
            Text('Cosa puoi fare', style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            const Wrap(spacing: 8, runSpacing: 8, children: [
              _Feature(Icons.content_cut_rounded, 'Taglia e dividi'),
              _Feature(Icons.compare_arrows_rounded, '12 transizioni'),
              _Feature(Icons.auto_awesome_rounded, '10 effetti'),
              _Feature(Icons.filter_vintage_rounded, '9 filtri'),
              _Feature(Icons.title_rounded, 'Testi animati'),
              _Feature(Icons.emoji_emotions_rounded, 'Sticker'),
              _Feature(Icons.subtitles_rounded, 'Sottotitoli automatici'),
              _Feature(Icons.music_note_rounded, 'Musica'),
              _Feature(Icons.speed_rounded, 'Velocità'),
              _Feature(Icons.undo_rounded, 'Annulla / ripeti'),
              _Feature(Icons.photo_rounded, 'Foto'),
              _Feature(Icons.mic_rounded, 'Voce fuori campo'),
              _Feature(Icons.picture_in_picture_alt_rounded, 'Sovrapposizioni'),
              _Feature(Icons.format_color_reset_rounded, 'Green screen'),
              _Feature(Icons.interests_rounded, 'Maschere'),
              _Feature(Icons.moving_rounded, 'Keyframe'),
              _Feature(Icons.fast_rewind_rounded, 'Al contrario'),
              _Feature(Icons.record_voice_over_rounded, 'Effetti voce'),
              _Feature(Icons.dashboard_customize_rounded, '7 modelli'),
              _Feature(Icons.person_remove_rounded, 'Rimuovi sfondo IA'),
              _Feature(Icons.my_location_rounded, 'Tracciamento'),
              _Feature(Icons.show_chart_rounded, 'Curve di velocità'),
              _Feature(Icons.tune_rounded, 'Regolazioni colore'),
              _Feature(Icons.video_stable_rounded, 'Stabilizzazione'),
              _Feature(Icons.hd_rounded, 'Fino a 4K 60fps'),
            ]),
            const SizedBox(height: 32),
            const Center(
              child: Text("un'app Dom Studio",
                  style: TextStyle(fontFamily: 'Sora', fontSize: 12, color: Colors.white38)),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmt(Duration d) =>
      '${d.inMinutes}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';
}

class _Feature extends StatelessWidget {
  const _Feature(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ]),
    );
  }
}
