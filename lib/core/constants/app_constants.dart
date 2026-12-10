class AppConstants {
  AppConstants._();

  static const String appName = 'QuickBill';
  static const String appTagline = 'Vehicle Billing & Fleet Management';
  static const String dbName = 'quickbill.db';
  static const int dbVersion = 2;

  static const String pdfFolderName = 'quickbill_pdfs';
  static const String archiveFolderName = 'quickbill_archives';

  // Default configurable cloud quota (500 MB default, user-adjustable)
  static const int defaultCloudQuotaBytes = 500 * 1024 * 1024;

  // Storage warning thresholds (%)
  static const double storageWarningThreshold = 0.70;
  static const double backupRecommendationThreshold = 0.85;
  static const double criticalStorageThreshold = 0.95;

  static const List<String> vehicleTypes = [
    'Sedan',
    'SUV',
    'Hatchback',
    'Tempo Traveller',
    'Mini Bus',
    'Luxury Coach',
    'Truck / Cargo',
    'Other',
  ];

  static const List<String> vehicleStatuses = [
    'Active',
    'In Trip',
    'Maintenance',
    'Inactive',
  ];

  static const List<String> dutyTypes = [
    'Local',
    'Full Day',
    'Intercity',
  ];

  static const List<String> paymentStatuses = [
    'Completed',
    'Pending',
    'Partial',
    'Cancelled',
  ];

  static const List<String> paymentMethods = [
    'Cash',
    'UPI',
    'Bank Transfer',
    'Card',
    'Corporate Credit',
  ];

  static const List<String> expenseCategories = [
    'Fuel',
    'Driver Salary',
    'Vehicle Maintenance',
    'Vehicle Repair',
    'Insurance',
    'Toll',
    'Other Expenses',
  ];
}
