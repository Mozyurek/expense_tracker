import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/expense.dart';

class ExpensePieChart extends StatefulWidget {
  const ExpensePieChart({super.key, required this.expenses});

  final List<Expense> expenses;

  @override
  State<ExpensePieChart> createState() => _ExpensePieChartState();
}

class _ExpensePieChartState extends State<ExpensePieChart> {
  int _touchedIndex = -1;

  static const Map<Category, Color> categoryColors = {
    Category.yemek: Color(0xFF4CAF50), // Green
    Category.eglence: Color(0xFFFF9800), // Orange
    Category.ulasim: Color(0xFF2196F3), // Blue
    Category.diger: Color(0xFF9C27B0), // Purple
  };

  double _sumFor(Category cat) {
    return widget.expenses
        .where((e) => e.category == cat)
        .fold(0.0, (sum, e) => sum + e.amount);
  }

  @override
  Widget build(BuildContext context) {
    final totals = {
      Category.yemek: _sumFor(Category.yemek),
      Category.eglence: _sumFor(Category.eglence),
      Category.ulasim: _sumFor(Category.ulasim),
      Category.diger: _sumFor(Category.diger),
    };

    final totalAll = totals.values.fold(0.0, (a, b) => a + b);

    if (totalAll <= 0) {
      return const Center(child: Text("No data available for the chart yet."));
    }

    // Only categories with > 0 become chart items (to keep indexes stable)
    final items = <MapEntry<Category, double>>[
      for (final e in totals.entries)
        if (e.value > 0) e,
    ];

    final sections = <PieChartSectionData>[];
    for (var i = 0; i < items.length; i++) {
      final cat = items[i].key;
      final value = items[i].value;

      final isTouched = i == _touchedIndex;
      final percent = (value / totalAll) * 100;

      sections.add(
        PieChartSectionData(
          value: value,
          color: categoryColors[cat],
          title: "${percent.toStringAsFixed(0)}%",
          radius: isTouched ? 62 : 52, // ✅ touched slice pops out
          titleStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
          titlePositionPercentageOffset: isTouched ? 0.55 : 0.6,
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Category Breakdown",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 3,
                  centerSpaceRadius: 38,
                  sections: sections,
                  pieTouchData: PieTouchData(
                    touchCallback: (event, response) {
                      // If user stops touching, reset selection
                      if (!event.isInterestedForInteractions ||
                          response == null ||
                          response.touchedSection == null) {
                        setState(() => _touchedIndex = -1);
                        return;
                      }
                      setState(() {
                        _touchedIndex =
                            response.touchedSection!.touchedSectionIndex;
                      });
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // ✅ Legend matches the filtered "items" order
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: List.generate(items.length, (i) {
                final cat = items[i].key;
                final amount = items[i].value;
                final isSelected = i == _touchedIndex;

                return _LegendItem(
                  color: categoryColors[cat] ?? Colors.grey,
                  label: cat.label,
                  value: "${amount.toStringAsFixed(0)} TRY",
                  selected: isSelected,
                  onTap: () {
                    setState(() {
                      _touchedIndex = (_touchedIndex == i) ? -1 : i;
                    });
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String label;
  final String value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 1.5,
          ),
          color: selected
              ? color.withValues(alpha: 0.12)
              : Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text("$label: ", style: Theme.of(context).textTheme.bodyMedium),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
