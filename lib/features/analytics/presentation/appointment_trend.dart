import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/ui.dart';
import '../../patient/domain/models.dart';
import '../../patient/data/firestore_repository.dart';

class AppointmentTrend extends StatefulWidget {
  const AppointmentTrend({super.key, required this.appointments});
  final List<Appointment> appointments;
  @override
  State<AppointmentTrend> createState() => _AppointmentTrendState();
}

class _AppointmentTrendState extends State<AppointmentTrend> {
  int period = 7;
  @override
  Widget build(BuildContext context) {
    final dates = List.generate(
      period,
      (i) =>
          pakistanTime(DateTime.now()).subtract(Duration(days: period - 1 - i)),
    );
    final counts = dates
        .map(
          (d) => widget.appointments
              .where((a) => dateKey(a.date) == dateKey(d))
              .length,
        )
        .toList();
    return Surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            period == 7 ? 'The last seven days' : 'The last thirty days',
            subtitle: 'Appointment volume · recorded dates in Pakistan time',
          ),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 7, label: Text('Weekly')),
              ButtonSegment(value: 30, label: Text('Monthly')),
            ],
            selected: {period},
            onSelectionChanged: (s) => setState(() => period = s.first),
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 220,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (period - 1).toDouble(),
                minY: 0,
                maxY: (counts.fold<int>(0, (a, b) => a > b ? a : b) + 2)
                    .toDouble(),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 25,
                      interval: 1,
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: period == 7 ? 1 : 7,
                      getTitlesWidget: (value, meta) => Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          DateFormat(
                            period == 7 ? 'E' : 'd MMM',
                          ).format(dates[value.toInt().clamp(0, period - 1)]),
                          style: const TextStyle(fontSize: 10),
                        ),
                      ),
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < period; i++)
                        FlSpot(i.toDouble(), counts[i].toDouble()),
                    ],
                    isCurved: true,
                    color: Theme.of(context).colorScheme.primary,
                    barWidth: 3,
                    dotData: FlDotData(show: period == 7),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Theme.of(context).colorScheme.primary
                          .withValues(alpha: .08),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
