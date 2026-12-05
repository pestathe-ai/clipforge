import 'dart:convert';
import 'dart:io';

import 'package:clipforge/models/project.dart';
import 'package:clipforge/services/export_command.dart';
import 'package:clipforge/services/spot_service.dart';
import 'package:clipforge/services/ai_spot_service.dart';
import 'package:clipforge/services/higgsfield_service.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';

Project sample() {
  final p = Project();
  p.clips.addAll([
    VideoClip(
      path: '/v/a.mp4',
      sourceDuration: const Duration(seconds: 6),
      hasAudio: true,
      trimStart: const Duration(seconds: 1),
      trimEnd: const Duration(seconds: 5),
      speed: 2,
      filter: VideoFilter.mono,
      transition: TransitionType.fade,
      transitionDuration: const Duration(milliseconds: 500),
    ),
    VideoClip(
      path: '/v/b.mp4',
      sourceDuration: const Duration(seconds: 4),
      hasAudio: false,
      effect: ClipEffect.zoomIn,
    ),
  ]);
  return p;
}

void main() {
  test('durata totale tiene conto di taglio, velocità e transizioni', () {
    // 2 s + 4 s − 0,5 s di sovrapposizione.
    expect(sample().totalDuration, const Duration(milliseconds: 5500));
    expect(sample().startOf(1), const Duration(milliseconds: 1500));
  });

  test('transizione con xfade/acrossfade e silenzio per clip senza audio', () {
    final args = ExportCommand(project: sample(), outputPath: '/out.mp4').build();
    final graph = args[args.indexOf('-filter_complex') + 1];
    expect(args, contains('anullsrc=r=44100:cl=stereo'));
    expect(graph, contains('[0:v]trim=start=1.000:end=5.000'));
    expect(graph, contains('xfade=transition=fade:duration=0.500:offset=1.500'));
    expect(graph, contains('acrossfade=d=0.500'));
    expect(graph, contains('zoompan='));
    expect(graph, contains('hue=s=0'));
    expect(args.last, '/out.mp4');
  });

  test('overlay animati con espressioni coerenti con l\'anteprima', () {
    final p = sample();
    final o = VideoOverlay(
      kind: OverlayKind.text,
      text: 'Ciao',
      start: const Duration(seconds: 1),
      end: const Duration(seconds: 3),
      animIn: AnimIn.slideUp,
      animOut: AnimOut.fade,
    );
    p.overlays.add(o);
    final args = ExportCommand(
      project: p,
      outputPath: '/out.mp4',
      overlays: [RenderedOverlay(o, '/o.png', 200, 80)],
    ).build();
    final graph = args[args.indexOf('-filter_complex') + 1];
    expect(graph, contains("geq=r='r(X,Y)'"));
    expect(graph, contains('setpts=PTS+1.000/TB'));
    expect(graph, contains("enable='between(t,1.000,3.000)'"));

    // A metà dell'entrata (t = 1,2 s) anteprima ed export devono coincidere.
    final a = o.animAt(1.2);
    expect(a.opacity, closeTo(0.5, 1e-9));
    expect(a.dy, closeTo(0.06, 1e-9));
  });

  test('progetto: salvataggio e ripristino JSON', () {
    final p = sample()
      ..overlays.add(VideoOverlay(
          kind: OverlayKind.sticker, text: '🔥', start: Duration.zero, end: const Duration(seconds: 1)));
    final back = Project.decode(p.encode());
    expect(back.encode(), p.encode());
  });

  test('keyframe: movimento lineare e JSON delle novità v0.3', () {
    final l = PipLayer(
      path: '/x.mp4', isImage: false, sourceDuration: const Duration(seconds: 4),
      width: 640, height: 360, hasAudio: false, start: const Duration(seconds: 1),
      trimEnd: const Duration(seconds: 2), cx: 0.2, toCx: 0.6);
    expect(l.centerAt(const Duration(seconds: 2)).dx, closeTo(0.4, 1e-9));
    expect(l.pixelSize(1080), (540, 304));
    final p = sample()..pips.add(l)..audios.add(AudioItem(path: '/v.m4a', start: Duration.zero, duration: const Duration(seconds: 1)));
    expect(Project.decode(p.encode()).encode(), p.encode());
    final args = ExportCommand(project: p, outputPath: '/o.mp4', pipMasks: {0: '/m.png'}).build();
    final graph = args[args.indexOf('-filter_complex') + 1];
    expect(graph, contains('alphamerge'));
    expect(graph, contains('adelay=0|0'));
  });

  test('curve di velocità: durata e conversioni coerenti', () {
    final c = VideoClip(
      path: '/x.mp4',
      sourceDuration: const Duration(seconds: 10),
      hasAudio: true,
      trimStart: const Duration(seconds: 1),
      trimEnd: const Duration(seconds: 6),
      speedCurve: SpeedCurve.jump, // 0.5, 3, 0.5 su tratti di 5/3 s
    );
    const third = 5 / 3;
    final expected = third / 0.5 + third / 3 + third / 0.5;
    expect(c.outputDuration.inMicroseconds / 1e6, closeTo(expected, 1e-3));
    for (final ms in [0, 500, 2000, 4000, 6000, 7000]) {
      final local = Duration(milliseconds: ms);
      final back = c.localAt(c.sourceAt(local));
      expect((back - local).inMicroseconds.abs(), lessThan(2000));
    }
    expect(c.speedAt(Duration.zero), 0.5);
    final graph = (ExportCommand(project: Project()..clips.add(c), outputPath: '/o.mp4').build());
    final g = graph[graph.indexOf('-filter_complex') + 1];
    expect(g, contains('split=3'));
    expect(g, contains('asplit=3'));
    expect(g, contains('atempo=0.5000'));
    expect(g, contains('atempo=3.0000'));
  });

  test('meme: clip nella fascia centrale e fasce colorate', () {
    final p = sample()
      ..aspect = AspectRatioPreset.square
      ..meme = true
      ..memeTop = 0.2
      ..memeBottom = 0.1
      ..memeWhite = true;
    expect(p.videoBand(1080), (216, 756));
    final args = ExportCommand(project: p, outputPath: '/o.mp4').build();
    final g = args[args.indexOf('-filter_complex') + 1];
    expect(g, contains('scale=1080:756:force_original_aspect_ratio'));
    expect(g, contains('pad=1080:1080:0:216:color=white[vmeme]'));
  });

  test('spot: movimento di camera e analisi della foto', () {
    final c = VideoClip.image('/f.png', duration: const Duration(seconds: 2))
      ..width = 3000
      ..height = 2000
      ..motion = const KenBurns(
          px: 0.3, py: 0, pw: 0.375, ph: 1,
          from: ShotRect(0, 0, 1), to: ShotRect(0.3, 0.3, 0.4), rotFrom: -1, rotTo: 1);
    final args = ExportCommand(project: Project()..clips.add(c), outputPath: '/o.mp4').build();
    final g = args[args.indexOf('-filter_complex') + 1];
    expect(g, contains('crop=1125:2000:900:0,scale=2160:3840'));
    expect(g, contains('zoompan='));
    expect(g, contains('rotate='));
    expect(c.motion!.at(0.5).size, closeTo(0.7, 1e-9));

    // Foto finta: sfondo scuro, "orologio" chiaro a destra con tacche.
    const w = 128, h = 96;
    final rgba = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        final dx = x - 90, dy = y - 48;
        final inside = dx * dx + dy * dy < 25 * 25;
        final tick = inside && (x % 6 == 0);
        final v = tick ? 20 : (inside ? 220 : 25);
        rgba[i] = v;
        rgba[i + 1] = v;
        rgba[i + 2] = v;
        rgba[i + 3] = 255;
      }
    }
    final r = analyzePhoto(rgba, w, h);
    final cx = r[0] + r[2] / 2;
    expect(cx, closeTo(90, 8));
    expect(r[2], lessThan(70));
    expect(r.length, greaterThanOrEqualTo(7)); // almeno un dettaglio
    expect((r[4] - 90).abs(), lessThan(30));
  });

  test('Higgsfield: upload, invio, stato e piano delle riprese', () async {
    final calls = <String>[];
    var polls = 0;
    Future<HttpReply> fake(String m, Uri u, Map<String, String> h, List<int>? body) async {
      calls.add('$m ${u.path} ${h['Authorization'] ?? ''}');
      if (u.path == '/files/generate-upload-url') {
        return const HttpReply(200, '{"public_url":"https://cdn/x.png","upload_url":"https://up/x"}');
      }
      if (m == 'PUT') return const HttpReply(200, '');
      if (u.path.endsWith('/image-to-video')) {
        final j = jsonDecode(utf8.decode(body!)) as Map<String, dynamic>;
        expect(j['image_url'], 'https://cdn/x.png');
        expect(j['sound'], 'off');
        expect((j['prompt'] as String).length, lessThanOrEqualTo(2500));
        return const HttpReply(200, '{"status":"queued","request_id":"r1","status_url":"https://api.higgsfield.ai/requests/r1/status"}');
      }
      polls++;
      return HttpReply(200, polls < 2 ? '{"status":"in_progress"}' : '{"status":"completed","video":{"url":"https://cdn/v.mp4"}}');
    }

    final dir = Directory.systemTemp.createTempSync();
    final img = File('${dir.path}/a.png')..writeAsBytesSync([1, 2, 3]);
    final c = HiggsfieldClient('id:secret', send: fake);
    final url = await c.upload(img.path, 'image/png');
    final st = await c.submit(AiSpotService.model, {
      'prompt': '${AiSpotPrompts.style('Bulova')}\n\n${AiSpotPrompts.shot(ShotRole.dial)}',
      'image_url': url,
      'sound': 'off',
      'duration': 3,
    });
    final video = await c.wait(st, every: Duration.zero);
    expect(video, 'https://cdn/v.mp4');
    expect(calls.first, contains('Key id:secret'));
    expect(calls, contains('POST /kling-video/v3.0/std/image-to-video Key id:secret'));

    // Piano: ordine macro → intero, una foto sola = multi-inquadratura.
    final plan = AiSpotService.plan([('h', ShotRole.hero), ('c', ShotRole.crown), ('d', ShotRole.dial)]);
    expect(plan.map((s) => s.role), [ShotRole.dial, ShotRole.crown, ShotRole.hero]);
    expect(AiSpotService.plan([('h', ShotRole.hero)]).length, 1);
    for (final s in AiSpotPrompts.multiShot()) {
      expect((s['prompt'] as String).length, lessThanOrEqualTo(512));
    }
    expect(JobStatus.parse({'status': 'nsfw'}).state, JobState.nsfw);
  });

  test('spot gratuito: correzione colore, sonoro e riflesso', () {
    // Low-key: un grigio medio (sfondo) va quasi al nero, il bianco resta.
    final px = Uint8List.fromList([110, 100, 90, 255, 250, 250, 250, 255]);
    final g = gradePixels(px, 2, 1, lowKey: true);
    expect(g[0], lessThan(50));
    expect(g[4], greaterThan(230));

    final dir = Directory.systemTemp.createTempSync();
    final wav = '${dir.path}/s.wav';
    writeSpotSoundtrack(wav, 6, [1.0, 1.75, 2.5], 3.0, 4.0, 5.0);
    final bytes = File(wav).readAsBytesSync();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(bytes.length, 44 + 6 * 44100 * 4);

    final c = VideoClip.image('/f.png', duration: const Duration(seconds: 2))..effect = ClipEffect.glint;
    final args = ExportCommand(project: Project()..clips.add(c), outputPath: '/o.mp4').build();
    final graph = args[args.indexOf('-filter_complex') + 1];
    expect(graph, contains('blend=c0_mode=screen'));
    expect(graph, contains('[ga0][gb0]'));
  });

  test('spot con clip video: tratto scelto e scheda del pezzo', () {
    // Clip lunga 10 s: 1,6 s a video a 0,7× = 1,12 s di girato, al centro.
    final (a, b) = spotVideoSegment(const Duration(seconds: 10), 0.5, 1.6);
    expect((b - a).inMilliseconds, closeTo(1120, 2));
    expect(a.inMilliseconds, greaterThan(600));
    expect(b.inMilliseconds, lessThan(9400));
    // Verso la fine non oltrepassa il margine finale.
    final (_, e2) = spotVideoSegment(const Duration(seconds: 10), 1.0, 3.6);
    expect(e2.inMilliseconds, lessThanOrEqualTo(9400));
    // Clip molto corta: usa tutta la parte centrale disponibile.
    final (s3, e3) = spotVideoSegment(const Duration(milliseconds: 1500), 0.5, 3.0);
    expect(s3, greaterThan(Duration.zero));
    expect(e3, lessThan(const Duration(milliseconds: 1500)));

    final r = SpotRequest(photos: const [], brand: 'Omega', model: 'Seamaster', year: '1962', caliber: 'cal. 552');
    expect(r.detailsLine, '1962  ·  CAL. 552');
    expect(SpotRequest(photos: const [], brand: '').detailsLine, '');
  });

  test('spot vintage: racconto, tagli a tempo, sonoro e titolo con le grazie', () {
    // Ruoli in disordine: polso, quadrante, in mano, fondello.
    final plan = planVintage(const [ShotRole.wrist, ShotRole.dial, ShotRole.hand, ShotRole.caseback]);
    expect(plan.first.item, 2); // si apre con l'orologio in mano
    expect(plan.last.item, 0); // si chiude al polso
    expect(plan.last.secs, closeTo(5 * vintageBeat, 1e-9));
    // Ogni durata è un multiplo della battuta.
    for (final s in plan) {
      final beats = s.secs / vintageBeat;
      expect((beats - beats.round()).abs(), lessThan(1e-9));
    }
    // Prima inquadrature lunghe, poi tagli più veloci.
    expect(plan.first.secs, greaterThan(plan[plan.length - 2].secs));
    final total = plan.fold<double>(0, (t, s) => t + s.secs);
    expect(total, greaterThanOrEqualTo(13));
    // Una sola foto: funziona lo stesso.
    expect(planVintage(const [ShotRole.hero]).length, greaterThan(2));
    expect(planVintage(const []), isEmpty);

    final dir = Directory.systemTemp.createTempSync();
    final wav = '${dir.path}/v.wav';
    writeVintageSoundtrack(wav, 5, [0, 2.4, 3.6]);
    final bytes = File(wav).readAsBytesSync();
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(bytes.length, 44 + 5 * 44100 * 4);

    final o = VideoOverlay(kind: OverlayKind.text, text: 'ROLEX', start: Duration.zero,
        end: const Duration(seconds: 1), serif: true);
    expect(VideoOverlay.fromJson(o.toJson()).serif, isTrue);
    final old = o.toJson()..remove('serif');
    expect(VideoOverlay.fromJson(old).serif, isFalse);

    final r = SpotRequest(photos: const [], brand: 'Rolex', model: 'Day-Date', year: '1972');
    expect(r.titleLine, 'ROLEX DAY-DATE 1972');
    expect(r.videoRole(3), ShotRole.hand);
  });

  test('spot vintage: macro su corona e quadrante', () {
    // Le riprese intere diventano macro nella parte veloce.
    final plan = planVintage(const [ShotRole.hand, ShotRole.hand, ShotRole.wrist]);
    expect(plan.first.focus, isNull);
    expect(plan.last.focus, isNull);
    final macros = plan.where((s) => s.focus != null).map((s) => s.focus).toSet();
    expect(macros, contains(ShotRole.crown));
    expect(macros, contains(ShotRole.dial));
    // Una clip già di dettaglio resta sul suo dettaglio.
    final p2 = planVintage(const [ShotRole.hand, ShotRole.crown, ShotRole.wrist]);
    expect(p2.where((s) => s.item == 1).every((s) => s.focus == ShotRole.crown), isTrue);

    // Immagine finta: sfondo liscio, "cassa" a scacchi in (180, 140) e corona a destra.
    const w = 320, h = 400;
    final px = Uint8List(w * h * 4);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = (y * w + x) * 4;
        var v = 90 + (x + y) ~/ 20;
        final dx = x - 180, dy = y - 140;
        if (dx * dx + dy * dy < 60 * 60) v = ((x ~/ 4 + y ~/ 4) % 2 == 0) ? 230 : 40;
        if (x >= 240 && x < 252 && (y - 140).abs() < 8) v = ((x + y) % 4 < 2) ? 240 : 30;
        px[i] = v;
        px[i + 1] = v;
        px[i + 2] = v;
        px[i + 3] = 255;
      }
    }
    final f = watchFocus(px, w, h);
    expect(f.cx, closeTo(180, 25));
    expect(f.cy, closeTo(140, 25));
    expect(f.head, inInclusiveRange(70, 170));
    expect(f.crownX, greaterThan(f.cx + 30));
    final big = f.scaled(640, 800);
    expect(big.cx, closeTo(f.cx * 2, 1e-9));

    final (tx, ty, side) = macroArea(f, ShotRole.crown)!;
    expect(tx, greaterThan(f.cx));
    expect(side, lessThan(f.head));
    expect(macroArea(f, ShotRole.wrist), isNull);

    // Clip 4K verticale, macro sulla corona a destra: zoom alto, spostato a destra.
    final crop = videoMacroCrop(
        srcW: 2160, srcH: 3840, outAspect: 9 / 16, tx: 1700, ty: 1900, side: 400, maxZoom: videoMaxZoom(2160, 3840));
    expect(crop.zoom, closeTo(3.0, 1e-9));
    expect(crop.x, greaterThan(0.3));
    expect(crop.y, closeTo(0, 0.1));
    // Clip 1080p: lo zoom si ferma prima per non perdere nitidezza.
    expect(videoMaxZoom(1080, 1920), closeTo(1.6, 1e-9));
    expect(videoMaxZoom(0, 0), 1.5);
    // Il ritaglio "pieno" si salva nel progetto.
    final vc = VideoClip(path: 'a.mp4', sourceDuration: const Duration(seconds: 2), hasAudio: false, cropZoom: 2, cropFill: true);
    expect(VideoClip.fromJson(vc.toJson()).cropFill, isTrue);
  });

  test('progetto vuoto lancia un errore', () {
    expect(() => ExportCommand(project: Project(), outputPath: '/o.mp4').build(), throwsStateError);
  });

  // Usato dalla CI: genera un comando con TUTTI gli effetti e le transizioni
  // su video veri, poi la CI lo esegue con FFmpeg.
  test('genera comando completo per la verifica in CI', () {
    final dir = Platform.environment['CLIPFORGE_MEDIA'];
    if (dir == null) return;
    for (final bg in CanvasBackground.values) {
      final p = Project()
        ..background = bg
        ..resolution = bg == CanvasBackground.blur ? 720 : 1080
        ..fps = bg == CanvasBackground.white ? 24 : 30
        ..meme = bg == CanvasBackground.black
        ..memeWhite = false;
      final effects = ClipEffect.values;
      final transitions = TransitionType.values;
      final n = transitions.length;
      for (var i = 0; i < n; i++) {
        final withAudio = i.isEven;
        if (i == 3) {
          p.clips.add(VideoClip.image('$dir/photo.jpg', duration: const Duration(seconds: 2))
            ..transition = transitions[i]
            ..quarterTurns = 1);
          continue;
        }
        if (i == 5 || i == 8) {
          // Spot prodotto: movimento di camera su foto (con e senza rotazione).
          p.clips.add(VideoClip.image('$dir/photo.jpg', duration: const Duration(milliseconds: 2200))
            ..width = 800
            ..height = 600
            ..effect = i == 5 ? ClipEffect.glint : ClipEffect.spotlight
            ..transition = transitions[i]
            ..motion = KenBurns(
              linear: i == 8,
              px: 0.2, py: 0.0, pw: 0.6, ph: 1.0,
              from: const ShotRect(0.05, 0.05, 0.9),
              to: const ShotRect(0.4, 0.3, 0.35),
              rotFrom: i == 5 ? -2 : 0,
              rotTo: i == 5 ? 2 : 0,
            ));
          continue;
        }
        p.clips.add(VideoClip(
          path: '$dir/${withAudio ? 'a' : 'b'}.mp4',
          sourceDuration: const Duration(seconds: 4),
          hasAudio: withAudio,
          trimStart: const Duration(milliseconds: 500),
          trimEnd: const Duration(milliseconds: 2500),
          speed: i % 3 == 0 ? 1.5 : 1.0,
          effect: effects[i % effects.length],
          filter: VideoFilter.values[i % VideoFilter.values.length],
          transition: transitions[i],
          transitionDuration: const Duration(milliseconds: 400),
          quarterTurns: i % 4,
          width: withAudio ? 1280 : 720,
          height: withAudio ? 720 : 1280,
          speedCurve: SpeedCurve.values[i % SpeedCurve.values.length],
          adjust: i % 3 == 1 ? const ColorAdjust(brightness: 0.1, contrast: 1.2, saturation: 1.3, warmth: 0.5, sharpen: 0.5) : const ColorAdjust(),
          stabilize: i == 5,
          cropZoom: i % 4 == 2 ? 1.5 : 1.0,
          cropX: 0.3,
          cropY: -0.2,
          fadeIn: withAudio ? const Duration(milliseconds: 300) : Duration.zero,
          fadeOut: withAudio ? const Duration(milliseconds: 300) : Duration.zero,
          bgMask: withAudio && i % 4 == 0 ? '$dir/maskvid.mp4' : null,
          denoise: i == 2,
          voiceFx: withAudio ? AudioFx.values[i % AudioFx.values.length] : AudioFx.none,
        ));
      }
      // Sovrapposizioni: video con green screen + maschera + movimento, foto.
      p.pips.addAll([
        PipLayer(
          path: '$dir/green.mp4',
          isImage: false,
          sourceDuration: const Duration(seconds: 4),
          width: 640,
          height: 360,
          hasAudio: true,
          start: const Duration(seconds: 1),
          trimStart: const Duration(milliseconds: 500),
          trimEnd: const Duration(milliseconds: 3500),
          mask: MaskShape.circle,
          bgMask: '$dir/maskvid.mp4',
          toScale: 0.7,
          rotation: 0.2,
          toRotation: -0.4,
          chroma: const Color(0xFF00FF00),
          opacity: 0.8,
          toCx: 0.8,
          toCy: 0.6,
        ),
        PipLayer(
          path: '$dir/photo.jpg',
          isImage: true,
          sourceDuration: const Duration(minutes: 10),
          width: 800,
          height: 600,
          hasAudio: false,
          start: const Duration(seconds: 5),
          trimEnd: const Duration(seconds: 2),
          scale: 0.3,
          track: [0, 0.3, 0.3, 0.5, 0.35, 0.32, 1.0, 0.45, 0.4, 1.5, 0.5, 0.42],
        ),
      ]);
      p.audios.addAll([
        AudioItem(path: '$dir/voice.m4a', start: const Duration(milliseconds: 1500),
            duration: const Duration(seconds: 2), fx: AudioFx.echo, denoise: true),
        AudioItem(path: '$dir/a.mp4', start: const Duration(seconds: 3), duration: const Duration(seconds: 2),
            sourceStart: const Duration(seconds: 1), fadeIn: const Duration(milliseconds: 500),
            fadeOut: const Duration(milliseconds: 500)),
        AudioItem(path: '$dir/voice.m4a', start: const Duration(seconds: 6),
            duration: const Duration(seconds: 2), isVoice: false, fx: AudioFx.chipmunk),
      ]);
      p.music = MusicTrack(path: '$dir/m.mp3', duration: const Duration(seconds: 3));
      final overlays = <RenderedOverlay>[];
      var k = 0;
      for (final ai in AnimIn.values) {
        final o = VideoOverlay(
          kind: OverlayKind.text,
          text: 'x',
          start: Duration(milliseconds: 500 + k * 1500),
          end: Duration(milliseconds: 2500 + k * 1500),
          animIn: ai,
          animOut: AnimOut.values[k % AnimOut.values.length],
          cx: 0.3 + 0.1 * (k % 4),
          toScale: k == 1 ? 1.8 : null,
          toRotation: k == 2 ? 1.0 : null,
          track: k == 3 ? [0, 0.4, 0.4, 0.5, 0.45, 0.5, 1.0, 0.5, 0.55] : null,
        );
        p.overlays.add(o);
        overlays.add(RenderedOverlay(o, '$dir/ov.png', 300, 100));
        k++;
      }
      final args = ExportCommand(
        project: p,
        outputPath: '$dir/out_${bg.name}.mp4',
        overlays: overlays,
        pipMasks: {0: '$dir/mask.png'},
        preset: 'ultrafast',
      ).build();
      File('$dir/args_${bg.name}.json').writeAsStringSync(jsonEncode(args));
      File('$dir/expected_${bg.name}.txt')
          .writeAsStringSync((p.totalDuration.inMicroseconds / 1e6).toStringAsFixed(3));
    }

    // Spot con clip video (come le monta lo spot prodotto): rallentate, mute,
    // colore da pubblicità, ingrandite, alternate a foto e nero.
    final spot = Project(aspect: AspectRatioPreset.portrait)
      ..background = CanvasBackground.black
      ..fps = 30;
    final black = VideoClip.image('$dir/photo.jpg', duration: const Duration(milliseconds: 800))
      ..effect = ClipEffect.none
      ..transition = TransitionType.fadeBlack
      ..transitionDuration = const Duration(milliseconds: 350);
    VideoClip vid(String f, double at, double secs, {double zoom = 1.0, bool fade = false}) {
      final (a, b) = spotVideoSegment(const Duration(seconds: 4), at, secs);
      return VideoClip(
        path: '$dir/$f',
        sourceDuration: const Duration(seconds: 4),
        hasAudio: false,
        volume: 0,
        trimStart: a,
        trimEnd: b,
        speed: spotVideoSpeed,
        width: f == 'a.mp4' ? 1280 : 720,
        height: f == 'a.mp4' ? 720 : 1280,
        effect: ClipEffect.spotlight,
        adjust: const ColorAdjust(brightness: -0.04, contrast: 1.25, saturation: 0.85, sharpen: 0.4),
        cropZoom: zoom,
        transition: fade ? TransitionType.fadeBlack : TransitionType.none,
        transitionDuration: const Duration(milliseconds: 450),
      );
    }

    spot.clips.addAll([
      black,
      VideoClip.image('$dir/photo.jpg', duration: const Duration(seconds: 2))
        ..width = 800
        ..height = 600
        ..effect = ClipEffect.glint,
      vid('a.mp4', 0.5, 1.6),
      vid('b.mp4', 0.3, 1.6, zoom: 1.4),
      vid('a.mp4', 0.65, 3.6),
      vid('b.mp4', 0.9, 1.9, zoom: 1.3, fade: true),
      VideoClip.image('$dir/photo.jpg', duration: const Duration(seconds: 3))..effect = ClipEffect.none,
    ]);
    spot.audios.add(AudioItem(path: '$dir/m.mp3', start: Duration.zero, duration: const Duration(seconds: 3),
        isVoice: false));
    final titles = [
      VideoOverlay(kind: OverlayKind.text, text: 'S E A M A S T E R', start: const Duration(seconds: 6),
          end: const Duration(seconds: 9), fontSize: 42, outline: false, cy: 0.84),
      VideoOverlay(kind: OverlayKind.text, text: '1962  ·  CAL. 552', start: const Duration(milliseconds: 6500),
          end: const Duration(seconds: 9), fontSize: 26, outline: false, cy: 0.885),
    ];
    spot.overlays.addAll(titles);
    final spotArgs = ExportCommand(
      project: spot,
      outputPath: '$dir/out_spotvideo.mp4',
      overlays: [for (final o in titles) RenderedOverlay(o, '$dir/ov.png', 300, 100)],
      preset: 'ultrafast',
    ).build();
    File('$dir/args_spotvideo.json').writeAsStringSync(jsonEncode(spotArgs));

    // Spot vintage caldo: sfondo sfocato, vignetta, colore caldo, tagli secchi.
    final vintage = Project(aspect: AspectRatioPreset.portrait)
      ..background = CanvasBackground.blur
      ..fps = 30
      ..resolution = 720;
    for (final shot in planVintage(const [ShotRole.hand, ShotRole.dial, ShotRole.caseback, ShotRole.wrist])) {
      if (shot.item == 1) {
        vintage.clips.add(VideoClip.image('$dir/photo.jpg', duration: Duration(milliseconds: (shot.secs * 1000).round()))
          ..width = 800
          ..height = 600
          ..effect = ClipEffect.vignette
          ..adjust = vintageLook
          ..motion = KenBurns(linear: true, px: 0.2, py: 0, pw: 0.6, ph: 1,
              from: const ShotRect(0, 0, 1), to: const ShotRect(0.05, 0.03, 0.9)));
        continue;
      }
      final f = shot.item.isEven ? 'a.mp4' : 'b.mp4';
      final (a, b) = spotVideoSegment(const Duration(seconds: 4), shot.at, shot.secs, speed: vintageVideoSpeed);
      vintage.clips.add(VideoClip(
        path: '$dir/$f',
        sourceDuration: const Duration(seconds: 4),
        hasAudio: false,
        volume: 0,
        trimStart: a,
        trimEnd: b,
        speed: vintageVideoSpeed,
        width: f == 'a.mp4' ? 1280 : 720,
        height: f == 'a.mp4' ? 720 : 1280,
        effect: ClipEffect.vignette,
        adjust: vintageLook,
        cropZoom: shot.focus != null ? 2.0 : 1.0,
        cropX: shot.focus == ShotRole.crown ? 0.8 : 0.0,
        cropFill: shot.focus != null,
      ));
    }
    vintage.audios.add(AudioItem(path: '$dir/m.mp3', start: Duration.zero, duration: const Duration(seconds: 3),
        isVoice: false));
    final vTitle = VideoOverlay(kind: OverlayKind.text, text: 'ROLEX DAY-DATE 1972', start: const Duration(milliseconds: 200),
        end: const Duration(milliseconds: 4800), fontSize: 40, outline: false, serif: true, cy: 0.11);
    vintage.overlays.add(vTitle);
    final vArgs = ExportCommand(
      project: vintage,
      outputPath: '$dir/out_vintage.mp4',
      overlays: [RenderedOverlay(vTitle, '$dir/ov.png', 300, 100)],
      preset: 'ultrafast',
    ).build();
    File('$dir/args_vintage.json').writeAsStringSync(jsonEncode(vArgs));
    File('$dir/expected_vintage.txt')
        .writeAsStringSync((vintage.totalDuration.inMicroseconds / 1e6).toStringAsFixed(3));
    File('$dir/expected_spotvideo.txt')
        .writeAsStringSync((spot.totalDuration.inMicroseconds / 1e6).toStringAsFixed(3));
  });
}
