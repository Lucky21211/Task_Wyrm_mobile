import 'dart:convert';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'store.dart';
import 'dragon.dart';

const ink = Color(0xfff3f7ff),
    muted = Color(0xffb5c8e1),
    blue = Color(0xff54eff4),
    gold = Color(0xffffca65),
    frost = Color(0xff071528),
    line = Color(0xff435c79),
    panelColor = Color(0xe51b304c);
const mountain = 'assets/cloud/summit.jpg';
const stageNames = [
  'Драконёнок',
  'Юный дракон',
  'Крылатый дракон',
  'Небесный дракон'
];
const levels = [1, 5, 12, 25];
ThemeData cloudTheme() {
  final scheme =
      ColorScheme.fromSeed(seedColor: blue, brightness: Brightness.dark)
          .copyWith(
              primary: blue,
              onPrimary: frost,
              secondary: blue,
              surface: const Color(0xff13243b),
              onSurface: ink,
              primaryContainer: const Color(0xff214e62),
              onPrimaryContainer: ink,
              secondaryContainer: const Color(0xff25485d),
              onSecondaryContainer: ink,
              outline: line);
  return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xe50a192d),
          foregroundColor: ink,
          scrolledUnderElevation: 0),
      inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xad293b56),
          labelStyle: const TextStyle(color: muted),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: line))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(44, 48),
              textStyle:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              shape: const StadiumBorder())),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: blue, linearTrackColor: Color(0xff364e6c)),
      chipTheme: ChipThemeData(
          backgroundColor: const Color(0xff1c304b),
          selectedColor: const Color(0xff185363),
          side: const BorderSide(color: line),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      textTheme: const TextTheme(
          headlineLarge: TextStyle(
              fontSize: 36,
              height: 1.08,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.2,
              color: ink),
          titleLarge: TextStyle(
              fontSize: 23, fontWeight: FontWeight.w700, color: ink)));
}

final reducePetMotion = ValueNotifier(false);

class NightSky extends StatelessWidget {
  final Widget child;
  const NightSky(this.child, {super.key});
  @override
  Widget build(BuildContext context) => ColoredBox(
      color: frost,
      child: Stack(fit: StackFit.expand, children: [
        Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
                widthFactor: 1,
                heightFactor: .60,
                child: Image.asset(mountain,
                    fit: BoxFit.cover,
                    alignment: Alignment.bottomCenter,
                    excludeFromSemantics: true))),
        const DecoratedBox(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [
              0,
              .40,
              .68,
              1
            ],
                    colors: [
              Color(0xff041126),
              frost,
              Color(0xef071528),
              Color(0x9d061326)
            ]))),
        child
      ]));
}

class Brand extends StatelessWidget {
  const Brand({super.key});
  @override
  Widget build(BuildContext context) =>
      const Row(mainAxisSize: MainAxisSize.min, children: [
        DecoratedBox(
            decoration: BoxDecoration(
                color: blue,
                borderRadius: BorderRadius.all(Radius.circular(12))),
            child: Padding(
                padding: EdgeInsets.all(7),
                child:
                    Icon(Icons.cloud_rounded, color: Colors.white, size: 23))),
        SizedBox(width: 9),
        Text('Questify',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
                color: ink))
      ]);
}

class Surface extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final bool blur;
  final double radius;
  const Surface(this.child,
      {super.key,
      this.padding = const EdgeInsets.all(18),
      this.color = panelColor,
      this.blur = false,
      this.radius = 22});
  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final body = Container(
        padding: padding,
        decoration: BoxDecoration(
            borderRadius: shape,
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: const [
                  0,
                  .22,
                  .8,
                  1
                ],
                colors: [
                  Color.lerp(color, Colors.white, .15)!,
                  color,
                  Color.lerp(color, frost, .42)!,
                  Color.lerp(color, blue, .10)!
                ]),
            border: Border.all(color: const Color(0x777a99b8))),
        child: child);
    if (!blur) return body;
    return ClipRRect(
        borderRadius: shape,
        child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: body));
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? action;
  const SectionTitle(this.title, {super.key, this.action});
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        if (action != null) action!
      ]);
}

class Habitat extends StatefulWidget {
  final int level, event, bonus;
  final bool resting, cave, side;
  final double height;
  final String? name;
  final String light;
  final DragonAction motion;
  final VoidCallback? onTap, onPet;
  const Habitat(
      {super.key,
      this.level = 1,
      this.event = 0,
      this.bonus = 0,
      this.resting = false,
      this.cave = false,
      this.side = false,
      this.height = 220,
      this.name,
      this.light = 'dawn',
      this.motion = DragonAction.celebrate,
      this.onTap,
      this.onPet});
  @override
  State<Habitat> createState() => _HabitatState();
}

class _HabitatState extends State<Habitat> with TickerProviderStateMixin {
  late final idle = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4600));
  late final action = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1250));
  bool reduced = false, evolved = false;
  late final gaze =
      AnimationController(vsync: this, lowerBound: -1, upperBound: 1, value: 0);
  late final stroke = AnimationController(vsync: this);
  void track(double x, double width) {
    final target = (2 * x / width - 1).clamp(-1.0, 1.0);
    if (reduced) {
      gaze.value = target;
    } else {
      gaze.animateTo(target,
          duration: Duration(milliseconds: 150 + stageFor(widget.level) * 70),
          curve: Curves.easeOut);
    }
  }

  void releaseStroke() {
    stroke.animateBack(0,
        duration: Duration(milliseconds: reduced ? 0 : 480),
        curve: Curves.easeOut);
  }

  DragonAction motion = DragonAction.greet;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      idle.stop();
      action.stop();
    } else if (!idle.isAnimating) {
      idle.repeat();
    }
  }

  void react(DragonAction next, {bool evolution = false}) {
    motion = next;
    evolved = evolution;
    action.duration = Duration(
        milliseconds: (next == DragonAction.wake ? 1800 : 1100) +
            stageFor(widget.level) * 180);
    if (!reduced) action.forward(from: 0);
  }

  @override
  void didUpdateWidget(Habitat old) {
    super.didUpdateWidget(old);
    if (stageFor(old.level) != stageFor(widget.level) &&
        widget.level > old.level) {
      react(DragonAction.celebrate, evolution: true);
    } else if (old.event != widget.event) {
      react(widget.motion);
    }
  }

  @override
  void dispose() {
    gaze.dispose();
    stroke.dispose();
    idle.dispose();
    action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = stageFor(widget.level);
    final extent = widget.height *
        (widget.cave ? .90 : 1.04) *
        (1 + .025 * stage + .004 * (widget.level - levels[stage]).clamp(0, 12));
    final tint = switch (widget.light) {
      'ember' => const Color(0x6bdf6536),
      'crystal' => const Color(0x725962c6),
      _ => Colors.transparent
    };
    return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: LayoutBuilder(
                builder: (context, box) => Semantics(
                    button: widget.onTap != null,
                    label: widget.cave
                        ? 'Пещера, ${widget.name}. Позвать дракона'
                        : widget.name ?? 'Дракон',
                    child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) {
                          track(d.localPosition.dx, box.maxWidth);
                        },
                        onTap: widget.onTap == null
                            ? null
                            : () {
                                setState(() => react(DragonAction.greet));
                                widget.onTap!();
                              },
                        onHorizontalDragUpdate: widget.onPet == null
                            ? null
                            : (d) => track(d.localPosition.dx, box.maxWidth),
                        onHorizontalDragEnd: widget.onPet == null
                            ? null
                            : (_) => releaseStroke(),
                        onHorizontalDragCancel:
                            widget.onPet == null ? null : releaseStroke,
                        onHorizontalDragStart: widget.onPet == null
                            ? null
                            : (_) {
                                setState(() => react(DragonAction.pet));
                                stroke.animateTo(1,
                                    duration: Duration(
                                        milliseconds: reduced ? 0 : 260));
                                widget.onPet!();
                              },
                        child: Stack(fit: StackFit.expand, children: [
                          Image.asset(
                              widget.cave ? 'assets/cloud/cave.jpg' : mountain,
                              fit: BoxFit.cover),
                          if (widget.cave)
                            AnimatedContainer(
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 480),
                                decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                        colors: [
                                      tint,
                                      Colors.transparent,
                                      tint
                                    ]))),
                          Positioned(
                              left: widget.side ? box.maxWidth * .38 : 0,
                              right: 0,
                              bottom: extent * .07,
                              child: Center(
                                  child: AnimatedBuilder(
                                      animation: action,
                                      builder: (_, __) {
                                        final jump = motion ==
                                                DragonAction.celebrate
                                            ? math.sin(math.pi * action.value)
                                            : 0;
                                        return Container(
                                            width: extent * (.48 - .12 * jump),
                                            height: extent * .045,
                                            decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(100),
                                                boxShadow: [
                                                  BoxShadow(
                                                      color: Colors.black
                                                          .withValues(
                                                              alpha: .38 -
                                                                  .18 * jump),
                                                      blurRadius: 6)
                                                ]));
                                      }))),
                          AnimatedPositioned(
                              duration:
                                  Duration(milliseconds: reduced ? 0 : 700),
                              curve: Curves.easeInOut,
                              left: widget.side ? box.maxWidth * .38 : 0,
                              right: widget.cave && widget.resting
                                  ? box.maxWidth * .35
                                  : 0,
                              bottom: -extent * .085,
                              height: extent,
                              child: AnimatedBuilder(
                                  animation: action,
                                  builder: (_, child) {
                                    final jump = widget.bonus >= 70 || evolved;
                                    final t = action.value;
                                    final lift = t < .18
                                        ? 5 * math.sin(t / .18 * math.pi)
                                        : -math.sin((t - .18) / .82 * math.pi) *
                                            (jump ? 34 : 3);
                                    return Transform.translate(
                                        offset: Offset(
                                            0,
                                            motion == DragonAction.celebrate
                                                ? lift
                                                : 0),
                                        child: child);
                                  },
                                  child: ColorFiltered(
                                      colorFilter: ColorFilter.mode(
                                          widget.cave
                                              ? tint.withValues(
                                                  alpha: tint.a * .38)
                                              : Colors.transparent,
                                          BlendMode.srcATop),
                                      child: AnimatedSwitcher(
                                          duration: Duration(
                                              milliseconds: reduced ? 0 : 450),
                                          child: stage == 0 && widget.resting
                                              ? AnimatedBuilder(
                                                  animation: idle,
                                                  child: Image.asset(
                                                      'assets/cloud/hatchling-asleep.png',
                                                      fit: BoxFit.contain,
                                                      height: extent,
                                                      width: extent),
                                                  builder: (_, child) =>
                                                      Transform.scale(
                                                          scaleY: 1 +
                                                              .013 *
                                                                  math.sin(
                                                                      idle.value * math.pi * 2),
                                                          alignment: Alignment.bottomCenter,
                                                          child: child))
                                              : SizedBox.expand(key: ValueKey(stage), child: DragonSprite(stage: stage, idle: idle, action: action, motion: motion, gaze: gaze, stroke: stroke, resting: widget.resting)))))),
                          if (widget.name != null)
                            Positioned(
                                top: 12,
                                left: 12,
                                child: DecoratedBox(
                                    decoration: BoxDecoration(
                                        color: const Color(0xe81d3048),
                                        borderRadius:
                                            BorderRadius.circular(16)),
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 6),
                                        child: Text(
                                            '${widget.name} · Ур. ${widget.level}',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight:
                                                    FontWeight.w600))))),
                          if (widget.resting)
                            const Align(
                                alignment: Alignment(.4, -.1),
                                child: Text('z z',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontStyle: FontStyle.italic,
                                        shadows: [
                                          Shadow(
                                              color: Colors.black,
                                              blurRadius: 5)
                                        ]))),
                          if (motion == DragonAction.celebrate &&
                              (widget.bonus > 0 || evolved))
                            IgnorePointer(
                                child: AnimatedBuilder(
                                    animation: action,
                                    builder: (_, child) => Opacity(
                                        opacity: math
                                            .sin(action.value * math.pi)
                                            .clamp(0, 1),
                                        child: Align(
                                            alignment: Alignment(
                                                .53, -action.value * .55),
                                            child: child)),
                                    child: Chip(
                                        label: Text(evolved
                                            ? stageNames[stage]
                                            : '+${widget.bonus} XP')))),
                        ]))))));
  }
}

class SceneHeading extends StatelessWidget {
  final String title, detail, asset;
  final Widget? action;
  const SceneHeading(this.title, this.detail,
      {super.key, this.asset = mountain, this.action});
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(children: [
        Positioned.fill(child: Image.asset(asset, fit: BoxFit.cover)),
        const Positioned.fill(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xe5142e44), Color(0x35253e53)])))),
        Padding(
            padding: const EdgeInsets.all(22),
            child: Row(children: [
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 29,
                            height: 1.12,
                            fontWeight: FontWeight.w700)),
                    if (detail.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(detail, style: const TextStyle(color: Colors.white))
                    ]
                  ])),
              if (action != null) ...[const SizedBox(width: 12), action!]
            ]))
      ]));
}

Widget avatar(Json p, {double radius = 26}) {
  final value = (p['avatar'] ?? 'cloud') as String;
  if (value.startsWith('data:image/')) {
    try {
      return CircleAvatar(
          radius: radius,
          backgroundImage: MemoryImage(base64Decode(value.split(',').last)));
    } catch (_) {}
  }
  if (value == 'dragon')
    return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xff243c59),
        child: Image.asset('assets/cloud/dragon0.png'));
  return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xff243c59),
      child: Icon(
          {
                'cloud': Icons.cloud,
                'star': Icons.auto_awesome,
                'moon': Icons.nightlight_round
              }[value] ??
              Icons.person,
          color: blue,
          size: radius * 1.05));
}

Future<T?> panel<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: const Color(0xff13233b),
        constraints: const BoxConstraints(maxWidth: 640),
        builder: (c) => Padding(
            padding: EdgeInsets.fromLTRB(
                20, 0, 20, MediaQuery.viewInsetsOf(c).bottom + 18),
            child: SingleChildScrollView(child: child)));
void toast(BuildContext context, String text, {SnackBarAction? action}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action));
}
