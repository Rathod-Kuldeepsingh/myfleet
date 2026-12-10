enum DashboardFilterPreset {
  thisMonth('This Month'),
  lastMonth('Last Month'),
  last3Months('Last 3 Months'),
  last6Months('Last 6 Months'),
  custom('Custom Range');

  final String label;
  const DashboardFilterPreset(this.label);
}

class DateRangeFilter {
  final DashboardFilterPreset preset;
  final DateTime start;
  final DateTime end;

  const DateRangeFilter({
    required this.preset,
    required this.start,
    required this.end,
  });

  factory DateRangeFilter.fromPreset(
    DashboardFilterPreset preset, {
    DateTime? now,
    DateTime? customStart,
    DateTime? customEnd,
  }) {
    final ref = now ?? DateTime.now();
    switch (preset) {
      case DashboardFilterPreset.thisMonth:
        final start = DateTime(ref.year, ref.month, 1);
        final end = DateTime(ref.year, ref.month + 1, 0, 23, 59, 59, 999);
        return DateRangeFilter(preset: preset, start: start, end: end);
      case DashboardFilterPreset.lastMonth:
        final start = DateTime(ref.year, ref.month - 1, 1);
        final end = DateTime(ref.year, ref.month, 0, 23, 59, 59, 999);
        return DateRangeFilter(preset: preset, start: start, end: end);
      case DashboardFilterPreset.last3Months:
        final start = DateTime(ref.year, ref.month - 2, 1);
        final end = DateTime(ref.year, ref.month + 1, 0, 23, 59, 59, 999);
        return DateRangeFilter(preset: preset, start: start, end: end);
      case DashboardFilterPreset.last6Months:
        final start = DateTime(ref.year, ref.month - 5, 1);
        final end = DateTime(ref.year, ref.month + 1, 0, 23, 59, 59, 999);
        return DateRangeFilter(preset: preset, start: start, end: end);
      case DashboardFilterPreset.custom:
        final start = customStart ?? DateTime(ref.year, ref.month, 1);
        final endRaw = customEnd ?? ref;
        final end = DateTime(
          endRaw.year,
          endRaw.month,
          endRaw.day,
          23,
          59,
          59,
          999,
        );
        return DateRangeFilter(preset: preset, start: start, end: end);
    }
  }
}
