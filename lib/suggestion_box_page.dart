import 'package:flutter/material.dart';

import 'data/suggestion_repository.dart';

class SuggestionBoxPage extends StatefulWidget {
  const SuggestionBoxPage({super.key, this.repository});

  final SuggestionRepository? repository;

  @override
  State<SuggestionBoxPage> createState() => _SuggestionBoxPageState();
}

class _SuggestionBoxPageState extends State<SuggestionBoxPage> {
  late final SuggestionRepository _repository =
      widget.repository ?? FirebaseSuggestionRepository();
  late final Stream<List<Suggestion>> _suggestions = _repository
      .watchSuggestions();

  Future<void> _makeSuggestion() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MakeSuggestionPage(repository: _repository),
      ),
    );
  }

  Future<void> _confirmDelete(Suggestion suggestion) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete suggestion?'),
        content: Text('Are you sure you want to delete "${suggestion.text}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete suggestion'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _repository.deleteSuggestion(suggestion.id);
    } catch (exception) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not delete the suggestion: $exception'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Suggestion Box')),
      body: StreamBuilder<List<Suggestion>>(
        stream: _suggestions,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load suggestions: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final suggestions = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              FilledButton.icon(
                onPressed: _makeSuggestion,
                icon: const Icon(Icons.add),
                label: const Text('Make a suggestion'),
              ),
              const SizedBox(height: 16),
              if (suggestions.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No suggestions yet. Add the first one!',
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ...suggestions.map(
                  (suggestion) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: const Icon(Icons.circle, size: 9),
                    title: Text(suggestion.text),
                    onTap: () => _confirmDelete(suggestion),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class MakeSuggestionPage extends StatefulWidget {
  const MakeSuggestionPage({super.key, required this.repository});

  final SuggestionRepository repository;

  @override
  State<MakeSuggestionPage> createState() => _MakeSuggestionPageState();
}

class _MakeSuggestionPageState extends State<MakeSuggestionPage> {
  final _formKey = GlobalKey<FormState>();
  final _suggestionController = TextEditingController();
  bool _isSaving = false;
  String? _error;

  @override
  void dispose() {
    _suggestionController.dispose();
    super.dispose();
  }

  Future<void> _saveSuggestion() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      await widget.repository.addSuggestion(_suggestionController.text);
      if (mounted) Navigator.pop(context);
    } catch (exception) {
      if (mounted) {
        setState(() {
          _error = 'Could not save the suggestion: $exception';
        });
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Make a suggestion')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _suggestionController,
                autofocus: true,
                maxLines: 5,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Your suggestion',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a suggestion';
                  }
                  return null;
                },
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 8),
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _isSaving ? null : _saveSuggestion,
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(_isSaving ? 'Saving…' : 'Save suggestion'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
