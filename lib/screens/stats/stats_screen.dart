import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/transcript_providers.dart';
import '../../utils/constants.dart';
import '../../utils/error_mapper.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';

/// Insights: totals, minutes per day (bar), per folder (pie), words over time (line).
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final totals = ref.watch(statsTotalsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: totals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: friendlyError(e)),
        data: (tot) {
          if (tot.count == 0) {
            return const EmptyState(
              icon: Icons.insights,
              title: 'No insights yet',
              message: 'Charts appear after your first finished transcript.',
            );
          }
          final wide = MediaQuery.sizeOf(context).width >= LayoutConstants.expandedMinWidth;
          final charts = [
            _ChartCard(
              title: 'Minutes per day',
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 7, label: Text('7 d')),
                  ButtonSegment(value: 30, label: Text('30 d')),
                ],
                selected: {_days},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _days = s.first),
              ),
              child: _MinutesPerDayChart(days: _days),
            ),
            const _ChartCard(title: 'Time by folder', child: _FolderPieChart()),
            const _ChartCard(title: 'Words transcribed over time', child: _WordsLineChart()),
          ];
          return ListView(padding: const EdgeInsets.all(UiConstants.fieldGap), children: [
            Wrap(spacing: LayoutConstants.gap, runSpacing: LayoutConstants.gap, children: [
              _Kpi(label: 'Transcripts', value: '${tot.count}', icon: Icons.description_outlined),
              _Kpi(label: 'Total time', value: formatDuration(tot.durationMs), icon: Icons.schedule),
              _Kpi(label: 'Words', value: NumberFormat.compact().format(tot.words), icon: Icons.short_text),
              _Kpi(
                  label: 'Avg length',
                  value: formatDuration(tot.count == 0 ? 0 : tot.durationMs ~/ tot.count),
                  icon: Icons.timelapse),
            ]),
            const SizedBox(height: UiConstants.fieldGap),
            if (wide)
              Wrap(spacing: UiConstants.fieldGap, runSpacing: UiConstants.fieldGap, children: [
                for (final c in charts)
                  SizedBox(width: (MediaQuery.sizeOf(context).width - UiConstants.fieldGap * 3) / 2, child: c),
              ])
            else
              for (final c in charts) Padding(padding: const EdgeInsets.only(bottom: UiConstants.fieldGap), child: c),
          ]);
        },
      ),
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = (MediaQuery.sizeOf(context).width - UiConstants.fieldGap * 2 - LayoutConstants.gap) / 2;
    return SizedBox(
      width: width.clamp(140, 220),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(UiConstants.fieldGap),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(height: LayoutConstants.gap),
            Text(value, style: theme.textTheme.headlineSmall),
            Text(label, style: theme.textTheme.bodySmall),
          ]),
        ),
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(UiConstants.fieldGap),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
              ?trailing,
            ]),
            const SizedBox(height: UiConstants.fieldGap),
            SizedBox(height: LayoutConstants.chartHeight, child: child),
          ]),
        ),
      );
}

Widget _noData() => const Center(child: Text('No data for this period'));

class _MinutesPerDayChart extends ConsumerWidget {
  const _MinutesPerDayChart({required this.days});
  final int days;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(minutesPerDayProvider(days)).value ?? const [];
    final byDay = {for (final r in rows) r.day: r.minutes};
    final today = DateTime.now();
    final keyFmt = DateFormat('yyyy-MM-dd');
    final dates = [for (var i = days - 1; i >= 0; i--) today.subtract(Duration(days: i))];
    final values = [for (final d in dates) byDay[keyFmt.format(d)] ?? 0.0];
    if (values.every((v) => v == 0)) return _noData();
    final color = Theme.of(context).colorScheme.primary;
    final labelFmt = days <= 7 ? DateFormat('E') : DateFormat('d/M');
    final every = days <= 7 ? 1 : 5;

    return BarChart(BarChartData(
      gridData: const FlGridData(drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipItem: (group, _, rod, _) => BarTooltipItem(
            '${labelFmt.format(dates[group.x])}\n${formatDuration((rod.toY * 60000).round())}',
            const TextStyle(color: Colors.white),
          ),
        ),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 36,
            maxIncluded: false,
            getTitlesWidget: (v, meta) => SideTitleWidget(
              meta: meta,
              child: Text(v < 10 ? v.toStringAsFixed(1) : v.round().toString(), style: const TextStyle(fontSize: 11)),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 28,
            getTitlesWidget: (value, meta) {
              final i = value.toInt();
              if (i < 0 || i >= dates.length || i % every != 0) return const SizedBox.shrink();
              return SideTitleWidget(
                meta: meta,
                child: Text(labelFmt.format(dates[i]), style: const TextStyle(fontSize: 11)),
              );
            },
          ),
        ),
      ),
      barGroups: [
        for (var i = 0; i < values.length; i++)
          BarChartGroupData(x: i, barRods: [
            BarChartRodData(
              toY: values[i],
              color: color,
              width: days <= 7 ? 18 : 6,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ]),
      ],
    ));
  }
}

class _FolderPieChart extends ConsumerWidget {
  const _FolderPieChart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(minutesPerFolderProvider).value ?? const [];
    final total = rows.fold<double>(0, (a, r) => a + r.minutes);
    if (rows.isEmpty || total <= 0) return _noData();
    final theme = Theme.of(context);
    return Row(children: [
      Expanded(
        child: PieChart(PieChartData(
          sectionsSpace: 2,
          centerSpaceRadius: 36,
          sections: [
            for (var i = 0; i < rows.length; i++)
              PieChartSectionData(
                value: rows[i].minutes,
                color: FolderColors.of(i % FolderColors.all.length),
                radius: 56,
                title: '${(rows[i].minutes / total * 100).round()}%',
                titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
              ),
          ],
        )),
      ),
      const SizedBox(width: UiConstants.fieldGap),
      Flexible(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  CircleAvatar(radius: 6, backgroundColor: FolderColors.of(i % FolderColors.all.length)),
                  const SizedBox(width: LayoutConstants.gap),
                  Flexible(
                    child: Text('${rows[i].folder} · ${formatDuration((rows[i].minutes * 60000).round())}',
                        style: theme.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    ]);
  }
}

class _WordsLineChart extends ConsumerWidget {
  const _WordsLineChart();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(cumulativeWordsProvider).value ?? const [];
    if (rows.isEmpty) return _noData();
    final color = Theme.of(context).colorScheme.tertiary;
    final parse = DateFormat('yyyy-MM-dd');
    final fmt = DateFormat('d MMM');
    final compact = NumberFormat.compact();
    final spots = [for (var i = 0; i < rows.length; i++) FlSpot(i.toDouble(), rows[i].words.toDouble())];
    final every = (rows.length / 4).ceil().clamp(1, 1 << 20);

    return LineChart(LineChartData(
      gridData: const FlGridData(drawVerticalLine: false),
      borderData: FlBorderData(show: false),
      minY: 0,
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipItems: (spots) => [
            for (final s in spots)
              LineTooltipItem(
                '${fmt.format(parse.parse(rows[s.x.toInt()].day))}\n${compact.format(s.y)} words',
                const TextStyle(color: Colors.white),
              ),
          ],
        ),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(),
        rightTitles: const AxisTitles(),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 40,
            getTitlesWidget: (v, meta) => SideTitleWidget(
              meta: meta,
              child: Text(compact.format(v), style: const TextStyle(fontSize: 11)),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 28,
            interval: 1,
            getTitlesWidget: (v, meta) {
              final i = v.toInt();
              if (i < 0 || i >= rows.length || i % every != 0) return const SizedBox.shrink();
              return SideTitleWidget(
                meta: meta,
                child: Text(fmt.format(parse.parse(rows[i].day)), style: const TextStyle(fontSize: 11)),
              );
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          isCurved: true,
          preventCurveOverShooting: true,
          color: color,
          barWidth: 3,
          dotData: FlDotData(show: rows.length < 15),
          belowBarData: BarAreaData(show: true, color: color.withValues(alpha: 0.15)),
        ),
      ],
    ));
  }
}
