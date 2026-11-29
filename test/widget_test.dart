// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:omu/data/dinner_calendar_repository.dart';
import 'package:omu/main.dart';

void main() {
  testWidgets('AuthGate shows sign-in when auth emits a signed-out user', (
    tester,
  ) async {
    final authStateChanges = StreamController<User?>.broadcast();
    addTearDown(authStateChanges.close);

    await tester.pumpWidget(
      MaterialApp(
        home: AuthGate(
          authStateChanges: authStateChanges.stream,
          signedOutBuilder: (_) => const Text('Sign in screen'),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    authStateChanges.add(null);
    await tester.pump();

    expect(find.text('Sign in screen'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  test('DinnerDetails maps to a Firestore dinner document', () {
    const dinner = DinnerDetails(
      cookUserId: 'user-alex',
      cookName: 'Alex',
      dinnerName: 'Pasta',
    );

    final document = dinner.toDocument();
    final restored = DinnerDetails.fromDocument(
      document,
      cookName: dinner.cookName,
    );

    expect(document, {'cookUserId': 'user-alex', 'dinnerName': 'Pasta'});
    expect(restored.cookUserId, dinner.cookUserId);
    expect(restored.cookName, dinner.cookName);
    expect(restored.dinnerName, dinner.dinnerName);
  });

  test('Dinner document IDs use a zero-padded local calendar date', () {
    expect(dinnerDateDocumentId(DateTime(2026, 9, 5, 18)), '2026-09-05');
  });

  test('DinnerDetails rejects invalid Firestore document values', () {
    expect(
      () => DinnerDetails.fromDocument({
        'cookUserId': 12,
        'dinnerName': null,
      }, cookName: 'Alex'),
      throwsFormatException,
    );
    expect(
      () => DinnerDetails.fromDocument({
        'cookUserId': 'user-alex',
        'dinnerName': 12,
      }, cookName: 'Alex'),
      throwsFormatException,
    );
  });

  testWidgets('Saved dinners appear in month and list views', (tester) async {
    final repository = _FakeDinnerCalendarRepository();
    await tester.pumpWidget(
      MaterialApp(home: DinnerCalendarPage(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('today-month-cell')));
    await tester.pumpAndSettle();
    expect(find.text('Alex'), findsOneWidget);

    await _saveDinnerName(tester, 'Pasta');
    expect(repository.dinners, hasLength(1));
    expect(repository.dinners.values.single.cookUserId, 'user-alex');
    expect(find.text('Pasta'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('today-month-cell')));
    await tester.pumpAndSettle();
    await _saveDinnerName(tester, 'Soup');
    expect(repository.dinners, hasLength(1));
    expect(repository.dinners.values.single.dinnerName, 'Soup');
    expect(find.text('Soup'), findsOneWidget);

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(find.text('Soup'), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
  });

  testWidgets('Clearing a saved dinner deletes it after confirmation', (
    tester,
  ) async {
    final repository = _FakeDinnerCalendarRepository();
    final today = DateUtils.dateOnly(DateTime.now());
    repository.dinners[today] = const DinnerDetails(
      cookUserId: 'user-alex',
      cookName: 'Alex',
      dinnerName: 'Pasta',
    );
    await tester.pumpWidget(
      MaterialApp(home: DinnerCalendarPage(repository: repository)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('today-month-cell')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear dinner'));
    await tester.pumpAndSettle();
    expect(find.text('Clear dinner?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repository.dinners[today], isNotNull);

    await tester.tap(find.text('Clear dinner'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete dinner'));
    await tester.pumpAndSettle();
    expect(repository.dinners, isEmpty);
    expect(find.text('Pasta'), findsNothing);
  });

  testWidgets('Month and year selectors jump in both calendar views', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(repository: _FakeDinnerCalendarRepository()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2027').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('March'),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('March').last);
    await tester.pumpAndSettle();
    expect(find.text('March'), findsOneWidget);
    expect(find.text('2027'), findsOneWidget);

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<int>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('2026').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<int>).first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('November'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('November').last);
    await tester.pumpAndSettle();
    expect(find.text('November'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
  });

  testWidgets('Switching calendar views resets to the current month', (
    tester,
  ) async {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(repository: _FakeDinnerCalendarRepository()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [currentMonth.month, currentMonth.year],
    );

    await _selectMonth(tester, currentMonth.month == 12 ? 11 : 1);
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .first
          .value,
      isNot(currentMonth.month),
    );

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [currentMonth.month, currentMonth.year],
    );

    await _selectMonth(tester, currentMonth.month == 12 ? 11 : 1);
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [currentMonth.month, currentMonth.year],
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(repository: _FakeDinnerCalendarRepository()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [currentMonth.month, currentMonth.year],
    );

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    final todayRow = find.byKey(const ValueKey('today-list-row'));
    expect(todayRow, findsOneWidget);
    expect(tester.getTopLeft(todayRow).dy, lessThan(250));
  });

  testWidgets('Highlights today in month and list views', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(repository: _FakeDinnerCalendarRepository()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('today-month-cell')), findsOneWidget);

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();

    final todayRow = find.byKey(const ValueKey('today-list-row'));
    expect(todayRow, findsOneWidget);
    expect(tester.getTopLeft(todayRow).dy, lessThan(250));
  });

  testWidgets('Swiping the month grid changes calendar months', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final nextMonth = DateTime(now.year, now.month + 1);
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(repository: _FakeDinnerCalendarRepository()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(GridView), const Offset(-180, 0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [nextMonth.month, nextMonth.year],
    );

    await tester.drag(find.byType(GridView), const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [now.month, now.year],
    );
  });

  testWidgets('Jump to today returns to the current date in both views', (
    tester,
  ) async {
    final now = DateTime.now();
    final currentMonth = DateTime(now.year, now.month);
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(repository: _FakeDinnerCalendarRepository()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jump to today'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [currentMonth.month, currentMonth.year],
    );

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('today-list-row')), findsNothing);

    await tester.tap(find.text('Jump to today'));
    await tester.pumpAndSettle();
    final todayRow = find.byKey(const ValueKey('today-list-row'));
    expect(todayRow, findsOneWidget);
    expect(tester.getTopLeft(todayRow).dy, lessThan(250));
    expect(
      tester
          .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
          .map((dropdown) => dropdown.value),
      [currentMonth.month, currentMonth.year],
    );
  });

  testWidgets('Log out invokes the sign-out action', (tester) async {
    var signOutCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(
          repository: _FakeDinnerCalendarRepository(),
          signOut: () async {
            signOutCalled = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(signOutCalled, isTrue);
  });

  testWidgets('Log out failures are shown on the calendar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DinnerCalendarPage(
          repository: _FakeDinnerCalendarRepository(),
          signOut: () async => throw StateError('offline'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Could not log out:'), findsOneWidget);
  });
}

Future<void> _selectMonth(WidgetTester tester, int month) async {
  final currentMonth = tester
      .widgetList<DropdownButton<int>>(find.byType(DropdownButton<int>))
      .first
      .value!;
  await tester.tap(find.byType(DropdownButton<int>).first);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text(_monthNames[month - 1]),
    month > currentMonth ? 200 : -200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.tap(find.text(_monthNames[month - 1]).last);
  await tester.pumpAndSettle();
}

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

Future<void> _saveDinnerName(WidgetTester tester, String name) async {
  await tester.tap(find.byType(OutlinedButton).first);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), name);
  await tester.tap(find.text('Set name'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save dinner'));
  await tester.pumpAndSettle();
}

class _FakeDinnerCalendarRepository implements DinnerCalendarRepository {
  static const _alex = CalendarUser(userId: 'user-alex', displayName: 'Alex');
  static const _sam = CalendarUser(userId: 'user-sam', displayName: 'Sam');

  final Map<DateTime, DinnerDetails> dinners = {};

  @override
  Future<CalendarSnapshot> load() async {
    return CalendarSnapshot(
      currentUser: _alex,
      users: const [_alex, _sam],
      dinners: Map.of(dinners),
    );
  }

  @override
  Future<void> save(DateTime date, DinnerDetails dinner) async {
    dinners[DateTime(date.year, date.month, date.day)] = dinner;
  }

  @override
  Future<void> delete(DateTime date) async {
    dinners.remove(DateTime(date.year, date.month, date.day));
  }
}
