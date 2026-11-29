import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

  factory DinnerDetails.fromDocument(
    Map<String, dynamic> row, {
    required String cookName,
  }) {
    final cookUserId = row['cookUserId'];
    final dinnerName = row['dinnerName'];
    if (cookUserId is! String || cookUserId.isEmpty) {
      throw const FormatException('A dinner document has no cook user ID.');
    }
    if (dinnerName != null && dinnerName is! String) {
      throw const FormatException('A dinner name must be a string or null.');
    }
    return DinnerDetails(
      cookUserId: cookUserId,
      cookName: cookName,
      dinnerName: dinnerName as String?,
    );
  }

  Map<String, dynamic> toDocument() {
    return {'cookUserId': cookUserId, 'dinnerName': dinnerName};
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

  Future<void> delete(DateTime date);
}

class FirebaseDinnerCalendarRepository implements DinnerCalendarRepository {
  FirebaseDinnerCalendarRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Future<CalendarSnapshot> load() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to view the dinner calendar.');
    }

    final memberSnapshot = await _firestore.collection('members').get();
    final users =
        memberSnapshot.docs
            .map((document) {
              final displayName = document.data()['displayName'];
              if (displayName is! String || displayName.trim().isEmpty) {
                throw StateError(
                  'Member ${document.id} has no valid display name.',
                );
              }
              return CalendarUser(
                userId: document.id,
                displayName: displayName,
              );
            })
            .toList(growable: false)
          ..sort(
            (first, second) => first.displayName.compareTo(second.displayName),
          );
    final userNames = {
      for (final calendarUser in users)
        calendarUser.userId: calendarUser.displayName,
    };
    final currentUser = users.firstWhere(
      (calendarUser) => calendarUser.userId == user.uid,
      orElse: () => throw StateError(
        'Your user profile could not be loaded. Please refresh.',
      ),
    );

    final dinnerSnapshot = await _firestore.collection('dinners').get();
    final dinners = <DateTime, DinnerDetails>{};
    for (final document in dinnerSnapshot.docs) {
      final cookUserId = document.data()['cookUserId'];
      if (cookUserId is! String || cookUserId.isEmpty) {
        throw FormatException(
          'Dinner document ${document.id} has no cook user ID.',
        );
      }
      final cookName = userNames[cookUserId];
      if (cookName == null) {
        throw StateError('A dinner entry refers to an unknown user.');
      }
      final date = DateTime.parse(document.id);
      if (dinnerDateDocumentId(date) != document.id) {
        throw FormatException(
          'Dinner document ${document.id} has an invalid date ID.',
        );
      }
      dinners[DateTime(date.year, date.month, date.day)] =
          DinnerDetails.fromDocument(document.data(), cookName: cookName);
    }

    return CalendarSnapshot(
      currentUser: currentUser,
      users: users,
      dinners: dinners,
    );
  }

  @override
  Future<void> save(DateTime date, DinnerDetails dinner) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to save a dinner.');
    }

    await _firestore
        .collection('dinners')
        .doc(dinnerDateDocumentId(date))
        .set(dinner.toDocument(), SetOptions(merge: true));
  }

  @override
  Future<void> delete(DateTime date) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Sign in to clear a dinner.');
    }

    await _firestore
        .collection('dinners')
        .doc(dinnerDateDocumentId(date))
        .delete();
  }
}

String dinnerDateDocumentId(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}
