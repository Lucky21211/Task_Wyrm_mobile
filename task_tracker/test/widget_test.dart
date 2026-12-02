import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_tracker/cloud/account.dart';
import 'package:task_tracker/cloud/design.dart';
import 'package:task_tracker/cloud/store.dart';

void main() {
  testWidgets('Sign-in validates empty fields and switches to registration',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: cloudTheme(),
      home: CloudAccount(onSignedIn: () => fail('Unexpected sign-in')),
    ));
    final signIn = find.widgetWithText(FilledButton, 'Войти');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pump();
    expect(find.text('Заполните поля формы'), findsOneWidget);
    final register = find.widgetWithText(TextButton, 'Регистрация');
    await tester.ensureVisible(register);
    await tester.tap(register);
    await tester.pump();
    expect(find.text('Создать аккаунт'), findsOneWidget);
    expect(find.text('Имя'), findsOneWidget);
    expect(find.text('Заполните поля формы'), findsNothing);
  });

  test('Pending rewards, AI assessments and old tasks retain distinct values',
      () {
    expect(reward({'priority': 'high'}), 70);
    expect(
        reward({'assessment': 'pending', 'reward_xp': 0, 'priority': 'high'}),
        0);
    final row = {
      'assessment': 'ready',
      'reward_xp': 40,
      'difficulty': 2,
      'priority': 'low'
    };
    expect(reward(row), 40);
    expect(assessmentLabel(row), contains('Средне'));
  });

  testWidgets('The cave responds to tap and stroke with reduced motion enabled',
      (tester) async {
    var taps = 0, strokes = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: Habitat(
                    cave: true,
                    onTap: () => taps++,
                    onPet: () => strokes++)))));
    await tester.tap(find.byType(Habitat));
    await tester.drag(find.byType(Habitat), const Offset(100, 0));
    await tester.pump();
    expect(taps, 1);
    expect(strokes, 1);
  });

  test('Dragon evolves at the levels shown in the habitat', () {
    for (var index = 0; index < levels.length; index++) {
      expect(stageFor(levels[index]), index);
      if (index > 0) expect(stageFor(levels[index] - 1), index - 1);
    }
  });
}

