import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tool_screens.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class AppSettings extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.system;
  Locale locale = const Locale('en');

  Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final theme = preferences.getString('theme_mode');
    final language = preferences.getString('language');
    themeMode = switch (theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    locale = Locale(language == 'bn' ? 'bn' : 'en');
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode value) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('theme_mode', value.name);
    themeMode = value;
    notifyListeners();
  }

  Future<void> setLanguage(String value) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('language', value);
    locale = Locale(value);
    notifyListeners();
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppSettings _settings = AppSettings();

  @override
  void initState() {
    super.initState();
    unawaited(_settings.load());
  }

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _settings,
      builder: (context, _) => MaterialApp(
        title: 'Doinondin',
        debugShowCheckedModeBanner: false,
        themeMode: _settings.themeMode,
        locale: _settings.locale,
        supportedLocales: const [Locale('en'), Locale('bn')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: _buildTheme(Brightness.light),
        darkTheme: _buildTheme(Brightness.dark),
        home: DoinondinSplashScreen(settings: _settings),
      ),
    );
  }

  ThemeData _buildTheme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF087F70),
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      appBarTheme: AppBarTheme(
        backgroundColor: brightness == Brightness.light
            ? const Color(0xFFF6F8F8)
            : const Color(0xFF101918),
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: colors.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),
      scaffoldBackgroundColor: brightness == Brightness.light
          ? const Color(0xFFF6F8F8)
          : const Color(0xFF101918),
      cardTheme: CardThemeData(
        elevation: 0,
        color: brightness == Brightness.light
            ? Colors.white
            : const Color(0xFF192321),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light
            ? const Color(0xFFF1F5F4)
            : const Color(0xFF202C2A),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _DoinondinLogo extends StatelessWidget {
  const _DoinondinLogo({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF16A889), Color(0xFF08766D), Color(0xFF102D3A)],
        ),
        borderRadius: BorderRadius.circular(size * .3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF08766D).withValues(alpha: .24),
            blurRadius: size * .28,
            offset: Offset(0, size * .1),
          ),
        ],
      ),
      child: CustomPaint(painter: _ToolkitLogoPainter()),
    );
  }
}

class _ToolkitLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 100, size.height / 100);
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final toolbox = Path()
      ..moveTo(24, 42)
      ..lineTo(76, 42)
      ..quadraticBezierTo(82, 42, 82, 48)
      ..lineTo(82, 70)
      ..quadraticBezierTo(82, 77, 76, 77)
      ..lineTo(24, 77)
      ..quadraticBezierTo(18, 77, 18, 70)
      ..lineTo(18, 48)
      ..quadraticBezierTo(18, 42, 24, 42)
      ..close();
    canvas.drawPath(toolbox, stroke);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(37, 24, 63, 48),
        const Radius.circular(7),
      ),
      stroke,
    );
    canvas.drawLine(const Offset(20, 57), const Offset(80, 57), stroke);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(44, 53, 56, 62),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );
    canvas
      ..restore()
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * .1,
            size.height * .1,
            size.width * .8,
            size.height * .8,
          ),
          Radius.circular(size.width * .23),
        ),
        Paint()
          ..color = Colors.white.withValues(alpha: .12)
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * .018,
      );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PremiumBadge extends StatelessWidget {
  const _PremiumBadge({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 14,
        vertical: compact ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: theme.brightness == Brightness.light
            ? const Color(0xFFE3F3EF)
            : const Color(0xFF1E3935),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: .18),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_rounded,
            size: compact ? 12 : 14,
            color: theme.colorScheme.primary,
          ),
          SizedBox(width: compact ? 4 : 6),
          Text(
            'PREMIUM',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class DoinondinSplashScreen extends StatefulWidget {
  const DoinondinSplashScreen({required this.settings, super.key});

  final AppSettings settings;

  @override
  State<DoinondinSplashScreen> createState() => _DoinondinSplashScreenState();
}

class _DoinondinSplashScreenState extends State<DoinondinSplashScreen>
    with SingleTickerProviderStateMixin {
  late final Timer _navigationTimer;
  late final AnimationController _entrance;
  late final Animation<double> _fadeIn;
  late final Animation<double> _scaleIn;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
    _fadeIn = CurvedAnimation(parent: _entrance, curve: Curves.easeOut);
    _scaleIn = Tween<double>(
      begin: .88,
      end: 1,
    ).animate(CurvedAnimation(parent: _entrance, curve: Curves.easeOutCubic));
    _navigationTimer = Timer(const Duration(milliseconds: 700), _openHome);
  }

  void _openHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(
        builder: (_) => DoinondinHomePage(settings: widget.settings),
      ),
    );
  }

  @override
  void dispose() {
    _navigationTimer.cancel();
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: theme.brightness == Brightness.light
                ? [const Color(0xFFEAF4F1), const Color(0xFFF8FAF9)]
                : [const Color(0xFF142C2B), const Color(0xFF101918)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: FadeTransition(
                opacity: _fadeIn,
                child: ScaleTransition(
                  scale: _scaleIn,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _DoinondinLogo(size: 104),
                      const SizedBox(height: 24),
                      Text(
                        'Doinondin',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Your Everyday Smart Toolkit',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const _PremiumBadge(),
                      const SizedBox(height: 36),
                      Text(
                        'Developer by: Lifat-Sumaiya',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          letterSpacing: .2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ToolSpec {
  const ToolSpec({
    required this.id,
    required this.name,
    required this.bengaliName,
    required this.category,
    required this.bengaliCategory,
    required this.icon,
    required this.description,
  });

  final String id;
  final String name;
  final String bengaliName;
  final String category;
  final String bengaliCategory;
  final IconData icon;
  final String description;
}

const toolCatalog = <ToolSpec>[
  ToolSpec(
    id: 'calculator',
    name: 'Basic Calculator',
    bengaliName: 'সাধারণ ক্যালকুলেটর',
    category: 'Calculation',
    bengaliCategory: 'হিসাব',
    icon: Icons.calculate_outlined,
    description: 'Everyday arithmetic and percentages',
  ),
  ToolSpec(
    id: 'percentage',
    name: 'Percentage Calculator',
    bengaliName: 'শতকরা ক্যালকুলেটর',
    category: 'Calculation',
    bengaliCategory: 'হিসাব',
    icon: Icons.percent_rounded,
    description: 'Percentages, changes and differences',
  ),
  ToolSpec(
    id: 'age',
    name: 'Age Calculator',
    bengaliName: 'বয়স ক্যালকুলেটর',
    category: 'Calculation',
    bengaliCategory: 'হিসাব',
    icon: Icons.cake_outlined,
    description: 'Exact age and birthday countdown',
  ),
  ToolSpec(
    id: 'converter',
    name: 'Unit Converter',
    bengaliName: 'একক রূপান্তর',
    category: 'Calculation',
    bengaliCategory: 'হিসাব',
    icon: Icons.swap_horiz_rounded,
    description: 'Convert common measurement units',
  ),
  ToolSpec(
    id: 'currency',
    name: 'Currency Converter',
    bengaliName: 'মুদ্রা রূপান্তর',
    category: 'Calculation',
    bengaliCategory: 'হিসাব',
    icon: Icons.currency_exchange_rounded,
    description: 'Live rates with offline reference rates',
  ),
  ToolSpec(
    id: 'words',
    name: 'Word Counter',
    bengaliName: 'শব্দ গণনা',
    category: 'Text & QR',
    bengaliCategory: 'লেখা ও QR',
    icon: Icons.text_fields_rounded,
    description: 'Count and copy your text',
  ),
  ToolSpec(
    id: 'case',
    name: 'Text Case Converter',
    bengaliName: 'লেখার ধরন',
    category: 'Text & QR',
    bengaliCategory: 'লেখা ও QR',
    icon: Icons.title_rounded,
    description: 'Change capitalization in one tap',
  ),
  ToolSpec(
    id: 'qr-generator',
    name: 'QR Generator',
    bengaliName: 'QR তৈরি',
    category: 'Text & QR',
    bengaliCategory: 'লেখা ও QR',
    icon: Icons.qr_code_2_rounded,
    description: 'Generate, save and share QR codes',
  ),
  ToolSpec(
    id: 'qr-scanner',
    name: 'QR Scanner',
    bengaliName: 'QR স্ক্যানার',
    category: 'Text & QR',
    bengaliCategory: 'লেখা ও QR',
    icon: Icons.qr_code_scanner_rounded,
    description: 'Scan QR codes with your camera',
  ),
  ToolSpec(
    id: 'clock',
    name: 'Digital Clock',
    bengaliName: 'ডিজিটাল ঘড়ি',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.schedule_rounded,
    description: 'Live clock with date and time formats',
  ),
  ToolSpec(
    id: 'stopwatch',
    name: 'Stopwatch',
    bengaliName: 'স্টপওয়াচ',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.timer_outlined,
    description: 'Measure elapsed time and record laps',
  ),
  ToolSpec(
    id: 'timer',
    name: 'Countdown Timer',
    bengaliName: 'কাউন্টডাউন টাইমার',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.hourglass_bottom_rounded,
    description: 'Set a timer and get an alert',
  ),
  ToolSpec(
    id: 'notes',
    name: 'Notes',
    bengaliName: 'নোট',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.sticky_note_2_outlined,
    description: 'Create and search saved notes',
  ),
  ToolSpec(
    id: 'todo',
    name: 'To-Do List',
    bengaliName: 'করণীয় তালিকা',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.checklist_rounded,
    description: 'Track pending and completed tasks',
  ),
  ToolSpec(
    id: 'reminders',
    name: 'Daily Reminders',
    bengaliName: 'দৈনিক রিমাইন্ডার',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.notifications_active_outlined,
    description: 'Schedule local notifications',
  ),
  ToolSpec(
    id: 'calendar',
    name: 'Calendar',
    bengaliName: 'ক্যালেন্ডার',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.calendar_month_outlined,
    description: 'Plan events on a monthly calendar',
  ),
  ToolSpec(
    id: 'shopping',
    name: 'Shopping List',
    bengaliName: 'বাজারের তালিকা',
    category: 'Time & Organizer',
    bengaliCategory: 'সময় ও সংগঠন',
    icon: Icons.shopping_bag_outlined,
    description: 'Track quantities, prices and purchases',
  ),
  ToolSpec(
    id: 'income',
    name: 'Income Tracker',
    bengaliName: 'আয়ের হিসাব',
    category: 'Finance & Health',
    bengaliCategory: 'অর্থ ও স্বাস্থ্য',
    icon: Icons.trending_up_rounded,
    description: 'Record and total your income',
  ),
  ToolSpec(
    id: 'expenses',
    name: 'Expense Tracker',
    bengaliName: 'খরচের হিসাব',
    category: 'Finance & Health',
    bengaliCategory: 'অর্থ ও স্বাস্থ্য',
    icon: Icons.trending_down_rounded,
    description: 'Track spending by category',
  ),
  ToolSpec(
    id: 'bmi',
    name: 'BMI Calculator',
    bengaliName: 'BMI ক্যালকুলেটর',
    category: 'Finance & Health',
    bengaliCategory: 'অর্থ ও স্বাস্থ্য',
    icon: Icons.monitor_weight_outlined,
    description: 'Calculate body mass index',
  ),
  ToolSpec(
    id: 'document-scanner',
    name: 'Document Scanner',
    bengaliName: 'ডকুমেন্ট স্ক্যানার',
    category: 'Document Tools',
    bengaliCategory: 'ডকুমেন্ট টুল',
    icon: Icons.document_scanner_outlined,
    description: 'Capture, crop, enhance and export documents',
  ),
  ToolSpec(
    id: 'pdf-tools',
    name: 'PDF Tools',
    bengaliName: 'PDF টুল',
    category: 'PDF Tools',
    bengaliCategory: 'PDF টুল',
    icon: Icons.picture_as_pdf_outlined,
    description: 'Image, merge, split, compress and edit PDFs',
  ),
  ToolSpec(
    id: 'passport-photo',
    name: 'Passport Photo Maker',
    bengaliName: 'পাসপোর্ট ফটো মেকার',
    category: 'Photo Tools',
    bengaliCategory: 'ফটো টুল',
    icon: Icons.badge_outlined,
    description: 'Create correctly sized passport photos',
  ),
  ToolSpec(
    id: 'fitness',
    name: 'Fitness Tracker',
    bengaliName: 'ফিটনেস ট্র্যাকার',
    category: 'Finance & Health',
    bengaliCategory: 'অর্থ ও স্বাস্থ্য',
    icon: Icons.fitness_center_rounded,
    description: 'Track steps, workouts and locally stored activity',
  ),
];

class DoinondinHomePage extends StatefulWidget {
  const DoinondinHomePage({required this.settings, super.key});

  final AppSettings settings;

  @override
  State<DoinondinHomePage> createState() => _DoinondinHomePageState();
}

class _DoinondinHomePageState extends State<DoinondinHomePage> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  int _selectedIndex = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.settings,
      builder: (context, _) =>
          _buildHome(context, widget.settings.locale.languageCode == 'bn'),
    );
  }

  Widget _buildHome(BuildContext context, bool bengali) {
    final theme = Theme.of(context);
    if (_selectedIndex == 2) {
      return _buildNavigationScaffold(
        context,
        bengali ? 'করণীয়' : 'Tasks',
        bengali,
        _buildTaskPage(context, bengali),
      );
    }
    if (_selectedIndex == 3) {
      return _buildNavigationScaffold(
        context,
        bengali ? 'অর্থ' : 'Finance',
        bengali,
        _buildFinancePage(context, bengali),
      );
    }
    if (_selectedIndex == 4) {
      return _buildNavigationScaffold(
        context,
        bengali ? 'সেটিংস' : 'Settings',
        bengali,
        _buildSettingsPage(context, bengali),
      );
    }
    final query = _query.trim().toLowerCase();
    final tools = toolCatalog.where((tool) {
      return query.isEmpty ||
          tool.name.toLowerCase().contains(query) ||
          tool.bengaliName.contains(_query) ||
          tool.category.toLowerCase().contains(query);
    }).toList();
    final categories = toolCatalog
        .map((tool) => bengali ? tool.bengaliCategory : tool.category)
        .toSet();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const _DoinondinLogo(size: 34),
            const SizedBox(width: 9),
            const Text(
              'Doinondin',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(width: 8),
            const _PremiumBadge(compact: true),
          ],
        ),
        actions: [
          IconButton(
            tooltip: bengali ? 'সেটিংস' : 'Settings',
            onPressed: () => _showSettings(context, bengali),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bengali ? 'স্বাগতম!' : 'Welcome to your toolkit',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      bengali
                          ? 'আপনার প্রতিদিনের স্মার্ট টুলকিট'
                          : 'Your Everyday Smart Toolkit',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF16A889), Color(0xFF08766D)],
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Row(
                        children: [
                          _DoinondinLogo(size: 52),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Doinondin Premium',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Your everyday smart toolkit',
                                  style: TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                          _PremiumBadge(compact: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: bengali
                            ? 'টুল খুঁজুন'
                            : 'Search all ${toolCatalog.length} tools',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: bengali ? 'মুছুন' : 'Clear search',
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (tools.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    bengali
                        ? 'কোনো টুল পাওয়া যায়নি'
                        : 'No tools match your search',
                  ),
                ),
              )
            else
              for (final category in categories)
                if (tools.any(
                  (tool) =>
                      (bengali ? tool.bengaliCategory : tool.category) ==
                      category,
                )) ...[
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        category,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.crossAxisExtent;
                        final columns = width >= 920
                            ? 4
                            : width >= 600
                            ? 3
                            : 2;
                        final spacing = 12.0;
                        final itemWidth =
                            (width - spacing * (columns - 1)) / columns;
                        final grouped = tools
                            .where(
                              (tool) =>
                                  (bengali
                                      ? tool.bengaliCategory
                                      : tool.category) ==
                                  category,
                            )
                            .toList();
                        return SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: spacing,
                                mainAxisSpacing: spacing,
                                mainAxisExtent: itemWidth.clamp(136.0, 184.0),
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _ToolCard(
                              tool: grouped[index],
                              bengali: bengali,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ToolScreen(
                                    tool: grouped[index],
                                    bengali: bengali,
                                  ),
                                ),
                              ),
                            ),
                            childCount: grouped.length,
                          ),
                        );
                      },
                    ),
                  ),
                ],
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: Text(
                    'Developer by: Lifat-Sumaiya',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: bengali ? 'হোম' : 'Home',
          ),
          NavigationDestination(
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: bengali ? 'টুল' : 'Tools',
          ),
          NavigationDestination(
            icon: const Icon(Icons.task_alt_outlined),
            selectedIcon: const Icon(Icons.task_alt_rounded),
            label: bengali ? 'করণীয়' : 'Tasks',
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
            label: bengali ? 'অর্থ' : 'Finance',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: bengali ? 'সেটিংস' : 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildNavigationScaffold(
    BuildContext context,
    String title,
    bool bengali,
    Widget body,
  ) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(child: body),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: bengali ? 'হোম' : 'Home',
          ),
          NavigationDestination(
            icon: const Icon(Icons.grid_view_outlined),
            selectedIcon: const Icon(Icons.grid_view_rounded),
            label: bengali ? 'টুল' : 'Tools',
          ),
          NavigationDestination(
            icon: const Icon(Icons.task_alt_outlined),
            selectedIcon: const Icon(Icons.task_alt_rounded),
            label: bengali ? 'করণীয়' : 'Tasks',
          ),
          NavigationDestination(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
            label: bengali ? 'অর্থ' : 'Finance',
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: bengali ? 'সেটিংস' : 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildTaskPage(BuildContext context, bool bengali) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: ['todo', 'calendar', 'reminders', 'shopping']
          .map((id) => toolCatalog.firstWhere((tool) => tool.id == id))
          .map(
            (tool) => Card(
              child: ListTile(
                leading: Icon(tool.icon),
                title: Text(bengali ? tool.bengaliName : tool.name),
                subtitle: Text(tool.description),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ToolScreen(tool: tool, bengali: bengali),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildFinancePage(BuildContext context, bool bengali) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: ['income', 'expenses', 'bmi']
          .map((id) => toolCatalog.firstWhere((tool) => tool.id == id))
          .map(
            (tool) => Card(
              child: ListTile(
                leading: Icon(tool.icon),
                title: Text(bengali ? tool.bengaliName : tool.name),
                subtitle: Text(tool.description),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ToolScreen(tool: tool, bengali: bengali),
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildSettingsPage(BuildContext context, bool bengali) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          bengali ? 'থিম' : 'Appearance',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<ThemeMode>(
          initialValue: widget.settings.themeMode,
          decoration: InputDecoration(labelText: bengali ? 'থিম' : 'Theme'),
          items: [
            DropdownMenuItem(
              value: ThemeMode.system,
              child: Text(bengali ? 'সিস্টেম ডিফল্ট' : 'System Default'),
            ),
            DropdownMenuItem(
              value: ThemeMode.light,
              child: Text(bengali ? 'হালকা' : 'Light'),
            ),
            DropdownMenuItem(
              value: ThemeMode.dark,
              child: Text(bengali ? 'গাঢ়' : 'Dark'),
            ),
          ],
          onChanged: (value) {
            if (value != null) widget.settings.setTheme(value);
          },
        ),
        const SizedBox(height: 18),
        DropdownButtonFormField<String>(
          initialValue: widget.settings.locale.languageCode,
          decoration: InputDecoration(labelText: bengali ? 'ভাষা' : 'Language'),
          items: const [
            DropdownMenuItem(value: 'en', child: Text('English')),
            DropdownMenuItem(value: 'bn', child: Text('বাংলা')),
          ],
          onChanged: (value) {
            if (value != null) widget.settings.setLanguage(value);
          },
        ),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 12),
        const Text('Doinondin'),
        const SizedBox(height: 4),
        const Text('Your Everyday Smart Toolkit'),
        const SizedBox(height: 12),
        const Text('Developer by: Lifat-Sumaiya'),
      ],
    );
  }

  Future<void> _showSettings(BuildContext context, bool bengali) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => AnimatedBuilder(
        animation: widget.settings,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bengali ? 'সেটিংস' : 'Settings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 18),
              DropdownButtonFormField<ThemeMode>(
                initialValue: widget.settings.themeMode,
                decoration: InputDecoration(
                  labelText: bengali ? 'থিম' : 'Appearance',
                ),
                items: [
                  DropdownMenuItem(
                    value: ThemeMode.system,
                    child: Text(bengali ? 'সিস্টেম' : 'System'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.light,
                    child: Text(bengali ? 'হালকা' : 'Light'),
                  ),
                  DropdownMenuItem(
                    value: ThemeMode.dark,
                    child: Text(bengali ? 'গাঢ়' : 'Dark'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    _saveSetting(
                      () => widget.settings.setTheme(value),
                      sheetContext,
                    );
                  }
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: widget.settings.locale.languageCode,
                decoration: InputDecoration(
                  labelText: bengali ? 'ভাষা' : 'Language',
                ),
                items: const [
                  DropdownMenuItem(value: 'en', child: Text('English')),
                  DropdownMenuItem(value: 'bn', child: Text('বাংলা')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    _saveSetting(
                      () => widget.settings.setLanguage(value),
                      sheetContext,
                    );
                  }
                },
              ),
              const SizedBox(height: 18),
              Text(
                'Developer by: Lifat-Sumaiya',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveSetting(
    Future<void> Function() save,
    BuildContext context,
  ) async {
    try {
      await save();
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save setting: $error')));
    }
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.tool,
    required this.bengali,
    required this.onTap,
  });

  final ToolSpec tool;
  final bool bengali;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(tool.icon, color: theme.colorScheme.primary),
              ),
              const Spacer(),
              Text(
                bengali ? tool.bengaliName : tool.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tool.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
