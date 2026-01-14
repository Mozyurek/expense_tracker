import 'package:flutter/material.dart';

import '../db/db_helper.dart';
import '../models/expense.dart';
import '../models/income.dart';
import '../widgets/expense_pie_chart.dart';
import '../widgets/new_expense.dart';
import '../widgets/new_income.dart';
import 'statistics_page.dart';

enum RangeFilter { thisMonth, last7Days, allTime }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late List<Expense> _registeredExpenses;
  late List<Income> _incomes;
  bool _loaded = false;

  // Filters
  RangeFilter _range = RangeFilter.thisMonth;
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  String _money(double v) => '${v.toStringAsFixed(2)} TRY';
  String _formatDate(DateTime d) => '${d.day}/${d.month}/${d.year}';
  String get _monthLabel => '${_selectedMonth.month}/${_selectedMonth.year}';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final expenseRows = await DBHelper.instance.getExpenseRows();
    final incomeRows = await DBHelper.instance.getIncomeRows();

    _registeredExpenses =
        expenseRows.map((r) => Expense.fromMap(r)).toList(growable: true);
    _incomes = incomeRows.map((r) => Income.fromMap(r)).toList(growable: true);

    if (!mounted) return;
    setState(() => _loaded = true);
  }

  // ---- Range filter logic ----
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
      _registeredExpenses.where((e) => _inSelectedRange(e.date)).toList();

  List<Income> get _filteredIncome =>
      _incomes.where((i) => _inSelectedRange(i.date)).toList();

  // ---- CRUD ----
  Future<void> _addExpense(Expense expense) async {
    setState(() => _registeredExpenses.add(expense));
    await DBHelper.instance.insertExpense(expense.toMap());
  }

  Future<void> _addIncome(double amount, String title, DateTime date) async {
    final income = Income(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      amount: amount,
      date: date,
    );
    setState(() => _incomes.add(income));
    await DBHelper.instance.insertIncome(income.toMap());
  }

  Future<void> _deleteExpense(String id) async {
    setState(() => _registeredExpenses.removeWhere((e) => e.id == id));
    await DBHelper.instance.deleteExpense(id);
  }

  Future<void> _deleteIncome(String id) async {
    setState(() => _incomes.removeWhere((i) => i.id == id));
    await DBHelper.instance.deleteIncome(id);
  }

  // ---- BottomSheets ----
  void _openAddExpenseOverlay() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => NewExpense(onAddExpense: _addExpense),
    );
  }

  void _openAddIncomeOverlay() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => NewIncome(onAddIncome: _addIncome),
    );
  }

  // Month picker (only used when range == thisMonth)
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

  // ---- Totals (filtered) ----
  double get _totalExpense =>
      _filteredExpenses.fold(0, (sum, e) => sum + e.amount);
  double get _totalIncome =>
      _filteredIncome.fold(0, (sum, i) => sum + i.amount);
  double get _balance => _totalIncome - _totalExpense;

  // ---- UI ----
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
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ NOT: Bu listeler artık "sayfa içi listeler" olduğu için:
  // shrinkWrap + NeverScrollableScrollPhysics kullanıyoruz.
  Widget _incomeListInline() {
    final list = _filteredIncome;
    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('No income for this period.')),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      itemCount: list.length,
      itemBuilder: (ctx, index) {
        final income = list[index];

        return Dismissible(
          key: ValueKey(income.id),
          background: Container(
            color: Theme.of(context).colorScheme.error.withValues(alpha: 0.8),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (_) async {
            final removed = income;
            final removedIndex = _incomes.indexWhere((x) => x.id == removed.id);

            // messenger'ı await öncesi al
            final messenger = ScaffoldMessenger.of(context);

            await _deleteIncome(removed.id);

            if (!mounted) return;

            messenger.clearSnackBars();
            messenger.showSnackBar(
              SnackBar(
                content: const Text('Income deleted'),
                action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () async {
                    setState(() {
                      _incomes.insert(removedIndex < 0 ? 0 : removedIndex, removed);
                    });
                    await DBHelper.instance.insertIncome(removed.toMap());
                  },
                ),
              ),
            );
          },
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor:
                    Theme.of(context).colorScheme.secondaryContainer,
                child: const Icon(Icons.payments_outlined),
              ),
              title: Text(
                income.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(_formatDate(income.date)),
              trailing: Text(
                _money(income.amount),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _expensesListInline() {
    final list = _filteredExpenses;

    if (list.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: Text('No expenses for this period.')),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      itemCount: list.length,
      itemBuilder: (ctx, index) {
        final expense = list[index];

        return Dismissible(
          key: ValueKey(expense.id),
          background: Container(
            color: Theme.of(context).colorScheme.error.withValues(alpha: 0.8),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 20),
            child: const Icon(Icons.delete, color: Colors.white),
          ),
          onDismissed: (_) async {
            final removed = expense;
            final removedIndex =
                _registeredExpenses.indexWhere((x) => x.id == removed.id);

            final messenger = ScaffoldMessenger.of(context);

            await _deleteExpense(removed.id);

            if (!mounted) return;

            messenger.clearSnackBars();
            messenger.showSnackBar(
              SnackBar(
                content: const Text('Expense deleted'),
                action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () async {
                    setState(() {
                      _registeredExpenses.insert(
                        removedIndex < 0 ? 0 : removedIndex,
                        removed,
                      );
                    });
                    await DBHelper.instance.insertExpense(removed.toMap());
                  },
                ),
              ),
            );
          },
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor:
                    Theme.of(context).colorScheme.secondaryContainer,
                child: Icon(categoryIcons[expense.category] ?? Icons.category),
              ),
              title: Text(
                expense.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(_formatDate(expense.date)),
              trailing: Text(
                _money(expense.amount),
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final primaryContainer = Theme.of(context).colorScheme.primaryContainer;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expense Tracker'),
        backgroundColor: primaryContainer,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const StatisticsPage()),
              );
            },
            icon: const Icon(Icons.bar_chart),
            tooltip: 'Statistics',
          ),
          IconButton(
            onPressed: _openAddIncomeOverlay,
            icon: const Icon(Icons.add_card),
            tooltip: 'Add Income',
          ),
          IconButton(
            onPressed: _openAddExpenseOverlay,
            icon: const Icon(Icons.add),
            tooltip: 'Add Expense',
          ),
        ],
      ),

      // ✅ TEK SCROLL: bottom overflow biter, başlıklar görünür olur
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 90), // nav bar + fab boşluğu
          children: [
            // Top summary
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryContainer.withValues(alpha: 0.5),
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                  const SizedBox(height: 10),
                  Text('Total spending: ${_money(_totalExpense)}'),
                ],
              ),
            ),

            // Filter row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

            // Chart
            ExpensePieChart(expenses: _filteredExpenses),

            // Expenses header
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Expenses',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            _expensesListInline(),

            // Income header
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Income',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            _incomeListInline(),
          ],
        ),
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: _openAddExpenseOverlay,
        tooltip: 'Add Expense',
        child: const Icon(Icons.add),
      ),
    );
  }
}
