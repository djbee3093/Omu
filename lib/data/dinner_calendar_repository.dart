import 'package:supabase_flutter/supabase_flutter.dart';

class CalendarUser {
  const CalendarUser({required this.userId, required this.displayName});

  final String userId;
  final String displayName;
}

class DinnerDetails {
  const DinnerDetails({
    required this.cookUserId,
    required this.cookName,
    required this.dinnerName,
  });

  final String cookUserId;
  final String cookName;
  final String? dinnerName;

  factory DinnerDetails.fromRow(
    Map<String, dynamic> row, {
    required String cookName,
  }) {
    return DinnerDetails(
      cookUserId: row['cook_user_id'] as String,
      cookName: cookName,
      dinnerName: row['dinner_name'] as String?,
    );
  }

  Map<String, dynamic> toRow({required DateTime date}) {
    return {
      'dinner_date': _dateString(date),
      'cook_user_id': cookUserId,
      'dinner_name': dinnerName,
    };
  }
}

class CalendarSnapshot {
  const CalendarSnapshot({
    required this.currentUser,
    required this.users,
    required this.dinners,
  });

  final CalendarUser currentUser;
  final List<CalendarUser> users;
  final Map<DateTime, DinnerDetails> dinners;
}

abstract interface class DinnerCalendarRepository {
  Future<CalendarSnapshot> load();

  Future<void> save(DateTime date, DinnerDetails dinner);
}

class SupabaseDinnerCalendarRepository implements DinnerCalendarRepository {
  SupabaseDinnerCalendarRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<CalendarSnapshot> load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to view the dinner calendar.');
    }

    final profileRows = await _client
        .from('profiles')
        .select('id,display_name')
        .order('display_name');
    final users = profileRows
        .map(
          (row) => CalendarUser(
            userId: row['id'] as String,
            displayName: row['display_name'] as String,
          ),
        )
        .toList(growable: false);
    final userNames = {
      for (final calendarUser in users)
        calendarUser.userId: calendarUser.displayName,
    };
    final currentUser = users.firstWhere(
      (calendarUser) => calendarUser.userId == user.id,
      orElse: () => throw StateError(
        'Your user profile could not be loaded. Please refresh.',
      ),
    );

    final rows = await _client
        .from('dinner_entries')
        .select('dinner_date,cook_user_id,dinner_name')
        .order('dinner_date');
    final dinners = <DateTime, DinnerDetails>{};
    for (final row in rows) {
      final cookUserId = row['cook_user_id'] as String;
      final cookName = userNames[cookUserId];
      if (cookName == null) {
        throw StateError('A dinner entry refers to an unknown user.');
      }
      final date = DateTime.parse(row['dinner_date'] as String);
      dinners[DateTime(date.year, date.month, date.day)] =
          DinnerDetails.fromRow(row, cookName: cookName);
    }

    return CalendarSnapshot(
      currentUser: currentUser,
      users: users,
      dinners: dinners,
    );
  }

  @override
  Future<void> save(DateTime date, DinnerDetails dinner) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to save a dinner.');
    }

    await _client
        .from('dinner_entries')
        .upsert(dinner.toRow(date: date), onConflict: 'dinner_date');
  }
}

String _dateString(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
