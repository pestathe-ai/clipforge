import 'dart:math' as math;
import 'dart:typed_data';

/// Analisi della foto ridotta (RGBA): restituisce
/// [sx, sy, sw, sh, d1x, d1y, d1size, d2x, ...] in pixel della foto ridotta.
/// Soggetto = zona diversa dallo sfondo (colore dei bordi) o ricca di bordi;
/// dettagli = finestre con più contrasto locale (lancette, indici, logo...).
List<double> analyzePhoto(Uint8List rgba, int w, int h) {
  final n = w * h;
  final gray = Float64List(n);
  for (var i = 0; i < n; i++) {
    gray[i] = 0.299 * rgba[i * 4] + 0.587 * rgba[i * 4 + 1] + 0.114 * rgba[i * 4 + 2];
  }
  // Colore dello sfondo: media dei bordi.
  var br = 0.0, bg = 0.0, bb = 0.0, bc = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (x > 3 && x < w - 4 && y > 3 && y < h - 4) continue;
      final i = (y * w + x) * 4;
      br += rgba[i];
      bg += rgba[i + 1];
      bb += rgba[i + 2];
      bc++;
    }
  }
  br /= bc;
  bg /= bc;
  bb /= bc;

  // Gradiente (Sobel).
  final grad = Float64List(n);
  var gmax = 1.0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      double g(int dx, int dy) => gray[(y + dy) * w + x + dx];
      final gx = -g(-1, -1) - 2 * g(-1, 0) - g(-1, 1) + g(1, -1) + 2 * g(1, 0) + g(1, 1);
      final gy = -g(-1, -1) - 2 * g(0, -1) - g(1, -1) + g(-1, 1) + 2 * g(0, 1) + g(1, 1);
      final m = math.sqrt(gx * gx + gy * gy);
      grad[y * w + x] = m;
      if (m > gmax) gmax = m;
    }
  }

  // Soggetto.
  final xs = <int>[], ys = <int>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      final dr = rgba[i * 4] - br, dg = rgba[i * 4 + 1] - bg, db = rgba[i * 4 + 2] - bb;
      final diff = math.sqrt(dr * dr + dg * dg + db * db) / 441;
      if (diff > 0.16 || grad[i] / gmax > 0.3) {
        xs.add(x);
        ys.add(y);
      }
    }
  }
  double sx = 0, sy = 0, sw = w.toDouble(), sh = h.toDouble();
  if (xs.length > n * 0.02) {
    xs.sort();
    ys.sort();
    double pct(List<int> v, double q) => v[(q * (v.length - 1)).round()].toDouble();
    sx = pct(xs, 0.03);
    final ex = pct(xs, 0.97);
    sy = pct(ys, 0.03);
    final ey = pct(ys, 0.97);
    sw = math.max(8, ex - sx);
    sh = math.max(8, ey - sy);
  }

  // Immagine integrale del gradiente.
  final integ = Float64List((w + 1) * (h + 1));
  for (var y = 0; y < h; y++) {
    var row = 0.0;
    for (var x = 0; x < w; x++) {
      row += grad[y * w + x];
      integ[(y + 1) * (w + 1) + x + 1] = integ[y * (w + 1) + x + 1] + row;
    }
  }
  double sum(int x0, int y0, int x1, int y1) =>
      integ[y1 * (w + 1) + x1] - integ[y0 * (w + 1) + x1] - integ[y1 * (w + 1) + x0] + integ[y0 * (w + 1) + x0];

  // Dettagli: finestre quadrate dentro il soggetto, con soppressione dei vicini.
  final out = <double>[sx, sy, sw, sh];
  final cands = <(double, double, double, double)>[]; // punteggio, cx, cy, lato
  for (final f in [0.22, 0.3]) {
    final win = math.max(8, (math.min(sw, sh) * f).round());
    final step = math.max(2, win ~/ 5);
    for (var y = sy.round(); y + win <= (sy + sh).round() && y + win < h; y += step) {
      for (var x = sx.round(); x + win <= (sx + sw).round() && x + win < w; x += step) {
        final s = sum(x, y, x + win, y + win) / (win * win);
        cands.add((s, x + win / 2, y + win / 2, win.toDouble()));
      }
    }
  }
  cands.sort((a, b) => b.$1.compareTo(a.$1));
  final picked = <(double, double, double, double)>[];
  for (final c in cands) {
    if (picked.length >= 3) break;
    final far = picked.every((p) {
      final d = math.sqrt(math.pow(p.$2 - c.$2, 2) + math.pow(p.$3 - c.$3, 2));
      return d > math.max(p.$4, c.$4) * 0.9;
    });
    if (far) picked.add(c);
  }
  for (final c in picked) {
    out.addAll([c.$2, c.$3, c.$4]);
  }
  return out;
}

/// Dove si trova l'orologio in un fotogramma (pixel dell'immagine analizzata).
class WatchFocus {
  const WatchFocus({
    required this.w,
    required this.h,
    required this.cx,
    required this.cy,
    required this.head,
    required this.crownX,
    required this.crownY,
  });

  /// Dimensioni dell'immagine analizzata.
  final int w, h;

  /// Centro della cassa e suo lato (circa il diametro).
  final double cx, cy, head;

  /// Punto della corona (di solito alle 3).
  final double crownX, crownY;

  /// Stesso punto in un'immagine di dimensioni [tw]×[th].
  WatchFocus scaled(int tw, int th) {
    final kx = tw / w, ky = th / h, k = math.min(kx, ky);
    return WatchFocus(
        w: tw, h: th, cx: cx * kx, cy: cy * ky, head: head * k, crownX: crownX * kx, crownY: crownY * ky);
  }
}

/// Trova la cassa dell'orologio cercando la zona più nitida e ricca di
/// dettagli (indici, lancette, lunetta): nei video di orologi lo sfondo è
/// sfocato e il quadrante è a fuoco. La corona è il punto più a destra della
/// stessa zona, all'altezza del centro. Funzione pura (testabile).
WatchFocus watchFocus(Uint8List rgba, int w, int h) {
  final n = w * h;
  final gray = Float64List(n);
  for (var i = 0; i < n; i++) {
    gray[i] = 0.299 * rgba[i * 4] + 0.587 * rgba[i * 4 + 1] + 0.114 * rgba[i * 4 + 2];
  }
  // Nitidezza: gradiente centrale.
  final c = math.max(4, math.min(w, h) ~/ 24);
  final gw = math.max(1, w ~/ c), gh = math.max(1, h ~/ c);
  final cell = Float64List(gw * gh);
  for (var y = 1; y < math.min(h - 1, gh * c); y++) {
    for (var x = 1; x < math.min(w - 1, gw * c); x++) {
      final gx = gray[y * w + x + 1] - gray[y * w + x - 1];
      final gy = gray[(y + 1) * w + x] - gray[(y - 1) * w + x];
      cell[(y ~/ c) * gw + x ~/ c] += math.sqrt(gx * gx + gy * gy);
    }
  }
  // Media 3×3 e leggera preferenza per il centro del quadro.
  final sm = Float64List(gw * gh);
  var best = -1.0;
  var px = gw ~/ 2, py = gh ~/ 2;
  for (var y = 0; y < gh; y++) {
    for (var x = 0; x < gw; x++) {
      var s = 0.0;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          s += cell[(y + dy).clamp(0, gh - 1) * gw + (x + dx).clamp(0, gw - 1)];
        }
      }
      final ox = (x + 0.5) / gw - 0.5, oy = (y + 0.5) / gh - 0.5;
      final v = s / 9 * (1 - 1.4 * (ox * ox + oy * oy));
      sm[y * gw + x] = v;
      if (v > best) {
        best = v;
        px = x;
        py = y;
      }
    }
  }
  // Zona connessa intorno al punto più nitido.
  final thr = best * 0.38;
  final inComp = List<bool>.filled(gw * gh, false);
  final stack = <int>[py * gw + px];
  inComp[py * gw + px] = true;
  var x0 = px, x1 = px, y0 = py, y1 = py;
  var sx = 0.0, sy = 0.0, sw = 0.0;
  while (stack.isNotEmpty) {
    final i = stack.removeLast();
    final x = i % gw, y = i ~/ gw;
    final wt = math.max(0.0, sm[i]);
    sx += (x + 0.5) * wt;
    sy += (y + 0.5) * wt;
    sw += wt;
    x0 = math.min(x0, x);
    x1 = math.max(x1, x);
    y0 = math.min(y0, y);
    y1 = math.max(y1, y);
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final xx = x + dx, yy = y + dy;
      if (xx < 0 || yy < 0 || xx >= gw || yy >= gh) continue;
      final j = yy * gw + xx;
      if (!inComp[j] && sm[j] > thr) {
        inComp[j] = true;
        stack.add(j);
      }
    }
  }
  final cx = sw > 0 ? sx / sw * c : (px + 0.5) * c;
  final cy = sw > 0 ? sy / sw * c : (py + 0.5) * c;
  final head = math.max(math.min((x1 - x0 + 1) * c, (y1 - y0 + 1) * c).toDouble(), math.min(w, h) * 0.18);
  // Corona: cella più a destra della zona, nella fascia del centro.
  var rx = -1;
  for (var y = y0; y <= y1; y++) {
    if (((y + 0.5) * c - cy).abs() >= head * 0.3) continue;
    for (var x = x1; x >= x0; x--) {
      if (inComp[y * gw + x]) {
        rx = math.max(rx, x);
        break;
      }
    }
  }
  final crownX = rx < 0 ? cx + head * 0.5 : math.min((rx + 1) * c.toDouble(), cx + head * 0.75);
  return WatchFocus(w: w, h: h, cx: cx, cy: cy, head: head, crownX: crownX, crownY: cy);
}
