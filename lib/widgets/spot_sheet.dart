import 'dart:io';

import 'package:flutter/material.dart';

import '../models/project.dart';
import '../services/ai_spot_service.dart' show ShotRole;
import '../services/spot_service.dart';

/// Opzioni dello spot gratuito: cosa mostra ogni foto, clip video,
/// scheda del pezzo (marchio, modello, anno, calibro), formato.
Future<SpotRequest?> showSpotSheet(BuildContext context, List<String> photos, {List<SpotVideo> videos = const []}) {
  final roles = <ShotRole>[
    for (var i = 0; i < photos.length; i++)
      i == 0
          ? ShotRole.hero
          : const [ShotRole.dial, ShotRole.crown, ShotRole.caseback, ShotRole.logo, ShotRole.strap, ShotRole.box]
              [(i - 1) % 6],
  ];
  final brand = TextEditingController();
  final model = TextEditingController();
  final year = TextEditingController();
  final caliber = TextEditingController();
  final endLine = TextEditingController();
  var aspect = AspectRatioPreset.portrait;
  var style = SpotStyle.vintage;
  final videoRoles = <ShotRole>[
    for (var i = 0; i < videos.length; i++)
      i == 0
          ? ShotRole.hand
          : (i == videos.length - 1 ? ShotRole.wrist : const [ShotRole.dial, ShotRole.caseback, ShotRole.crown][(i - 1) % 3]),
  ];
  const clipRoles = [
    ShotRole.hand,
    ShotRole.dial,
    ShotRole.caseback,
    ShotRole.crown,
    ShotRole.strap,
    ShotRole.hero,
    ShotRole.wrist,
  ];

  return showModalBottomSheet<SpotRequest>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: const Color(0xFF1A1B20),
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.88),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Spot prodotto', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                photos.isEmpty
                    ? 'Gratis, tutto sul telefono. La clip più lunga diventa la rivelazione finale.'
                    : 'Gratis, tutto sul telefono. Indica cosa mostra ogni foto.',
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 12),
              Text('Stile', style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: 6),
              Wrap(spacing: 8, children: [
                for (final s in SpotStyle.values)
                  ChoiceChip(label: Text(s.label), selected: style == s, onSelected: (_) => setState(() => style = s)),
              ]),
              const SizedBox(height: 4),
              Text(style.hint, style: const TextStyle(fontSize: 12, color: Colors.white54)),
              const SizedBox(height: 14),
              for (var i = 0; i < photos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(File(photos[i]), width: 64, height: 84, fit: BoxFit.cover, cacheWidth: 200),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(spacing: 6, runSpacing: 4, children: [
                        for (final r in ShotRole.values)
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(r.label, style: const TextStyle(fontSize: 12)),
                            selected: roles[i] == r,
                            onSelected: (_) => setState(() {
                              // Una sola foto "Intero".
                              if (r == ShotRole.hero) {
                                for (var j = 0; j < roles.length; j++) {
                                  if (roles[j] == ShotRole.hero) roles[j] = ShotRole.dial;
                                }
                              }
                              roles[i] = r;
                            }),
                          ),
                      ]),
                    ),
                  ]),
                ),
              if (videos.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('Clip video', style: Theme.of(ctx).textTheme.titleSmall),
                const SizedBox(height: 6),
                for (var i = 0; i < videos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 64,
                        height: 84,
                        decoration: BoxDecoration(color: const Color(0xFF26272D), borderRadius: BorderRadius.circular(8)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          const Icon(Icons.videocam_rounded, color: Colors.white70),
                          const SizedBox(height: 4),
                          Text('${(videos[i].duration.inMilliseconds / 1000).toStringAsFixed(1)} s',
                              style: const TextStyle(fontSize: 12, color: Colors.white70)),
                        ]),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Wrap(spacing: 6, runSpacing: 4, children: [
                          for (final r in clipRoles)
                            ChoiceChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(r.label, style: const TextStyle(fontSize: 12)),
                              selected: videoRoles[i] == r,
                              onSelected: (_) => setState(() => videoRoles[i] = r),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                const SizedBox(height: 6),
                Text(
                  style == SpotStyle.vintage
                      ? 'Indica cosa mostra ogni clip: il racconto va dalla presentazione in mano ai dettagli, '
                          'e si chiude al polso.'
                      : 'Di ogni clip uso il tratto centrale, rallentato e senza audio, alternato alle foto.',
                  style: TextStyle(fontSize: 12, color: Colors.white54),
                ),
                const SizedBox(height: 14),
              ],
              Text('Scheda del pezzo', style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: brand,
                decoration: const InputDecoration(labelText: 'Marchio (es. Bulova)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: model,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Modello (es. Seamaster 300)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: year,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(labelText: 'Anno (es. 1962)', border: OutlineInputBorder()),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: caliber,
                    decoration: const InputDecoration(labelText: 'Calibro (es. 552)', border: OutlineInputBorder()),
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              const Text(
                'Modello, anno e calibro compaiono in sovrimpressione quando appare l\'orologio intero.',
                style: TextStyle(fontSize: 12, color: Colors.white54),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: endLine,
                decoration: const InputDecoration(
                    labelText: 'Riga finale (facoltativa, es. Classic)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (final a in [AspectRatioPreset.portrait, AspectRatioPreset.classic, AspectRatioPreset.square])
                  ChoiceChip(label: Text(a.label), selected: aspect == a, onSelected: (_) => setState(() => aspect = a)),
              ]),
              const SizedBox(height: 8),
              const Text(
                'Consiglio: foto e clip nitide, da vicino, con poca luce sullo sfondo. '
                'La prima volta il telefono scarica il modello di ritaglio di Google (gratuito).',
                style: TextStyle(fontSize: 12, color: Colors.white54),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => Navigator.pop(
                    ctx,
                    SpotRequest(
                      photos: [for (var i = 0; i < photos.length; i++) (photos[i], roles[i])],
                      videos: videos,
                      videoRoles: videoRoles,
                      style: style,
                      brand: brand.text,
                      model: model.text,
                      year: year.text,
                      caliber: caliber.text,
                      endLine: endLine.text,
                      aspect: aspect,
                    ),
                  ),
                  icon: const Icon(Icons.movie_creation_rounded),
                  label: const Text('Crea spot'),
                ),
              ),
            ]),
          ),
        ),
      );
    }),
  );
}
