import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'db.dart';
import 'main.dart';

// Logo RuangKopi (digambar dengan CustomPaint)
class Logo extends StatelessWidget {
  final double s;
  const Logo({super.key, this.s = 48});
  @override
  Widget build(BuildContext c) => SizedBox(width: s, height: s, child: CustomPaint(painter: _LogoP()));
}

class _LogoP extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final w = z.width;
    final ctr = Offset(w / 2, w / 2);
    final line = Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = w * .04;
    c.drawCircle(ctr, w * .48, Paint()..color = maroonL);
    c.drawCircle(ctr, w * .48, line);
    c.drawCircle(ctr, w * .42, line..strokeWidth = w * .01);
    final fill = Paint()..color = gold;
    c.drawPath(
        Path()
          ..moveTo(w * .28, w * .46)..lineTo(w * .64, w * .46)
          ..quadraticBezierTo(w * .64, w * .70, w * .46, w * .70)
          ..quadraticBezierTo(w * .28, w * .70, w * .28, w * .46)..close(),
        fill);
    c.drawArc(Rect.fromLTWH(w * .58, w * .48, w * .16, w * .14), -1.57, 3.14, false,
        Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = w * .035);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * .22, w * .73, w * .48, w * .03), Radius.circular(w)), fill);
    final st = Paint()..color = cream..style = PaintingStyle.stroke..strokeWidth = w * .025..strokeCap = StrokeCap.round;
    for (final x in [.37, .46, .55]) {
      c.drawPath(Path()..moveTo(w * x, w * .40)..cubicTo(w * (x - .05), w * .33, w * (x + .05), w * .28, w * x, w * .21), st);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

// Gambar default meja (tampak atas, kursi sesuai kapasitas)
class TableArt extends CustomPainter {
  final int kap;
  TableArt(this.kap);
  @override
  void paint(Canvas c, Size z) {
    final r = z.shortestSide, ctr = Offset(z.width / 2, z.height / 2);
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF2F0A11));
    final n = min(kap, 8);
    for (var i = 0; i < n; i++) {
      final a = 2 * pi * i / n;
      c.drawCircle(ctr + Offset(cos(a), sin(a)) * r * .36, r * .07, Paint()..color = const Color(0xFFB08968));
    }
    c.drawCircle(ctr, r * .23, Paint()..color = const Color(0xFF8B5E3C));
    c.drawCircle(ctr, r * .23, Paint()..color = gold..style = PaintingStyle.stroke..strokeWidth = r * .02);
  }

  @override
  bool shouldRepaint(_) => false;
}

class MejaImg extends StatelessWidget {
  final Map m;
  final double s;
  const MejaImg(this.m, {super.key, this.s = 68});
  @override
  Widget build(BuildContext c) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: s, height: s,
          child: (m['foto'] ?? '').toString().isNotEmpty
              ? Image.memory(base64Decode(m['foto']), fit: BoxFit.cover, gaplessPlayback: true)
              : CustomPaint(painter: TableArt(m['kapasitas'])),
        ),
      );
}

// Layar interaktif untuk menggeser & memperbesar/mengecilkan foto sebelum disimpan
class FotoAdjustScreen extends StatefulWidget {
  final Uint8List bytes;
  final String title;
  const FotoAdjustScreen({super.key, required this.bytes, this.title = 'Sesuaikan Foto'});
  @override
  State<FotoAdjustScreen> createState() => _FotoAdjustScreenState();
}

class _FotoAdjustScreenState extends State<FotoAdjustScreen> {
  final TransformationController _tc = TransformationController();
  double _scale = 1.0;

  void _setScale(double value) {
    final clamped = value.clamp(1.0, 4.0);
    setState(() => _scale = clamped);
    final current = _tc.value.clone();
    final currentScale = current.getMaxScaleOnAxis();
    final factor = currentScale == 0 ? clamped : clamped / currentScale;
    final matrix = current.clone()..scale(factor);
    _tc.value = matrix;
  }

  void _reset() {
    setState(() {
      _scale = 1.0;
      _tc.value = Matrix4.identity();
    });
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) {
    return Scaffold(
      backgroundColor: wine,
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Reset posisi & zoom',
            icon: const Icon(Icons.refresh),
            onPressed: _reset,
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 12),
          const Text(
            'Geser (pan) atau cubit/geser slider untuk menyesuaikan foto',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: cream),
          ),
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final boxSize = min(constraints.maxWidth - 36, constraints.maxHeight - 36).clamp(220.0, 380.0);
                  return Container(
                    width: boxSize,
                    height: boxSize,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: gold, width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 8))],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(
                        children: [
                          InteractiveViewer(
                            transformationController: _tc,
                            minScale: 1.0,
                            maxScale: 4.0,
                            panEnabled: true,
                            scaleEnabled: true,
                            boundaryMargin: const EdgeInsets.all(120),
                            onInteractionUpdate: (_) {
                              final s = _tc.value.getMaxScaleOnAxis().clamp(1.0, 4.0);
                              if ((s - _scale).abs() > 0.02) {
                                setState(() => _scale = s);
                              }
                            },
                            child: SizedBox(
                              width: boxSize,
                              height: boxSize,
                              child: Image.memory(widget.bytes, fit: BoxFit.cover),
                            ),
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size(boxSize, boxSize),
                              painter: _CropGridPainter(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                const Icon(Icons.zoom_out, color: gold, size: 20),
                Expanded(
                  child: Slider(
                    value: _scale,
                    min: 1.0,
                    max: 4.0,
                    activeColor: gold,
                    inactiveColor: maroonL,
                    onChanged: _setScale,
                  ),
                ),
                const Icon(Icons.zoom_in, color: gold, size: 20),
                Text('${_scale.toStringAsFixed(1)}x', style: const TextStyle(color: gold, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    onPressed: () => Navigator.pop(c, null),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.check),
                    label: const Text('Gunakan Foto'),
                    onPressed: () => Navigator.pop(c, base64Encode(widget.bytes)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CropGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 1;
    final w3 = size.width / 3;
    final h3 = size.height / 3;
    canvas.drawLine(Offset(w3, 0), Offset(w3, size.height), p);
    canvas.drawLine(Offset(w3 * 2, 0), Offset(w3 * 2, size.height), p);
    canvas.drawLine(Offset(0, h3), Offset(size.width, h3), p);
    canvas.drawLine(Offset(0, h3 * 2), Offset(size.width, h3 * 2), p);
  }

  @override
  bool shouldRepaint(_) => false;
}

// Ambil foto dari kamera / galeri, buka penyesuaian geser/zoom, lalu simpan (base64) ke SQLite
Future<bool> pickFoto(BuildContext c, int id) async {
  final src = await showModalBottomSheet<ImageSource>(
    context: c,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => LiquidGlassPanel(
      borderRadius: 28,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 42,
            height: 4,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(color: cream.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(99)),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera, color: gold),
            title: const Text('Ambil dari Kamera'),
            onTap: () => Navigator.pop(sheetCtx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: gold),
            title: const Text('Pilih dari Galeri'),
            onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery),
          ),
        ]),
      ),
    ),
  );
  if (src == null) return false;
  try {
    final x = await ImagePicker().pickImage(source: src, maxWidth: 1080, imageQuality: 85);
    if (x == null) return false;
    final rawBytes = await x.readAsBytes();
    if (!c.mounted) return false;
    final adjustedBase64 = await Navigator.push<String>(
      c,
      route(FotoAdjustScreen(bytes: rawBytes, title: 'Geser & Atur Foto Meja')),
    );
    if (adjustedBase64 == null || adjustedBase64.isEmpty) return false;
    await DB.setFoto(id, adjustedBase64);
    Snd.play('success');
    return true;
  } catch (_) {
    if (c.mounted) toast(c, 'Gagal mengambil foto');
    return false;
  }
}

// Komponen Liquid Glass bergaya iOS 27
class LiquidGlassPanel extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final double blurSigma;
  final EdgeInsetsGeometry? padding;
  final Color? tintColor;
  final List<BoxShadow>? boxShadow;

  const LiquidGlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.blurSigma = 22,
    this.padding,
    this.tintColor,
    this.boxShadow,
  });

  @override
  Widget build(BuildContext context) {
    final baseTint = tintColor ?? Colors.white.withValues(alpha: 0.11);
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                baseTint.withValues(alpha: (baseTint.a + 0.06).clamp(0.0, 1.0)),
                baseTint.withValues(alpha: (baseTint.a * 0.72).clamp(0.0, 1.0)),
                gold.withValues(alpha: 0.06),
              ],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.24),
              width: 1.15,
            ),
            boxShadow: boxShadow ??
                [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.34),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
          ),
          child: child,
        ),
      ),
    );
  }
}

// Dock navigasi bawah Liquid Glass yang dapat digeser (drag/swipe) dengan animasi smooth
class LiquidGlassNavDock extends StatefulWidget {
  final int currentIndex;
  final List<(IconData, IconData, String)> items;
  final ValueChanged<int> onChanged;

  const LiquidGlassNavDock({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onChanged,
  });

  @override
  State<LiquidGlassNavDock> createState() => _LiquidGlassNavDockState();
}

class _LiquidGlassNavDockState extends State<LiquidGlassNavDock> {
  double? _dragFraction;

  int _fractionToIndex(double frac) {
    final count = widget.items.length;
    final clamped = frac.clamp(0.0, 1.0);
    return (clamped * (count - 1) + 0.5).floor().clamp(0, count - 1);
  }

  void _updateFromLocalDx(double dx, double width) {
    final count = widget.items.length;
    if (count <= 1 || width <= 0) return;
    final itemW = width / count;
    final centerOffset = itemW / 2;
    final usableW = max(1.0, width - itemW);
    final frac = ((dx - centerOffset) / usableW).clamp(0.0, 1.0);
    setState(() => _dragFraction = frac);
    final targetIdx = _fractionToIndex(frac);
    if (targetIdx != widget.currentIndex) {
      Snd.play('click');
      widget.onChanged(targetIdx);
    }
  }

  void _endDrag() {
    if (_dragFraction != null) {
      final finalIdx = _fractionToIndex(_dragFraction!);
      if (finalIdx != widget.currentIndex) {
        Snd.play('click');
        widget.onChanged(finalIdx);
      }
      setState(() => _dragFraction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    final activeFrac = _dragFraction ?? (count <= 1 ? 0.0 : widget.currentIndex / (count - 1));
    final isDragging = _dragFraction != null;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: LiquidGlassPanel(
          borderRadius: 34,
          blurSigma: 26,
          tintColor: maroonL.withValues(alpha: 0.45),
          child: SizedBox(
            height: 68,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalW = constraints.maxWidth;
                final itemW = totalW / count;
                final pillW = (itemW - 8).clamp(44.0, 120.0);
                final minLeft = 4.0;
                final maxLeft = max(minLeft, totalW - pillW - 4.0);
                final pillLeft = minLeft + (maxLeft - minLeft) * activeFrac;

                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragStart: (d) => _updateFromLocalDx(d.localPosition.dx, totalW),
                  onHorizontalDragUpdate: (d) => _updateFromLocalDx(d.localPosition.dx, totalW),
                  onHorizontalDragEnd: (_) => _endDrag(),
                  onHorizontalDragCancel: _endDrag,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      AnimatedPositioned(
                        duration: isDragging ? Duration.zero : const Duration(milliseconds: 360),
                        curve: Curves.easeOutCubic,
                        left: pillLeft,
                        top: 6,
                        bottom: 6,
                        width: pillW,
                        child: AnimatedScale(
                          scale: isDragging ? 1.07 : 1.0,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutBack,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(26),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  gold.withValues(alpha: 0.42),
                                  emerald.withValues(alpha: 0.46),
                                ],
                              ),
                              border: Border.all(
                                color: gold.withValues(alpha: 0.72),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: gold.withValues(alpha: 0.18),
                                  blurRadius: 14,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: List.generate(count, (idx) {
                          final item = widget.items[idx];
                          final selected = idx == widget.currentIndex;
                          return Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(26),
                              onTap: () {
                                if (idx != widget.currentIndex) {
                                  Snd.play('click');
                                  widget.onChanged(idx);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 240),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AnimatedScale(
                                      scale: selected ? 1.12 : 1.0,
                                      duration: const Duration(milliseconds: 240),
                                      curve: Curves.easeOutCubic,
                                      child: Icon(
                                        selected ? item.$2 : item.$1,
                                        size: 22,
                                        color: selected ? cream : cream.withValues(alpha: 0.72),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      item.$3,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                        color: selected ? gold : cream.withValues(alpha: 0.72),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
