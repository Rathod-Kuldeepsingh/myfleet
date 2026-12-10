import 'invoice.dart';

class MonthlyFinancialPoint {
  final String monthKey; // YYYY-MM
  final String label; // e.g., Dec
  final double revenue;
  final double expenses;

  const MonthlyFinancialPoint({
    required this.monthKey,
    required this.label,
    required this.revenue,
    required this.expenses,
  });

  double get netProfit => revenue - expenses;
}

class VehicleFinancialSummary {
  final String vehicleId;
  final String vehicleNumber;
  final String vehicleName;
  final double revenue;
  final double expenses;
  final int invoiceCount;

  const VehicleFinancialSummary({
    required this.vehicleId,
    required this.vehicleNumber,
    required this.vehicleName,
    required this.revenue,
    required this.expenses,
    required this.invoiceCount,
  });

  double get netProfit => revenue - expenses;
}

class DashboardSummary {
  final double totalRevenue;
  final double totalExpenses;
  final int totalVehicles;
  final int totalInvoices;
  final double pendingPaymentsAmount;
  final int pendingPaymentsCount;
  final List<MonthlyFinancialPoint> monthlySeries;
  final List<VehicleFinancialSummary> vehicleEarnings;
  final List<Invoice> recentInvoices;

  const DashboardSummary({
    required this.totalRevenue,
    required this.totalExpenses,
    required this.totalVehicles,
    required this.totalInvoices,
    required this.pendingPaymentsAmount,
    required this.pendingPaymentsCount,
    required this.monthlySeries,
    required this.vehicleEarnings,
    required this.recentInvoices,
  });

  double get netProfit => totalRevenue - totalExpenses;

  static const DashboardSummary empty = DashboardSummary(
    totalRevenue: 0,
    totalExpenses: 0,
    totalVehicles: 0,
    totalInvoices: 0,
    pendingPaymentsAmount: 0,
    pendingPaymentsCount: 0,
    monthlySeries: [],
    vehicleEarnings: [],
    recentInvoices: [],
  );
}
