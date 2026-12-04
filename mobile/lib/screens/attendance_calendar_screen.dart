import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme/app_theme.dart';
import '../providers/attendance_provider.dart';

class AttendanceCalendarScreen extends ConsumerStatefulWidget {
  const AttendanceCalendarScreen({super.key});

  @override
  ConsumerState<AttendanceCalendarScreen> createState() =>
      _AttendanceCalendarScreenState();
}

class _AttendanceCalendarScreenState
    extends ConsumerState<AttendanceCalendarScreen> {
  late DateTime _visibleMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    Future.microtask(_load);
  }

  String get _monthParam =>
      '${_visibleMonth.year}-${_visibleMonth.month.toString().padLeft(2, '0')}';

  Future<void> _load() async {
    await ref.read(attendanceProvider.notifier).loadMonth(_monthParam);
  }

  void _changeMonth(int delta) {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + delta);
    });
    _load();
  }

  Color _statusColor(String? status) {
    switch (status) {
      case 'PRESENT':
        return AppColors.success;
      case 'ABSENT':
        return AppColors.error;
      case 'LEAVE':
        return Colors.amber.shade700;
      case 'HALF_DAY':
        return Colors.blue;
      default:
        return Colors.grey.shade300;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(attendanceProvider);
    final byDate = {for (final r in state.monthlyRecords) r.dateKey: r.status};
    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;

    return Scaffold(
      appBar: AppBar(title: const Text('My Attendance')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => _changeMonth(-1),
                  ),
                  Text(
                    _monthParam,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () => _changeMonth(1),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _LegendChip(
                    label: 'Present: ${state.monthlySummary['PRESENT'] ?? 0}',
                    color: AppColors.success,
                  ),
                  _LegendChip(
                    label: 'Absent: ${state.monthlySummary['ABSENT'] ?? 0}',
                    color: AppColors.error,
                  ),
                  _LegendChip(
                    label: 'Leave: ${state.monthlySummary['LEAVE'] ?? 0}',
                    color: Colors.amber.shade700,
                  ),
                  _LegendChip(
                    label: 'Half-Day: ${state.monthlySummary['HALF_DAY'] ?? 0}',
                    color: Colors.blue,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: state.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: daysInMonth,
                      itemBuilder: (_, index) {
                        final day = index + 1;
                        final key =
                            '$_monthParam-${day.toString().padLeft(2, '0')}';
                        final status = byDate[key];
                        final color = _statusColor(status);
                        final hasRecord = status != null;

                        return Container(
                          decoration: BoxDecoration(
                            color: hasRecord
                                ? color.withValues(alpha: 0.18)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: hasRecord ? color : Colors.grey.shade300,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$day',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color:
                                  hasRecord ? color : AppColors.secondaryText,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
