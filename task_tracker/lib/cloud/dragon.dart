import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

enum DragonAction { greet, pet, wake, celebrate }

/// Texture-space joints, calibrated separately for the four dragon portraits.
const _joints = [
  [Offset(.32, .39), Offset(.65, .47), Offset(.83, .50), Offset(.35, .40)],
  [Offset(.26, .36), Offset(.72, .40), Offset(.88, .55), Offset(.33, .37)],
  [Offset(.30, .33), Offset(.76, .31), Offset(.91, .57), Offset(.33, .35)],
  [Offset(.29, .35), Offset(.82, .25), Offset(.91, .59), Offset(.31, .37)],
];

class DragonSprite extends StatefulWidget {
  final int stage;
  final Animation<double> idle, action;
  final DragonAction motion;
  final bool resting;
  final Animation<double> gaze, stroke;
  const DragonSprite(
      {super.key,
      required this.stage,
      required this.idle,
      required this.action,
      required this.motion,
      required this.resting,
      required this.gaze,
      required this.stroke});
  @override
  State<DragonSprite> createState() => _DragonSpriteState();
}

class _DragonSpriteState extends State<DragonSprite> {
  ImageStream? stream;
  ImageInfo? info;
  _Skin? skin;
  late final listener = ImageStreamListener((value, _) {
    if (!mounted) {
      value.dispose();
      return;
    }
    final old = info;
    setState(() {
      info = value;
      skin = _Skin(value.image, widget.stage);
    });
    old?.dispose();
  });
  void resolve() {
    final next = AssetImage('assets/cloud/dragon${widget.stage}.png')
        .resolve(createLocalImageConfiguration(context));
    if (stream?.key == next.key) return;
    stream?.removeListener(listener);
    stream = next..addListener(listener);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    resolve();
  }

  @override
  void didUpdateWidget(DragonSprite old) {
    super.didUpdateWidget(old);
    if (widget.stage != old.stage) resolve();
  }

  @override
  void dispose() {
    stream?.removeListener(listener);
    info?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
      child: CustomPaint(
          painter: skin == null ? null : _DragonPainter(skin!, widget)));
}

class _Skin {
  static const across = 36;
  final List<Offset> grid = [], uv = [];
  final List<int> triangles = [];
  final List<List<double>> weights = [];
  final Paint paint;
  _Skin(ui.Image image, int stage)
      : paint = Paint()
          ..filterQuality = FilterQuality.medium
          ..shader = ui.ImageShader(
              image,
              TileMode.clamp,
              TileMode.clamp,
              Float64List.fromList(
                  [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1])) {
    final joints = _joints[stage];
    for (var y = 0; y <= across; y++) {
      for (var x = 0; x <= across; x++) {
        final p = Offset(x / across, y / across);
        grid.add(p);
        uv.add(Offset(p.dx * image.width, p.dy * image.height));
        weights.add([
          for (var j = 0; j < joints.length; j++)
            math.exp(-(p - joints[j]).distanceSquared /
                [0.038, 0.030, 0.017, 0.0020][j])
        ]);
        if (x < across && y < across) {
          final i = y * (across + 1) + x, below = i + across + 1;
          triangles.addAll([i, below, i + 1, i + 1, below, below + 1]);
        }
      }
    }
  }
}

class _DragonPainter extends CustomPainter {
  final _Skin skin;
  final DragonSprite sprite;
  _DragonPainter(this.skin, this.sprite)
      : super(
            repaint: Listenable.merge(
                [sprite.idle, sprite.action, sprite.gaze, sprite.stroke]));
  @override
  void paint(Canvas canvas, Size size) {
    final phase = sprite.idle.value * math.pi * 2;
    final breath = math.sin(phase);
    final reaction = math.sin(sprite.action.value * math.pi);
    final flap = math.sin(sprite.action.value * math.pi * 4) * reaction;
    final eye = _joints[sprite.stage][3];
    final pet = math.max(sprite.stroke.value,
        sprite.motion == DragonAction.pet ? reaction : 0.0);
    final waking = sprite.motion == DragonAction.wake
        ? math.sin(sprite.action.value * math.pi)
        : 0.0;
    final look = sprite.gaze.value;
    final blink = math.max(
        pet,
        sprite.resting
            ? .80
            : (1 - (sprite.idle.value - .72).abs() * 40).clamp(0.0, 1.0));
    final wing = (sprite.resting ? .002 : .010) * breath +
        (sprite.motion == DragonAction.celebrate ? .11 : .045) * flap;
    final side = size.shortestSide,
        left = (size.width - side) / 2,
        top = (size.height - side) / 2;
    final points = <Offset>[];
    for (var i = 0; i < skin.grid.length; i++) {
      final p = skin.grid[i], w = skin.weights[i];
      final x = p.dx +
          w[0] * (look * .045 + w[3] * look * .025 - pet * .022) +
          w[1] * wing * .4 +
          w[2] * (.012 * math.sin(phase + .8) + .028 * flap);
      final y = p.dy +
          w[0] *
              (.008 * breath +
                  .054 * pet -
                  .024 * reaction -
                  .05 * waking +
                  (sprite.resting ? .07 : 0)) -
          w[1] * (wing + .075 * waking - (sprite.resting ? .06 : 0)) +
          w[2] * .012 * breath -
          (p.dy - eye.dy) * w[3] * blink * 1.35;
      points.add(Offset(left + x * side, top + y * side));
    }
    final mesh = ui.Vertices(ui.VertexMode.triangles, points,
        textureCoordinates: skin.uv, indices: skin.triangles);
    canvas.drawVertices(mesh, BlendMode.srcOver, skin.paint);
    mesh.dispose();
  }

  @override
  bool shouldRepaint(_DragonPainter old) =>
      old.skin != skin || old.sprite != sprite;
}
