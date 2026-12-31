import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../app_database.dart';
import '../notification_service.dart';
import 'calculation_screens.dart';

class NotesScreen extends StatelessWidget {
  const NotesScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  Widget build(BuildContext context) =>
      _CollectionScreen(kind: 'notes', bengali: bengali);
}

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  List<AppRecord> _events = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final events = await AppDatabase.instance.list('calendar');
      if (!mounted) return;
      setState(() {
        _events = events;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return _ErrorPanel(
        message: _error!,
        bengali: widget.bengali,
        onRetry: _load,
      );
    }
    final localizations = MaterialLocalizations.of(context);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final firstWeekday = localizations.firstDayOfWeekIndex;
    final offset =
        (DateTime(_month.year, _month.month, 1).weekday % 7 -
            firstWeekday +
            7) %
        7;
    final cellCount = ((offset + daysInMonth + 6) ~/ 7) * 7;
    final eventsForSelected = _events
        .where((event) => event.data['dateKey'] == _dateKey(_selectedDate))
        .toList();
    final weekdays = localizations.narrowWeekdays;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(
            children: [
              IconButton(
                tooltip: tr('Previous month', 'আগের মাস', widget.bengali),
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  localizations.formatMonthYear(_month),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: tr('Next month', 'পরের মাস', widget.bengali),
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        Row(
          children: List.generate(
            7,
            (index) => Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    weekdays[(firstWeekday + index) % 7],
                    style: Theme.of(context).textTheme.labelSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ),
        GridView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cellCount,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: 48,
          ),
          itemBuilder: (context, index) {
            final day = index - offset + 1;
            if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
            final date = DateTime(_month.year, _month.month, day);
            final selected = _sameDay(date, _selectedDate);
            final today = _sameDay(date, DateTime.now());
            final eventCount = _events
                .where((event) => event.data['dateKey'] == _dateKey(date))
                .length;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _selectedDate = date),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : null,
                      borderRadius: BorderRadius.circular(12),
                      border: today && !selected
                          ? Border.all(
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : null,
                    ),
                    child: Text(
                      '$day',
                      style: TextStyle(
                        color: selected
                            ? Theme.of(context).colorScheme.onPrimary
                            : null,
                        fontWeight: selected || today ? FontWeight.w700 : null,
                      ),
                    ),
                  ),
                  if (eventCount > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 1),
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.tertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const Divider(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  localizations.formatMediumDate(_selectedDate),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton.filledTonal(
                tooltip: tr('Add event', 'ইভেন্ট যোগ করুন', widget.bengali),
                onPressed: () => _editEvent(),
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
        Expanded(
          child: eventsForSelected.isEmpty
              ? _EmptyPanel(
                  message: tr(
                    'No events on this date.',
                    'এই তারিখে কোনো ইভেন্ট নেই।',
                    widget.bengali,
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  itemCount: eventsForSelected.length,
                  itemBuilder: (context, index) {
                    final event = eventsForSelected[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.event_note_rounded),
                        title: Text('${event.data['title']}'),
                        subtitle: Text('${event.data['body'] ?? ''}'),
                        onTap: () => _editEvent(event),
                        trailing: IconButton(
                          tooltip: tr(
                            'Delete event',
                            'ইভেন্ট মুছুন',
                            widget.bengali,
                          ),
                          onPressed: () => _deleteEvent(event),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _selectedDate = DateTime(_month.year, _month.month, 1);
    });
  }

  Future<void> _editEvent([AppRecord? event]) async {
    final title = TextEditingController(text: '${event?.data['title'] ?? ''}');
    final body = TextEditingController(text: '${event?.data['body'] ?? ''}');
    final selected = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          event == null
              ? tr(
                  'Add calendar event',
                  'ক্যালেন্ডার ইভেন্ট যোগ করুন',
                  widget.bengali,
                )
              : tr('Edit event', 'ইভেন্ট সম্পাদনা', widget.bengali),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: title,
              autofocus: true,
              decoration: fieldDecoration(
                tr('Event title', 'ইভেন্টের শিরোনাম', widget.bengali),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: body,
              minLines: 2,
              maxLines: 4,
              decoration: fieldDecoration(
                tr('Details', 'বিস্তারিত', widget.bengali),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel', 'বাতিল', widget.bengali)),
          ),
          FilledButton(
            onPressed: () {
              if (title.text.trim().isEmpty) {
                showToolMessage(
                  context,
                  tr(
                    'Enter an event title.',
                    'ইভেন্টের শিরোনাম লিখুন।',
                    widget.bengali,
                  ),
                );
                return;
              }
              Navigator.pop(context, true);
            },
            child: Text(tr('Save', 'সংরক্ষণ', widget.bengali)),
          ),
        ],
      ),
    );
    if (selected == true) {
      try {
        await AppDatabase.instance.save(
          id: event?.id ?? 'calendar-${DateTime.now().microsecondsSinceEpoch}',
          collection: 'calendar',
          data: {
            'title': title.text.trim(),
            'body': body.text.trim(),
            'dateKey': _dateKey(_selectedDate),
          },
        );
        await _load();
      } catch (error) {
        if (mounted) {
          showToolMessage(
            context,
            '${tr('Could not save event', 'ইভেন্ট সংরক্ষণ করা যায়নি', widget.bengali)}: $error',
          );
        }
      }
    }
    title.dispose();
    body.dispose();
  }

  Future<void> _deleteEvent(AppRecord event) async {
    try {
      await AppDatabase.instance.delete(event.id);
      await _load();
    } catch (error) {
      if (mounted) {
        showToolMessage(
          context,
          '${tr('Could not delete event', 'ইভেন্ট মুছতে পারেনি', widget.bengali)}: $error',
        );
      }
    }
  }
}

bool _sameDay(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 44,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({
    required this.message,
    required this.bengali,
    required this.onRetry,
  });
  final String message;
  final bool bengali;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: Theme.of(context).colorScheme.error,
            size: 42,
          ),
          const SizedBox(height: 12),
          Text(
            '${tr('Could not load local data', 'স্থানীয় তথ্য লোড করা যায়নি', bengali)}: $message',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(tr('Retry', 'আবার চেষ্টা করুন', bengali)),
          ),
        ],
      ),
    ),
  );
}

class TodoScreen extends StatelessWidget {
  const TodoScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  Widget build(BuildContext context) =>
      _CollectionScreen(kind: 'todo', bengali: bengali);
}

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  Widget build(BuildContext context) =>
      _CollectionScreen(kind: 'reminders', bengali: bengali);
}

class ShoppingScreen extends StatelessWidget {
  const ShoppingScreen({required this.bengali, super.key});
  final bool bengali;

  @override
  Widget build(BuildContext context) =>
      _CollectionScreen(kind: 'shopping', bengali: bengali);
}

class FinanceScreen extends StatelessWidget {
  const FinanceScreen({
    required this.bengali,
    required this.expenses,
    super.key,
  });
  final bool bengali;
  final bool expenses;

  @override
  Widget build(BuildContext context) => _CollectionScreen(
    kind: expenses ? 'expenses' : 'income',
    bengali: bengali,
  );
}

class _CollectionScreen extends StatefulWidget {
  const _CollectionScreen({required this.kind, required this.bengali});

  final String kind;
  final bool bengali;

  @override
  State<_CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<_CollectionScreen> {
  final _search = TextEditingController();
  List<AppRecord> _records = [];
  bool _loading = true;
  String? _error;
  String _filter = 'all';

  String get _collection => widget.kind;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await AppDatabase.instance.list(_collection);
      if (!mounted) return;
      setState(() {
        _records = records;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return _ErrorPanel(
        message: _error!,
        bengali: widget.bengali,
        onRetry: _load,
      );
    }
    return switch (widget.kind) {
      'notes' => _buildNotes(context),
      'todo' => _buildTodos(context),
      'reminders' => _buildReminders(context),
      'shopping' => _buildShopping(context),
      'income' || 'expenses' => _buildFinance(context),
      _ => throw StateError('Unknown collection: ${widget.kind}'),
    };
  }

  Widget _buildNotes(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final records = _records.where((record) {
      final title = '${record.data['title'] ?? ''}'.toLowerCase();
      final body = '${record.data['body'] ?? ''}'.toLowerCase();
      return query.isEmpty || title.contains(query) || body.contains(query);
    }).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRecord(),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('New note', 'নতুন নোট', widget.bengali)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: fieldDecoration(
                tr('Search notes', 'নোট খুঁজুন', widget.bengali),
                suffix: const Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: records.isEmpty
                ? _EmptyPanel(
                    message: query.isEmpty
                        ? tr(
                            'Your saved notes will appear here.',
                            'আপনার সংরক্ষিত নোট এখানে দেখা যাবে।',
                            widget.bengali,
                          )
                        : tr(
                            'No matching notes.',
                            'মিল থাকা নোট নেই।',
                            widget.bengali,
                          ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                    itemCount: records.length,
                    itemBuilder: (context, index) {
                      final record = records[index];
                      return Card(
                        child: ListTile(
                          title: Text(
                            '${record.data['title']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${record.data['body'] ?? ''}\n${DateFormat.yMMMd().add_jm().format(record.updatedAt)}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          onTap: () => _editRecord(record),
                          trailing: IconButton(
                            tooltip: tr(
                              'Delete note',
                              'নোট মুছুন',
                              widget.bengali,
                            ),
                            onPressed: () => _deleteRecord(record),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodos(BuildContext context) {
    final filtered = _records.where((record) {
      final done = record.data['done'] == true;
      return _filter == 'all' || (_filter == 'done' ? done : !done);
    }).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRecord(),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('Add task', 'কাজ যোগ করুন', widget.bengali)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'all',
                  label: Text(tr('All', 'সব', widget.bengali)),
                ),
                ButtonSegment(
                  value: 'pending',
                  label: Text(tr('Pending', 'বাকি', widget.bengali)),
                ),
                ButtonSegment(
                  value: 'done',
                  label: Text(tr('Completed', 'সম্পন্ন', widget.bengali)),
                ),
              ],
              selected: {_filter},
              onSelectionChanged: (value) =>
                  setState(() => _filter = value.first),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? _EmptyPanel(
                    message: tr(
                      'No tasks in this view.',
                      'এই তালিকায় কোনো কাজ নেই।',
                      widget.bengali,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final record = filtered[index];
                      final done = record.data['done'] == true;
                      return Card(
                        child: ListTile(
                          leading: Checkbox(
                            value: done,
                            onChanged: (value) {
                              unawaited(
                                _saveRecord(record.id, {
                                  ...record.data,
                                  'done': value == true,
                                }),
                              );
                            },
                          ),
                          title: Text(
                            '${record.data['title']}',
                            style: TextStyle(
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          onTap: () => _editRecord(record),
                          trailing: PopupMenuButton<String>(
                            onSelected: (action) => action == 'edit'
                                ? _editRecord(record)
                                : _deleteRecord(record),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(
                                  tr('Edit', 'সম্পাদনা', widget.bengali),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(
                                  tr('Delete', 'মুছুন', widget.bengali),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminders(BuildContext context) {
    final ordered = [..._records]
      ..sort((a, b) {
        final aDate = DateTime.tryParse('${a.data['remindAt']}') ?? a.createdAt;
        final bDate = DateTime.tryParse('${b.data['remindAt']}') ?? b.createdAt;
        return aDate.compareTo(bDate);
      });
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRecord(),
        icon: const Icon(Icons.add_alert_rounded),
        label: Text(tr('New reminder', 'নতুন রিমাইন্ডার', widget.bengali)),
      ),
      body: ordered.isEmpty
          ? _EmptyPanel(
              message: tr(
                'Schedule a reminder to receive a local notification.',
                'স্থানীয় নোটিফিকেশন পেতে রিমাইন্ডার নির্ধারণ করুন।',
                widget.bengali,
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: ordered.length,
              itemBuilder: (context, index) {
                final record = ordered[index];
                final at = DateTime.tryParse('${record.data['remindAt']}');
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: Text('${record.data['title']}'),
                    subtitle: Text(
                      at == null ? '' : DateFormat.yMMMd().add_jm().format(at),
                    ),
                    onTap: () => _editRecord(record),
                    trailing: IconButton(
                      tooltip: tr(
                        'Delete reminder',
                        'রিমাইন্ডার মুছুন',
                        widget.bengali,
                      ),
                      onPressed: () => _deleteRecord(record),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildShopping(BuildContext context) {
    final total = _records.fold<double>(
      0,
      (sum, record) =>
          sum +
          ((record.data['quantity'] as num?)?.toDouble() ?? 0) *
              ((record.data['price'] as num?)?.toDouble() ?? 0),
    );
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRecord(),
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: Text(tr('Add item', 'পণ্য যোগ করুন', widget.bengali)),
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: ListTile(
              leading: const Icon(Icons.receipt_long_rounded),
              title: Text(
                tr('Estimated total', 'আনুমানিক মোট', widget.bengali),
              ),
              trailing: Text(
                NumberFormat.currency(
                  symbol: '৳',
                  decimalDigits: 2,
                ).format(total),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          Expanded(
            child: _records.isEmpty
                ? _EmptyPanel(
                    message: tr(
                      'Add items to build your shopping list.',
                      'কেনাকাটার তালিকায় পণ্য যোগ করুন।',
                      widget.bengali,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: _records.length,
                    itemBuilder: (context, index) {
                      final record = _records[index];
                      final purchased = record.data['purchased'] == true;
                      final quantity =
                          (record.data['quantity'] as num?)?.toDouble() ?? 1;
                      final price =
                          (record.data['price'] as num?)?.toDouble() ?? 0;
                      return Card(
                        child: ListTile(
                          leading: Checkbox(
                            value: purchased,
                            onChanged: (value) {
                              unawaited(
                                _saveRecord(record.id, {
                                  ...record.data,
                                  'purchased': value == true,
                                }),
                              );
                            },
                          ),
                          title: Text(
                            '${record.data['title']}',
                            style: TextStyle(
                              decoration: purchased
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                          subtitle: Text(
                            '$quantity × ${price.toStringAsFixed(2)} = ${(quantity * price).toStringAsFixed(2)}',
                          ),
                          onTap: () => _editRecord(record),
                          trailing: IconButton(
                            tooltip: tr(
                              'Delete item',
                              'পণ্য মুছুন',
                              widget.bengali,
                            ),
                            onPressed: () => _deleteRecord(record),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinance(BuildContext context) {
    final expenses = widget.kind == 'expenses';
    final total = _records.fold<double>(
      0,
      (sum, record) => sum + ((record.data['amount'] as num?)?.toDouble() ?? 0),
    );
    final currency = NumberFormat.currency(symbol: '৳', decimalDigits: 2);
    final byCategory = <String, double>{};
    for (final record in _records) {
      final category =
          '${record.data['category'] ?? tr('Other', 'অন্যান্য', widget.bengali)}';
      byCategory.update(
        category,
        (value) => value + ((record.data['amount'] as num?)?.toDouble() ?? 0),
        ifAbsent: () => (record.data['amount'] as num?)?.toDouble() ?? 0,
      );
    }
    final colors = [
      Theme.of(context).colorScheme.primary,
      Theme.of(context).colorScheme.tertiary,
      Theme.of(context).colorScheme.secondary,
      Colors.orange,
      Colors.purple,
      Colors.blue,
    ];
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editRecord(),
        icon: const Icon(Icons.add_rounded),
        label: Text(
          expenses
              ? tr('Add expense', 'খরচ যোগ করুন', widget.bengali)
              : tr('Add income', 'আয় যোগ করুন', widget.bengali),
        ),
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: ListTile(
              leading: Icon(
                expenses
                    ? Icons.trending_down_rounded
                    : Icons.trending_up_rounded,
              ),
              title: Text(
                expenses
                    ? tr('Total expenses', 'মোট খরচ', widget.bengali)
                    : tr('Total income', 'মোট আয়', widget.bengali),
              ),
              trailing: Text(
                currency.format(total),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (expenses && byCategory.isNotEmpty)
            SizedBox(
              height: 190,
              child: Row(
                children: [
                  Expanded(
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 28,
                        sections: [
                          for (
                            var index = 0;
                            index < byCategory.length;
                            index++
                          )
                            PieChartSectionData(
                              value: byCategory.values.elementAt(index),
                              color: colors[index % colors.length],
                              title: '',
                              radius: 48,
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      children: [
                        for (var index = 0; index < byCategory.length; index++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  color: colors[index % colors.length],
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${byCategory.keys.elementAt(index)}  ${currency.format(byCategory.values.elementAt(index))}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _records.isEmpty
                ? _EmptyPanel(
                    message: expenses
                        ? tr(
                            'Track spending by adding your first expense.',
                            'প্রথম খরচ যোগ করে হিসাব শুরু করুন।',
                            widget.bengali,
                          )
                        : tr(
                            'Add income entries to see your total.',
                            'মোট আয় দেখতে আয়ের তথ্য যোগ করুন।',
                            widget.bengali,
                          ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                    itemCount: _records.length,
                    itemBuilder: (context, index) {
                      final record = _records[index];
                      final date = DateTime.tryParse('${record.data['date']}');
                      final subtitle = [
                        '${record.data['category']}',
                        if (date != null) DateFormat.yMMMd().format(date),
                        if ('${record.data['description'] ?? ''}'.isNotEmpty)
                          '${record.data['description']}',
                      ].join(' • ');
                      return Card(
                        child: ListTile(
                          leading: Icon(
                            expenses
                                ? Icons.remove_circle_outline
                                : Icons.add_circle_outline,
                          ),
                          title: Text('${record.data['title']}'),
                          subtitle: Text(
                            subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            currency.format(
                              (record.data['amount'] as num?)?.toDouble() ?? 0,
                            ),
                          ),
                          onTap: () => _editRecord(record),
                          onLongPress: () => _deleteRecord(record),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _editRecord([AppRecord? record]) async {
    final title = TextEditingController(text: '${record?.data['title'] ?? ''}');
    final body = TextEditingController(text: '${record?.data['body'] ?? ''}');
    final quantity = TextEditingController(
      text: '${record?.data['quantity'] ?? 1}',
    );
    final price = TextEditingController(text: '${record?.data['price'] ?? ''}');
    final amount = TextEditingController(
      text: '${record?.data['amount'] ?? ''}',
    );
    final description = TextEditingController(
      text: '${record?.data['description'] ?? ''}',
    );
    final existingDate = DateTime.tryParse(
      '${record?.data['remindAt'] ?? record?.data['date'] ?? ''}',
    );
    var selectedDate = existingDate ?? DateTime.now();
    var selectedTime = existingDate == null
        ? TimeOfDay.fromDateTime(DateTime.now().add(const Duration(hours: 1)))
        : TimeOfDay.fromDateTime(existingDate);
    var category = '${record?.data['category'] ?? _categories().first}';
    final isEditing = record != null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, updateDialog) {
          final reminder = widget.kind == 'reminders';
          final financial =
              widget.kind == 'income' || widget.kind == 'expenses';
          final shopping = widget.kind == 'shopping';
          final categories = _categories();
          if (!categories.contains(category)) categories.insert(0, category);
          final titleLabel = widget.kind == 'notes'
              ? tr('Title', 'শিরোনাম', widget.bengali)
              : widget.kind == 'todo'
              ? tr('Task', 'কাজ', widget.bengali)
              : reminder
              ? tr('Reminder', 'রিমাইন্ডার', widget.bengali)
              : shopping
              ? tr('Item', 'পণ্য', widget.bengali)
              : tr('Name', 'নাম', widget.bengali);
          return AlertDialog(
            title: Text(
              isEditing
                  ? tr('Edit item', 'তথ্য সম্পাদনা', widget.bengali)
                  : widget.kind == 'notes'
                  ? tr('New note', 'নতুন নোট', widget.bengali)
                  : widget.kind == 'todo'
                  ? tr('Add task', 'কাজ যোগ করুন', widget.bengali)
                  : reminder
                  ? tr('New reminder', 'নতুন রিমাইন্ডার', widget.bengali)
                  : shopping
                  ? tr(
                      'Add shopping item',
                      'বাজারের পণ্য যোগ করুন',
                      widget.bengali,
                    )
                  : financial
                  ? widget.kind == 'expenses'
                        ? tr('Add expense', 'খরচ যোগ করুন', widget.bengali)
                        : tr('Add income', 'আয় যোগ করুন', widget.bengali)
                  : tr('Add item', 'তথ্য যোগ করুন', widget.bengali),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    autofocus: true,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: fieldDecoration(titleLabel),
                  ),
                  if (widget.kind == 'notes') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: body,
                      minLines: 3,
                      maxLines: 7,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: fieldDecoration(
                        tr('Note', 'নোট', widget.bengali),
                      ),
                    ),
                  ],
                  if (reminder || financial) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: fieldDecoration(
                        tr('Category', 'ধরন', widget.bengali),
                      ),
                      items: categories
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          updateDialog(() => category = value ?? category),
                    ),
                  ],
                  if (shopping) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: quantity,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: fieldDecoration(
                        tr('Quantity', 'পরিমাণ', widget.bengali),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: fieldDecoration(
                        tr('Unit price (৳)', 'একক মূল্য (৳)', widget.bengali),
                      ),
                    ),
                  ],
                  if (financial) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: fieldDecoration(
                        tr('Amount (৳)', 'পরিমাণ (৳)', widget.bengali),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: description,
                      maxLines: 2,
                      decoration: fieldDecoration(
                        tr('Description', 'বিবরণ', widget.bengali),
                      ),
                    ),
                  ],
                  if (reminder || financial) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final today = DateTime.now();
                        final initialDate = selectedDate.isBefore(today)
                            ? today
                            : selectedDate;
                        final date = await showDatePicker(
                          context: context,
                          initialDate: initialDate,
                          firstDate: reminder
                              ? DateTime(today.year, today.month, today.day)
                              : DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (date != null) {
                          updateDialog(() => selectedDate = date);
                        }
                      },
                      icon: const Icon(Icons.calendar_today_rounded),
                      label: Text(DateFormat.yMMMd().format(selectedDate)),
                    ),
                    if (reminder) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final time = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (time != null) {
                            updateDialog(() => selectedTime = time);
                          }
                        },
                        icon: const Icon(Icons.access_time_rounded),
                        label: Text(selectedTime.format(context)),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(tr('Cancel', 'বাতিল', widget.bengali)),
              ),
              FilledButton(
                onPressed: () {
                  if (title.text.trim().isEmpty) {
                    showToolMessage(
                      context,
                      tr(
                        'Enter a title first.',
                        'প্রথমে শিরোনাম লিখুন।',
                        widget.bengali,
                      ),
                    );
                    return;
                  }
                  if (shopping) {
                    final qty = double.tryParse(quantity.text);
                    final unitPrice = double.tryParse(
                      price.text.isEmpty ? '0' : price.text,
                    );
                    if (qty == null ||
                        qty <= 0 ||
                        unitPrice == null ||
                        unitPrice < 0) {
                      showToolMessage(
                        context,
                        tr(
                          'Quantity must be positive and price cannot be negative.',
                          'পরিমাণ ধনাত্মক এবং মূল্য ঋণাত্মক হতে পারবে না।',
                          widget.bengali,
                        ),
                      );
                      return;
                    }
                  }
                  if (financial) {
                    final parsedAmount = double.tryParse(amount.text);
                    if (parsedAmount == null ||
                        !parsedAmount.isFinite ||
                        parsedAmount <= 0) {
                      showToolMessage(
                        context,
                        tr(
                          'Enter an amount greater than zero.',
                          'শূন্যের বেশি পরিমাণ লিখুন।',
                          widget.bengali,
                        ),
                      );
                      return;
                    }
                  }
                  if (reminder) {
                    final remindAt = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedTime.hour,
                      selectedTime.minute,
                    );
                    if (!remindAt.isAfter(DateTime.now())) {
                      showToolMessage(
                        context,
                        tr(
                          'Choose a future date and time.',
                          'ভবিষ্যতের তারিখ ও সময় নির্বাচন করুন।',
                          widget.bengali,
                        ),
                      );
                      return;
                    }
                  }
                  Navigator.pop(dialogContext, true);
                },
                child: Text(tr('Save', 'সংরক্ষণ', widget.bengali)),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true) {
      final data = <String, dynamic>{'title': title.text.trim()};
      if (widget.kind == 'notes') data['body'] = body.text.trim();
      if (widget.kind == 'todo') data['done'] = record?.data['done'] == true;
      if (widget.kind == 'reminders') {
        data
          ..['category'] = category
          ..['remindAt'] = DateTime(
            selectedDate.year,
            selectedDate.month,
            selectedDate.day,
            selectedTime.hour,
            selectedTime.minute,
          ).toIso8601String();
      }
      if (widget.kind == 'shopping') {
        data
          ..['quantity'] = double.parse(quantity.text)
          ..['price'] = double.parse(price.text.isEmpty ? '0' : price.text)
          ..['purchased'] = record?.data['purchased'] == true;
      }
      if (widget.kind == 'income' || widget.kind == 'expenses') {
        data
          ..['category'] = category
          ..['amount'] = double.parse(amount.text)
          ..['description'] = description.text.trim()
          ..['date'] = DateTime(
            selectedDate.year,
            selectedDate.month,
            selectedDate.day,
          ).toIso8601String();
      }
      final id = record?.id ?? _newId();
      final persisted = await _saveRecord(id, data);
      if (persisted && widget.kind == 'reminders') {
        try {
          await NotificationService.schedule(
            key: id,
            title: title.text.trim(),
            body: tr(
              'A reminder from Doinondin',
              'Doinondin থেকে একটি রিমাইন্ডার',
              widget.bengali,
            ),
            at: DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day,
              selectedTime.hour,
              selectedTime.minute,
            ),
          );
        } catch (error) {
          if (mounted) {
            showToolMessage(
              context,
              '${tr('Reminder saved, but notification scheduling failed', 'রিমাইন্ডার সংরক্ষিত, তবে নোটিফিকেশন নির্ধারণ ব্যর্থ', widget.bengali)}: $error',
            );
          }
        }
      }
    }
    title.dispose();
    body.dispose();
    quantity.dispose();
    price.dispose();
    amount.dispose();
    description.dispose();
  }

  List<String> _categories() {
    if (widget.kind == 'reminders') {
      return [
        tr('General', 'সাধারণ', widget.bengali),
        tr('Health', 'স্বাস্থ্য', widget.bengali),
        tr('Work', 'কাজ', widget.bengali),
        tr('Personal', 'ব্যক্তিগত', widget.bengali),
      ];
    }
    if (widget.kind == 'expenses') {
      return [
        tr('Food', 'খাবার', widget.bengali),
        tr('Transport', 'যাতায়াত', widget.bengali),
        tr('Bills', 'বিল', widget.bengali),
        tr('Health', 'স্বাস্থ্য', widget.bengali),
        tr('Shopping', 'কেনাকাটা', widget.bengali),
        tr('Other', 'অন্যান্য', widget.bengali),
      ];
    }
    return [
      tr('Salary', 'বেতন', widget.bengali),
      tr('Business', 'ব্যবসা', widget.bengali),
      tr('Investment', 'বিনিয়োগ', widget.bengali),
      tr('Other', 'অন্যান্য', widget.bengali),
    ];
  }

  String _newId() => '$_collection-${DateTime.now().microsecondsSinceEpoch}';

  Future<bool> _saveRecord(String id, Map<String, dynamic> data) async {
    try {
      await AppDatabase.instance.save(
        id: id,
        collection: _collection,
        data: data,
      );
      await _load();
      return true;
    } catch (error) {
      if (mounted) {
        showToolMessage(
          context,
          '${tr('Could not save item', 'তথ্য সংরক্ষণ করা যায়নি', widget.bengali)}: $error',
        );
      }
      return false;
    }
  }

  Future<void> _deleteRecord(AppRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Delete this item?', 'তথ্যটি মুছবেন?', widget.bengali)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel', 'বাতিল', widget.bengali)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Delete', 'মুছুন', widget.bengali)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AppDatabase.instance.delete(record.id);
      if (_collection == 'reminders') {
        await NotificationService.cancel(record.id);
      }
      await _load();
    } catch (error) {
      if (mounted) {
        showToolMessage(
          context,
          '${tr('Could not delete item', 'তথ্য মুছতে পারেনি', widget.bengali)}: $error',
        );
      }
    }
  }
}
