import 'package:cloud_firestore/cloud_firestore.dart';

class Suggestion {
  const Suggestion({required this.id, required this.text});

  final String id;
  final String text;

  factory Suggestion.fromDocument(String id, Map<String, dynamic> document) {
    final text = document['text'];
    if (text is! String || text.trim().isEmpty) {
      throw FormatException('Suggestion $id has no valid text.');
    }
    return Suggestion(id: id, text: text);
  }
}

abstract interface class SuggestionRepository {
  Stream<List<Suggestion>> watchSuggestions();

  Future<void> addSuggestion(String text);

  Future<void> deleteSuggestion(String id);
}

class FirebaseSuggestionRepository implements SuggestionRepository {
  FirebaseSuggestionRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _suggestions =>
      _firestore.collection('suggestions');

  @override
  Stream<List<Suggestion>> watchSuggestions() {
    return _suggestions
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (document) =>
                    Suggestion.fromDocument(document.id, document.data()),
              )
              .toList(growable: false),
        );
  }

  @override
  Future<void> addSuggestion(String text) async {
    final trimmedText = text.trim();
    if (trimmedText.isEmpty || trimmedText.length > 500) {
      throw ArgumentError.value(
        text,
        'text',
        'Suggestions must contain 1 to 500 characters.',
      );
    }
    await _suggestions.add({
      'text': trimmedText,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteSuggestion(String id) async {
    await _suggestions.doc(id).delete();
  }
}
