import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../db/db_helper.dart';
import '../models/expense.dart';
import '../models/income.dart';

enum RangeFilter { thisMonth, last7Days, allTime }

class StatisticsPage extends StatefulWidget {
  const StatisticsPage({super.key});

  @override
  State<StatisticsPage> createState() => _StatisticsPageState();
}

class _StatisticsPageState extends State<StatisticsPage> {
  late List<Expense> _expenses;
  late List<Income> _incomes;
  bool _loaded = false;

  RangeFilter _range = RangeFilter.thisMonth;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  String _money(double v) => '${v.toStringAsFixed(2)} TRY';
  String get _monthLabel => '${_selectedMonth.month}/${_selectedMonth.year}';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final expenseRows = await DBHelper.instance.getExpenseRows();
    final incomeRows = await DBHelper.instance.getIncomeRows();

    _expenses = expenseRows.map((r) => Expense.fromMap(r)).toList(growable: true);
    _incomes = incomeRows.map((r) => Income.fromMap(r)).toList(growable: true);

    if (!mounted) return;
    setState(() => _loaded = true);
  }

  bool _inSelectedRange(DateTime d) {
    final now = DateTime.now();

    switch (_range) {
      case RangeFilter.allTime:
        return true;

      case RangeFilter.last7Days:
        final from = DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 6));
        final day = DateTime(d.year, d.month, d.day);
        return !day.isBefore(from);

      case RangeFilter.thisMonth:
        return d.year == _selectedMonth.year && d.month == _selectedMonth.month;
    }
  }

  List<Expense> get _filteredExpenses =>
      _expenses.where((e) => _inSelectedRange(e.date)).toList();

  List<Income> get _filteredIncome =>
      _incomes.where((i) => _inSelectedRange(i.date)).toList();

  Future<void> _pickMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedMonth,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDatePickerMode: DatePickerMode.year,
    );
    if (picked == null) return;
    setState(() => _selectedMonth = DateTime(picked.year, picked.month));
  }

  double get _totalExpense =>
      _filteredExpenses.fold(0, (sum, e) => sum + e.amount);

  double get _totalIncome =>
      _filteredIncome.fold(0, (sum, i) => sum + i.amount);

  double get _balance => _totalIncome - _totalExpense;

  Map<Category, double> get _categoryTotals {
    final map = <Category, double>{};
    for (final c in Category.values) {
      map[c] = 0;
    }
    for (final e in _filteredExpenses) {
      map[e.category] = (map[e.category] ?? 0) + e.amount;
    }
    return map;
  }

  Category? get _topCategory {
    final totals = _categoryTotals;
    if (totals.values.every((v) => v <= 0)) return null;
    return totals.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  Expense? get _biggestExpense {
    if (_filteredExpenses.isEmpty) return null;
    return _filteredExpenses.reduce((a, b) => a.amount >= b.amount ? a : b);
  }

  Widget _summaryCard({
    required String title,
    required String value,
    required IconData icon,
  }) {
    return Expanded(
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(title, overflow: TextOverflow.ellipsis)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ 1) BAR CHART (Category totals)
  Widget _categoryBarChart() {
    final totals = _categoryTotals;

    final maxVal = totals.values.isEmpty
        ? 0.0
        : totals.values.reduce((a, b) => a > b ? a : b);

    if (maxVal <= 0) {
      return const Center(child: Text('No expense data for chart.'));
    }

    return SizedBox(
      height: 240,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxVal * 1.2,
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: true),
          barTouchData: BarTouchData(enabled: true),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 42,
                getTitlesWidget: (value, _) => Text(value.toInt().toString()),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, _) {
                  final i = value.toInt();
                  if (i < 0 || i >= Category.values.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      Category.values[i].label,
                      style: const TextStyle(fontSize: 12),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(Category.values.length, (i) {
            final cat = Category.values[i];
            final amount = totals[cat] ?? 0;

            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: amount,
                  width: 18,
                  borderRadius: BorderRadius.circular(6),
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final totals = _categoryTotals;
    final topCat = _topCategory;
    final biggest = _biggestExpense;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          // Filter row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                DropdownButton<RangeFilter>(
                  value: _range,
                  items: const [
                    DropdownMenuItem(
                      value: RangeFilter.thisMonth,
                      child: Text('This month'),
                    ),
                    DropdownMenuItem(
                      value: RangeFilter.last7Days,
                      child: Text('Last 7 days'),
                    ),
                    DropdownMenuItem(
                      value: RangeFilter.allTime,
                      child: Text('All time'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _range = v);
                  },
                ),
                const Spacer(),
                if (_range == RangeFilter.thisMonth)
                  TextButton.icon(
                    onPressed: _pickMonth,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(_monthLabel),
                  ),
              ],
            ),
          ),

          // Summary
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _summaryCard(
                  title: 'Income',
                  value: _money(_totalIncome),
                  icon: Icons.south_west,
                ),
                const SizedBox(width: 12),
                _summaryCard(
                  title: 'Expense',
                  value: _money(_totalExpense),
                  icon: Icons.north_east,
                ),
                const SizedBox(width: 12),
                _summaryCard(
                  title: 'Balance',
                  value: _money(_balance),
                  icon: Icons.account_balance_wallet_outlined,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ✅ Chart title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Spending by category (chart)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),

          // ✅ Bar chart
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _categoryBarChart(),
          ),

          const SizedBox(height: 12),

          // Category totals (list)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Spending by category',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),

          ...Category.values.map((cat) {
            final amount = totals[cat] ?? 0;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                child: Icon(categoryIcons[cat] ?? Icons.category),
              ),
              title: Text(cat.label),
              trailing: Text(
                _money(amount),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            );
          }),

          const Divider(height: 20),

          // Highlights
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Highlights',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 8),

          ListTile(
            leading: const Icon(Icons.emoji_events_outlined),
            title: const Text('Top category'),
            subtitle: Text(topCat == null ? 'No data' : topCat.label),
          ),
          ListTile(
            leading: const Icon(Icons.trending_up),
            title: const Text('Biggest single expense'),
            subtitle: Text(
              biggest == null
                  ? 'No data'
                  : '${biggest.title} • ${_money(biggest.amount)}',
            ),
          ),
        ],
      ),
    );
  }
}
