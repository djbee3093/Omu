import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'data/dinner_calendar_repository.dart';
import 'data/suggestion_repository.dart';
import 'suggestion_box_page.dart';

const _riceCream = Color(0xFFFFF8E8);
const _riceSurface = Color(0xFFFFFCF5);
const _riceSurfaceVariant = Color(0xFFF3E7CE);
const _riceOutline = Color(0xFFDCCBA7);
const _eggYolk = Color(0xFFFFD84D);
const _eggYolkInk = Color(0xFF8B5C00);
const _ketchup = Color(0xFFC53A2F);
const _omuInk = Color(0xFF35291C);
const _mutedInk = Color(0xFF6E5B42);

DateTime _currentMonth() {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
const firebaseMessagingSenderId = String.fromEnvironment(
  'FIREBASE_MESSAGING_SENDER_ID',
);
const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

bool get firebaseConfigured =>
    firebaseApiKey.isNotEmpty &&
    firebaseAppId.isNotEmpty &&
    firebaseMessagingSenderId.isNotEmpty &&
    firebaseProjectId.isNotEmpty;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (firebaseConfigured) {
    await Firebase.initializeApp(
      options: FirebaseOptions(
        apiKey: firebaseApiKey,
        appId: firebaseAppId,
        messagingSenderId: firebaseMessagingSenderId,
        projectId: firebaseProjectId,
        authDomain: '$firebaseProjectId.firebaseapp.com',
      ),
    );
  }
  runApp(MyApp(firebaseConfigured: firebaseConfigured));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.firebaseConfigured});

  final bool firebaseConfigured;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Omu',
      theme: ThemeData(
        colorScheme:
            ColorScheme.fromSeed(
              seedColor: _eggYolk,
              brightness: Brightness.light,
            ).copyWith(
              primary: _eggYolkInk,
              onPrimary: Colors.white,
              primaryContainer: _eggYolk,
              onPrimaryContainer: _omuInk,
              secondary: _ketchup,
              onSecondary: Colors.white,
              secondaryContainer: const Color(0xFFFFE7B5),
              onSecondaryContainer: _omuInk,
              surface: _riceSurface,
              surfaceContainerHighest: _riceSurfaceVariant,
              outlineVariant: _riceOutline,
              onSurface: _omuInk,
              onSurfaceVariant: _mutedInk,
              error: _ketchup,
              onError: Colors.white,
            ),
        scaffoldBackgroundColor: _riceCream,
        appBarTheme: const AppBarTheme(
          backgroundColor: _riceCream,
          foregroundColor: _omuInk,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _riceSurface,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            borderSide: BorderSide(color: _ketchup, width: 2),
          ),
          floatingLabelStyle: const TextStyle(color: _ketchup),
        ),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: _ketchup,
          selectionColor: _ketchup.withValues(alpha: 0.22),
          selectionHandleColor: _ketchup,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _eggYolk,
            foregroundColor: _omuInk,
          ),
        ),
        useMaterial3: true,
      ),
      home: firebaseConfigured
          ? const AuthGate()
          : const AuthScreen(firebaseConfigured: false),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, this.authStateChanges, this.signedOutBuilder});

  final Stream<User?>? authStateChanges;
  final WidgetBuilder? signedOutBuilder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: authStateChanges ?? FirebaseAuth.instance.authStateChanges(),
      initialData: authStateChanges == null
          ? FirebaseAuth.instance.currentUser
          : null,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _FirebaseAccessScreen(
            message: 'Could not check your sign-in status: ${snapshot.error}',
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }

        final user = snapshot.data;
        if (user == null) {
          return signedOutBuilder?.call(context) ?? const AuthScreen();
        }

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('members')
              .doc(user.uid)
              .snapshots(),
          builder: (context, memberSnapshot) {
            if (memberSnapshot.hasError) {
              return _FirebaseAccessScreen(
                user: user,
                message: 'Could not check Omu access: ${memberSnapshot.error}',
              );
            }
            if (!memberSnapshot.hasData) return const _LoadingScreen();
            if (!memberSnapshot.data!.exists) {
              return _FirebaseAccessScreen(
                user: user,
                message: 'Your account is waiting for approval. Ask the Omu owner to add your account.',
                showUserId: true,
              );
            }
            return const DinnerCalendarPage();
          },
        );
      },
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    this.firebaseConfigured = true,
    this.sendPasswordResetEmail,
  });

  final bool firebaseConfigured;
  final Future<void> Function(String email)? sendPasswordResetEmail;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _isBusy = false;
  String? _message;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (!email.contains('@') || !email.contains('.')) {
      return 'Enter a valid email address';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!widget.firebaseConfigured || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isBusy = true;
      _message = null;
      _error = null;
    });
    try {
      final auth = FirebaseAuth.instance;
      if (_isSignUp) {
        await auth.createUserWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } on FirebaseAuthException catch (exception) {
      if (mounted) {
        setState(() => _error = exception.message ?? exception.code);
      }
    } catch (exception) {
      if (mounted) setState(() => _error = 'Could not connect: $exception');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _sendPasswordReset() async {
    if (!widget.firebaseConfigured || _isBusy) return;

    final email = _emailController.text.trim();
    final emailError = _validateEmail(email);
    if (emailError != null) {
      setState(() {
        _error = emailError;
        _message = null;
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _message = null;
      _error = null;
    });
    try {
      final sendPasswordResetEmail =
          widget.sendPasswordResetEmail ??
          FirebaseAuth.instance.sendPasswordResetEmail;
      await sendPasswordResetEmail(email);
      if (mounted) {
        setState(
          () => _message = 'If an account exists for this email, a password reset link has been sent.',
        );
      }
    } on FirebaseAuthException catch (exception) {
      if (mounted) {
        setState(() {
          if (exception.code == 'user-not-found') {
            _message = 'If an account exists for this email, a password reset link has been sent.';
          } else {
            _error = exception.message ?? exception.code;
          }
        });
      }
    } catch (exception) {
      if (mounted) {
        setState(
          () => _error = 'Could not send a password reset email: $exception',
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 150,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Image.asset(
                        'assets/branding/omurice_logo.png',
                        fit: BoxFit.contain,
                        semanticLabel: 'Omu omurice logo',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Omu',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _isSignUp
                          ? 'Create your Omu account'
                          : 'Sign in to your group',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 28),
                    if (!widget.firebaseConfigured) ...[
                      const _ConfigurationNotice(),
                      const SizedBox(height: 20),
                    ],
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Sign in')),
                        ButtonSegment(value: true, label: Text('Sign up')),
                      ],
                      selected: {_isSignUp},
                      onSelectionChanged: widget.firebaseConfigured
                          ? (selection) => setState(() {
                              _isSignUp = selection.first;
                              _error = null;
                              _message = null;
                            })
                          : null,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _emailController,
                      enabled: widget.firebaseConfigured && !_isBusy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passwordController,
                      enabled: widget.firebaseConfigured && !_isBusy,
                      obscureText: true,
                      autofillHints: _isSignUp
                          ? const [AutofillHints.newPassword]
                          : const [AutofillHints.password],
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if ((value ?? '').length < 6) {
                          return 'Password must be at least 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (!_isSignUp)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: widget.firebaseConfigured && !_isBusy
                              ? _sendPasswordReset
                              : null,
                          child: const Text('Forgot your password?'),
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: TextStyle(color: colors.error)),
                    ],
                    if (_message != null) ...[
                      const SizedBox(height: 16),
                      Text(_message!, style: TextStyle(color: colors.primary)),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: widget.firebaseConfigured && !_isBusy
                          ? _submit
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: _isBusy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(_isSignUp ? 'Create account' : 'Sign in'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ConfigurationNotice extends StatelessWidget {
  const _ConfigurationNotice();

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'Add the Firebase web app values FIREBASE_API_KEY, FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID, and FIREBASE_PROJECT_ID to enable Omu.',
        ),
      ),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _FirebaseAccessScreen extends StatelessWidget {
  const _FirebaseAccessScreen({
    required this.message,
    this.user,
    this.showUserId = false,
  });

  final String message;
  final User? user;
  final bool showUserId;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 130,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Image.asset(
                      'assets/branding/omurice_logo.png',
                      fit: BoxFit.contain,
                      semanticLabel: 'Omu omurice logo',
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(message, textAlign: TextAlign.center),
                  if (showUserId && user != null) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Share this user ID with the Omu owner so they can approve your account:',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      user!.uid,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.primary),
                    ),
                  ],
                  if (user != null) ...[
                    const SizedBox(height: 24),
                    OutlinedButton(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      child: const Text('Sign out'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DinnerCalendarPage extends StatefulWidget {
  const DinnerCalendarPage({
    super.key,
    this.repository,
    this.suggestionRepository,
    this.signOut,
  });

  final DinnerCalendarRepository? repository;
  final SuggestionRepository? suggestionRepository;
  final Future<void> Function()? signOut;

  @override
  State<DinnerCalendarPage> createState() => _DinnerCalendarPageState();
}

class _DinnerCalendarPageState extends State<DinnerCalendarPage> {
  static const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static const gridCrossAxisSpacing = 3.0;
  static const gridMainAxisSpacing = 3.0;
  static const gridChildAspectRatio = 0.60;
  static final _currentYear = DateTime.now().year;
  static final listStartDate = DateTime(
    _currentYear < 2026 ? _currentYear : 2026,
  );
  static final listEndDate = DateTime(
    _currentYear >= 2028 ? _currentYear + 1 : 2028,
  );
  static const listItemExtent = 82.0;

  DateTime displayedMonth = _currentMonth();
  DateTime listVisibleDate = _today();
  bool isListView = false;
  bool isLoading = true;
  bool isSaving = false;
  bool isSigningOut = false;
  bool _needsCurrentDayPosition = true;
  double _monthSwipeDistance = 0;
  String? loadError;
  late final DinnerCalendarRepository repository;
  late final ValueNotifier<DateTime> listHeaderMonth = ValueNotifier(
    displayedMonth,
  );
  late final ScrollController monthController = ScrollController();
  late final ScrollController listController = ScrollController()
    ..addListener(_updateListMonth);
  CalendarUser? currentUser;
  List<CalendarUser> users = const [];
  Map<DateTime, DinnerDetails> dinners = {};

  @override
  void initState() {
    super.initState();
    repository = widget.repository ?? FirebaseDinnerCalendarRepository();
    _loadDinners();
  }

  Future<void> _loadDinners() async {
    try {
      final snapshot = await repository.load();
      if (!mounted) return;
      setState(() {
        currentUser = snapshot.currentUser;
        users = snapshot.users;
        dinners = snapshot.dinners;
        loadError = null;
      });
    } catch (exception) {
      if (mounted) {
        setState(
          () => loadError = 'Could not load the shared calendar: $exception',
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _signOut() async {
    if (isSigningOut) return;
    setState(() {
      isSigningOut = true;
      loadError = null;
    });
    try {
      await (widget.signOut ?? FirebaseAuth.instance.signOut)();
    } catch (exception) {
      if (mounted) {
        setState(() => loadError = 'Could not log out: $exception');
      }
    } finally {
      if (mounted) setState(() => isSigningOut = false);
    }
  }

  DateTime _dateKey(DateTime date) => DateTime(date.year, date.month, date.day);

  bool _isToday(DateTime date) =>
      DateUtils.dateOnly(date) == DateUtils.dateOnly(DateTime.now());

  Future<void> _editDinner(DateTime date, DinnerDetails? dinner) async {
    final user = currentUser;
    if (user == null || isLoading || isSaving) return;
    final result = await Navigator.push<_DinnerEditResult>(
      context,
      MaterialPageRoute(
        builder: (context) => SetDinnerScreen(
          users: users,
          currentUserId: user.userId,
          initialCookUserId: dinner?.cookUserId,
          initialDinnerName: dinner?.dinnerName,
        ),
      ),
    );
    if (result == null) return;

    setState(() {
      isSaving = true;
      loadError = null;
    });
    try {
      if (result is _SaveDinnerResult) {
        await repository.save(date, result.dinner);
        if (mounted) {
          setState(() => dinners[_dateKey(date)] = result.dinner);
        }
      } else if (result is _ClearDinnerResult) {
        await repository.delete(date);
        if (mounted) setState(() => dinners.remove(_dateKey(date)));
      } else {
        throw StateError('Unknown dinner edit result.');
      }
    } catch (exception) {
      if (mounted) {
        final action = result is _ClearDinnerResult ? 'clear' : 'save';
        setState(() => loadError = 'Could not $action the dinner: $exception');
      }
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  int get leadingBlankDays =>
      DateTime(displayedMonth.year, displayedMonth.month, 1).weekday % 7;

  int get daysInMonth =>
      DateTime(displayedMonth.year, displayedMonth.month + 1, 0).day;

  String get monthTitle => _monthTitle(displayedMonth);

  String _monthTitle(DateTime month) =>
      '${_monthName(month.month)} ${month.year}';

  String _monthName(int month) => const [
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
  ][month - 1];

  int get listDayCount => listEndDate.difference(listStartDate).inDays;
  int get listYearCount =>
      listEndDate.subtract(const Duration(days: 1)).year -
      listStartDate.year +
      1;

  void _updateListMonth() {
    final dayOffset = ((listController.offset + 0.5) / listItemExtent).floor();
    final visibleDate = DateTime.utc(
      listStartDate.year,
      listStartDate.month,
      listStartDate.day,
    ).add(Duration(days: dayOffset));
    if (visibleDate.month != listVisibleDate.month ||
        visibleDate.year != listVisibleDate.year) {
      listVisibleDate = visibleDate;
      displayedMonth = DateTime(visibleDate.year, visibleDate.month);
      listHeaderMonth.value = displayedMonth;
    }
  }

  void _showMonthView() {
    final currentMonth = _currentMonth();
    setState(() {
      isListView = false;
      displayedMonth = currentMonth;
      listVisibleDate = _today();
      listHeaderMonth.value = currentMonth;
      _needsCurrentDayPosition = true;
    });
  }

  void _showListView() {
    final currentMonth = _monthWithinListRange(_currentMonth());
    final today = _today();
    setState(() {
      isListView = true;
      displayedMonth = currentMonth;
      listVisibleDate = today;
      listHeaderMonth.value = currentMonth;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!listController.hasClients) return;
      final offset = _listOffsetFor(listVisibleDate);
      listController.jumpTo(
        offset.clamp(0.0, listController.position.maxScrollExtent),
      );
    });
  }

  void _jumpToToday() {
    if (isListView) {
      _showListView();
    } else {
      _showMonthView();
    }
  }

  double _listOffsetFor(DateTime date) {
    final start = DateTime.utc(
      listStartDate.year,
      listStartDate.month,
      listStartDate.day,
    );
    final target = DateTime.utc(date.year, date.month, date.day);
    return target.difference(start).inDays * listItemExtent;
  }

  void _positionCurrentDayInMonth(double gridWidth) {
    if (!_needsCurrentDayPosition) return;
    _needsCurrentDayPosition = false;

    final today = _today();
    if (displayedMonth.year != today.year ||
        displayedMonth.month != today.month) {
      return;
    }

    final dayIndex = leadingBlankDays + today.day - 1;
    final weekIndex = dayIndex ~/ 7;
    final cellWidth = (gridWidth - gridCrossAxisSpacing * 6) / 7;
    final rowExtent = cellWidth / gridChildAspectRatio + gridMainAxisSpacing;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !monthController.hasClients) return;
      final offset = weekIndex * rowExtent;
      monthController.jumpTo(
        offset.clamp(0.0, monthController.position.maxScrollExtent),
      );
    });
  }

  void _resetMonthScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !monthController.hasClients) return;
      monthController.jumpTo(0);
    });
  }

  void _changeDisplayedMonth(int monthDelta) {
    setState(() {
      displayedMonth = DateTime(
        displayedMonth.year,
        displayedMonth.month + monthDelta,
      );
    });
    _resetMonthScroll();
  }

  DateTime _monthWithinListRange(DateTime month) {
    final firstMonth = DateTime(listStartDate.year, listStartDate.month);
    final lastDate = listEndDate.subtract(const Duration(days: 1));
    final lastMonth = DateTime(lastDate.year, lastDate.month);
    if (month.isBefore(firstMonth)) return firstMonth;
    if (month.isAfter(lastMonth)) return lastMonth;
    return DateTime(month.year, month.month);
  }

  void _selectHeaderMonth(int month) {
    final currentMonth = isListView ? listHeaderMonth.value : displayedMonth;
    _selectHeaderDate(DateTime(currentMonth.year, month));
  }

  void _selectHeaderYear(int year) {
    final currentMonth = isListView ? listHeaderMonth.value : displayedMonth;
    _selectHeaderDate(DateTime(year, currentMonth.month));
  }

  void _selectHeaderDate(DateTime date) {
    final selectedMonth = isListView ? _monthWithinListRange(date) : date;
    setState(() {
      displayedMonth = DateTime(selectedMonth.year, selectedMonth.month);
      listVisibleDate = displayedMonth;
      listHeaderMonth.value = displayedMonth;
    });
    if (!isListView) {
      _resetMonthScroll();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!listController.hasClients) return;
      final offset = _listOffsetFor(listVisibleDate);
      listController.jumpTo(
        offset.clamp(0.0, listController.position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    monthController.dispose();
    listController.dispose();
    listHeaderMonth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
            tooltip: 'Open menu',
          ),
        ),
        title: Container(
          width: 64,
          height: 40,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Image.asset(
            'assets/branding/omurice_logo.png',
            fit: BoxFit.contain,
            semanticLabel: 'Omu omurice logo',
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: isLoading ? null : _jumpToToday,
            icon: const Icon(Icons.today),
            label: const Text('Jump to today'),
          ),
        ],
      ),
      drawer: Drawer(
        width: MediaQuery.sizeOf(context).width * 0.78,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'View',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 20),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(context);
                    _showMonthView();
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Month'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(context);
                    _showListView();
                  },
                  icon: const Icon(Icons.view_week),
                  label: const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('List'),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Boxes',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 20),
                FilledButton.tonalIcon(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Recipe Box is coming soon.'),
                      ),
                    );
                  },
                  icon: const Icon(Icons.menu_book_outlined),
                  label: const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Recipe Box'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SuggestionBoxPage(
                          repository: widget.suggestionRepository,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.lightbulb_outline),
                  label: const Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Suggestion Box'),
                  ),
                ),
                const Spacer(),
                FilledButton.tonalIcon(
                  onPressed: isSigningOut
                      ? null
                      : () {
                          Navigator.pop(context);
                          _signOut();
                        },
                  icon: isSigningOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.logout),
                  label: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(isSigningOut ? 'Logging out…' : 'Log out'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: isListView
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.spaceBetween,
                children: [
                  if (!isListView)
                    IconButton(
                      onPressed: () => _changeDisplayedMonth(-1),
                      icon: const Icon(Icons.chevron_left),
                      tooltip: 'Previous month',
                    ),
                  ValueListenableBuilder<DateTime>(
                    valueListenable: listHeaderMonth,
                    builder: (context, headerMonth, child) {
                      final selectedMonth = isListView
                          ? headerMonth.month
                          : displayedMonth.month;
                      final selectedYear = isListView
                          ? headerMonth.year
                          : displayedMonth.year;
                      final years = isListView
                          ? List<int>.generate(
                              listYearCount,
                              (index) => listStartDate.year + index,
                            )
                          : List<int>.generate(
                              101,
                              (index) => selectedYear - 50 + index,
                            );
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DropdownButton<int>(
                            value: selectedMonth,
                            underline: const SizedBox.shrink(),
                            menuMaxHeight: 320,
                            isDense: true,
                            items: List.generate(
                              12,
                              (index) => DropdownMenuItem(
                                value: index + 1,
                                child: Text(
                                  _monthName(index + 1),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            onChanged: (month) {
                              if (month != null) _selectHeaderMonth(month);
                            },
                          ),
                          const SizedBox(width: 4),
                          DropdownButton<int>(
                            value: selectedYear,
                            underline: const SizedBox.shrink(),
                            menuMaxHeight: 320,
                            isDense: true,
                            items: years
                                .map(
                                  (year) => DropdownMenuItem(
                                    value: year,
                                    child: Text(
                                      '$year',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (year) {
                              if (year != null) _selectHeaderYear(year);
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  if (!isListView)
                    IconButton(
                      onPressed: () => _changeDisplayedMonth(1),
                      icon: const Icon(Icons.chevron_right),
                      tooltip: 'Next month',
                    ),
                ],
              ),
              if (!isListView) ...[
                const SizedBox(height: 8),
                Row(
                  children: weekdays
                      .map(
                        (day) => Expanded(
                          child: Center(
                            child: Text(
                              day,
                              style: TextStyle(
                                color: colors.onSurfaceVariant,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
              ],
              if (loadError != null)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    loadError!,
                    style: TextStyle(color: colors.error),
                  ),
                ),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : isListView
                    ? _buildDayList(context)
                    : GestureDetector(
                        onHorizontalDragStart: (_) {
                          _monthSwipeDistance = 0;
                        },
                        onHorizontalDragUpdate: (details) {
                          _monthSwipeDistance += details.delta.dx;
                        },
                        onHorizontalDragEnd: (_) {
                          final swipeDistance = _monthSwipeDistance;
                          _monthSwipeDistance = 0;
                          if (swipeDistance.abs() < 60) return;
                          _changeDisplayedMonth(swipeDistance < 0 ? 1 : -1);
                        },
                        onHorizontalDragCancel: () {
                          _monthSwipeDistance = 0;
                        },
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            _positionCurrentDayInMonth(constraints.maxWidth);
                            final cellWidth =
                                (constraints.maxWidth -
                                    gridCrossAxisSpacing * 6) /
                                7;
                            final detailFontSize = (cellWidth * 0.13)
                                .clamp(11.0, 15.0)
                                .toDouble();
                            final detailMaxLines = cellWidth >= 80 ? 2 : 1;
                            return GridView.builder(
                              controller: monthController,
                              itemCount:
                                  ((leadingBlankDays + daysInMonth + 6) ~/ 7) *
                                  7,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 7,
                                    crossAxisSpacing: gridCrossAxisSpacing,
                                    mainAxisSpacing: gridMainAxisSpacing,
                                    childAspectRatio: gridChildAspectRatio,
                                  ),
                              itemBuilder: (context, index) {
                                final day = index < leadingBlankDays
                                    ? null
                                    : index - leadingBlankDays + 1;
                                final validDay =
                                    day != null && day <= daysInMonth;
                                final date = DateTime(
                                  displayedMonth.year,
                                  displayedMonth.month,
                                  day ?? 1,
                                );
                                final isToday = validDay && _isToday(date);
                                final dinner = validDay
                                    ? dinners[_dateKey(date)]
                                    : null;
                                final cook = dinner?.cookName;
                                return InkWell(
                                  onTap: !validDay || isSaving
                                      ? null
                                      : () => _editDinner(date, dinner),
                                  borderRadius: BorderRadius.circular(8),
                                  child: DecoratedBox(
                                    key: isToday
                                        ? const ValueKey('today-month-cell')
                                        : null,
                                    decoration: BoxDecoration(
                                      color: !validDay
                                          ? colors.surface
                                          : isToday
                                          ? colors.primaryContainer.withValues(
                                              alpha: 0.65,
                                            )
                                          : colors.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(8),
                                      border: validDay
                                          ? Border.all(
                                              color: isToday
                                                  ? colors.primary
                                                  : colors.outlineVariant,
                                              width: isToday ? 2 : 1,
                                            )
                                          : null,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(5),
                                      child: !validDay
                                          ? const SizedBox.shrink()
                                          : Stack(
                                              children: [
                                                Align(
                                                  alignment: Alignment.topLeft,
                                                  child: Text(
                                                    '$day',
                                                    style: TextStyle(
                                                      color: colors.onSurface,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                Align(
                                                  alignment:
                                                      Alignment.bottomLeft,
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        cook ?? 'No cook yet',
                                                        maxLines:
                                                            detailMaxLines,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: TextStyle(
                                                          color: cook == null
                                                              ? colors
                                                                    .onSurfaceVariant
                                                              : colors.primary,
                                                          fontSize:
                                                              detailFontSize,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      if (dinner?.dinnerName !=
                                                          null)
                                                        Text(
                                                          dinner!.dinnerName!,
                                                          maxLines:
                                                              detailMaxLines,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: TextStyle(
                                                            color: colors
                                                                .onSurfaceVariant,
                                                            fontSize:
                                                                detailFontSize,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on _DinnerCalendarPageState {
  Widget _buildDayList(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListView.builder(
      controller: listController,
      itemCount: _DinnerCalendarPageState.listEndDate
          .difference(_DinnerCalendarPageState.listStartDate)
          .inDays,
      itemExtent: _DinnerCalendarPageState.listItemExtent,
      itemBuilder: (context, index) {
        final date = _DinnerCalendarPageState.listStartDate.add(
          Duration(days: index),
        );
        final isToday = _isToday(date);
        final dinner = dinners[_dateKey(date)];
        final cook = dinner?.cookName;
        return InkWell(
          onTap: isSaving ? null : () => _editDinner(date, dinner),
          child: Container(
            key: isToday ? const ValueKey('today-list-row') : null,
            margin: const EdgeInsets.only(bottom: 3),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isToday
                  ? colors.primaryContainer.withValues(alpha: 0.65)
                  : colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isToday ? colors.primary : colors.outlineVariant,
                width: isToday ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: Text(
                    '${date.day} ${_shortMonth(date.month)}',
                    style: TextStyle(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        cook ?? 'No cook yet',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: cook == null
                              ? colors.onSurfaceVariant
                              : colors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (dinner?.dinnerName != null)
                        Text(
                          dinner!.dinnerName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        );
      },
    );
  }

  String _shortMonth(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];
}

sealed class _DinnerEditResult {}

final class _SaveDinnerResult extends _DinnerEditResult {
  _SaveDinnerResult(this.dinner);

  final DinnerDetails dinner;
}

final class _ClearDinnerResult extends _DinnerEditResult {
  _ClearDinnerResult();
}

class SetDinnerScreen extends StatefulWidget {
  const SetDinnerScreen({
    super.key,
    required this.users,
    required this.currentUserId,
    this.initialCookUserId,
    this.initialDinnerName,
  });

  final List<CalendarUser> users;
  final String currentUserId;
  final String? initialCookUserId;
  final String? initialDinnerName;

  @override
  State<SetDinnerScreen> createState() => _SetDinnerScreenState();
}

class _SetDinnerScreenState extends State<SetDinnerScreen> {
  late String selectedCookUserId =
      widget.initialCookUserId ?? widget.currentUserId;
  late String? dinnerName = widget.initialDinnerName;
  late final TextEditingController _dinnerNameController;

  @override
  void initState() {
    super.initState();
    _dinnerNameController = TextEditingController(text: dinnerName);
  }

  @override
  void dispose() {
    _dinnerNameController.dispose();
    super.dispose();
  }

  Future<void> _setDinnerName() async {
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set dinner name'),
        content: TextField(
          controller: _dinnerNameController,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Dinner name'),
          onSubmitted: (value) => Navigator.pop(context, value.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, _dinnerNameController.text.trim()),
            child: const Text('Set name'),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      setState(() {
        dinnerName = result;
      });
    } else {
      _dinnerNameController.text = dinnerName ?? '';
    }
  }

  Future<void> _confirmClearDinner() async {
    final shouldClear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear dinner?'),
        content: const Text(
          'This removes the cook and dinner name for this date.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete dinner'),
          ),
        ],
      ),
    );
    if (shouldClear == true && mounted) {
      Navigator.pop(context, _ClearDinnerResult());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Set dinner')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: selectedCookUserId,
              decoration: const InputDecoration(labelText: 'Add person'),
              items: widget.users
                  .map(
                    (user) => DropdownMenuItem(
                      value: user.userId,
                      child: Text(user.displayName),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => selectedCookUserId = value);
                }
              },
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: _setDinnerName,
              child: Text(dinnerName ?? 'Set dinner name'),
            ),
            const Spacer(),
            if (widget.initialCookUserId != null) ...[
              OutlinedButton.icon(
                onPressed: _confirmClearDinner,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Clear dinner'),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: () {
                final cook = widget.users.firstWhere(
                  (user) => user.userId == selectedCookUserId,
                );
                Navigator.pop(
                  context,
                  _SaveDinnerResult(
                    DinnerDetails(
                      cookUserId: cook.userId,
                      cookName: cook.displayName,
                      dinnerName: dinnerName,
                    ),
                  ),
                );
              },
              child: const Text('Save dinner'),
            ),
          ],
        ),
      ),
    );
  }
}
