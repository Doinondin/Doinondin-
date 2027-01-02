import 'package:material_ui/material_ui.dart';

import 'main.dart';
import 'screens/calculation_screens.dart';
import 'screens/persistent_screens.dart';
import 'screens/qr_screens.dart';
import 'screens/time_screens.dart';
import 'screens/document_tools_screens.dart';
import 'screens/fitness_tracker_screen.dart';

class ToolScreen extends StatelessWidget {
  const ToolScreen({required this.tool, required this.bengali, super.key});

  final ToolSpec tool;
  final bool bengali;

  @override
  Widget build(BuildContext context) {
    final title = bengali ? tool.bengaliName : tool.name;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: switch (tool.id) {
          'calculator' => BasicCalculatorScreen(bengali: bengali),
          'percentage' => PercentageCalculatorScreen(bengali: bengali),
          'age' => AgeCalculatorScreen(bengali: bengali),
          'converter' => UnitConverterScreen(bengali: bengali),
          'currency' => CurrencyConverterScreen(bengali: bengali),
          'words' => WordCounterScreen(bengali: bengali),
          'case' => TextCaseScreen(bengali: bengali),
          'qr-generator' => QrGeneratorScreen(bengali: bengali),
          'qr-scanner' => QrScannerScreen(bengali: bengali),
          'clock' => DigitalClockScreen(bengali: bengali),
          'stopwatch' => StopwatchScreen(bengali: bengali),
          'timer' => CountdownTimerScreen(bengali: bengali),
          'notes' => NotesScreen(bengali: bengali),
          'todo' => TodoScreen(bengali: bengali),
          'reminders' => RemindersScreen(bengali: bengali),
          'calendar' => CalendarScreen(bengali: bengali),
          'shopping' => ShoppingScreen(bengali: bengali),
          'income' => FinanceScreen(bengali: bengali, expenses: false),
          'expenses' => FinanceScreen(bengali: bengali, expenses: true),
          'bmi' => BmiCalculatorScreen(bengali: bengali),
          'fitness' => FitnessTrackerScreen(bengali: bengali),
          'document-scanner' => DocumentScannerScreen(bengali: bengali),
          'pdf-tools' => PdfToolsScreen(bengali: bengali),
          'passport-photo' => PassportPhotoScreen(bengali: bengali),
          _ => throw StateError('Unknown tool: ${tool.id}'),
        },
      ),
    );
  }
}
