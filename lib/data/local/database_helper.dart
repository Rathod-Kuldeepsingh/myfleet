import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';

class DatabaseHelper {
  Database? _database;
  final String? customPath;
  final DatabaseFactory? customFactory;

  DatabaseHelper({this.customPath, this.customFactory});

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final factory = customFactory ?? databaseFactory;
    final dbPath = customPath ?? p.join(await getDatabasesPath(), AppConstants.dbName);

    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: AppConstants.dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      await txn.execute('''
        CREATE TABLE users (
          id TEXT PRIMARY KEY,
          email TEXT NOT NULL,
          full_name TEXT NOT NULL,
          company_name TEXT,
          company_address TEXT,
          phone TEXT,
          cloud_quota_bytes INTEGER NOT NULL DEFAULT 524288000,
          auto_retention_enabled INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE vehicles (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          vehicle_number TEXT NOT NULL,
          vehicle_name TEXT NOT NULL,
          vehicle_type TEXT NOT NULL,
          model TEXT NOT NULL DEFAULT '',
          registration_date TEXT,
          insurance_details TEXT,
          status TEXT NOT NULL DEFAULT 'Active',
          sync_status TEXT NOT NULL DEFAULT 'Pending',
          is_deleted INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION
        )
      ''');

      await txn.execute('''
        CREATE TABLE drivers (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          name TEXT NOT NULL,
          phone TEXT NOT NULL DEFAULT '',
          license_number TEXT,
          vehicle_id TEXT,
          status TEXT NOT NULL DEFAULT 'Active',
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION,
          FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE SET NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE invoices (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          invoice_number TEXT NOT NULL,
          invoice_date TEXT NOT NULL,
          customer_name TEXT NOT NULL,
          customer_address TEXT NOT NULL DEFAULT '',
          booked_by TEXT,
          guest_name TEXT,
          vehicle_id TEXT,
          vehicle_number TEXT NOT NULL,
          vehicle_type TEXT NOT NULL DEFAULT 'Sedan',
          duty_type TEXT NOT NULL DEFAULT 'Local',
          trip_description TEXT NOT NULL DEFAULT '',
          start_datetime TEXT NOT NULL,
          end_datetime TEXT NOT NULL,
          starting_km REAL NOT NULL DEFAULT 0,
          closing_km REAL NOT NULL DEFAULT 0,
          total_km REAL NOT NULL DEFAULT 0,
          per_km_rate REAL NOT NULL DEFAULT 0,
          per_hour_rate REAL NOT NULL DEFAULT 0,
          local_base_fare REAL NOT NULL DEFAULT 0,
          daily_allowance REAL NOT NULL DEFAULT 0,
          office_withdrawal REAL NOT NULL DEFAULT 0,
          extra_km REAL NOT NULL DEFAULT 0,
          extra_hours REAL NOT NULL DEFAULT 0,
          extra_hour_rate REAL NOT NULL DEFAULT 0,
          toll_and_tax REAL NOT NULL DEFAULT 0,
          additional_charges REAL NOT NULL DEFAULT 0,
          total_amount REAL NOT NULL DEFAULT 0,
          payment_status TEXT NOT NULL DEFAULT 'Pending',
          payment_method TEXT NOT NULL DEFAULT 'Cash',
          pdf_path TEXT,
          pdf_size_bytes INTEGER NOT NULL DEFAULT 0,
          cloud_pdf_path TEXT,
          sync_status TEXT NOT NULL DEFAULT 'Pending',
          is_deleted INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION,
          FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE SET NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE expenses (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          vehicle_id TEXT,
          vehicle_number TEXT,
          category TEXT NOT NULL,
          amount REAL NOT NULL,
          expense_date TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          notes TEXT,
          sync_status TEXT NOT NULL DEFAULT 'Pending',
          is_deleted INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION,
          FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE SET NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE payments (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          invoice_id TEXT NOT NULL,
          amount REAL NOT NULL,
          payment_date TEXT NOT NULL,
          payment_method TEXT NOT NULL DEFAULT 'Cash',
          reference_number TEXT,
          notes TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE NO ACTION,
          FOREIGN KEY (invoice_id) REFERENCES invoices (id) ON DELETE CASCADE
        )
      ''');

      await txn.execute('''
        CREATE TABLE sync_queue (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          entity_type TEXT NOT NULL,
          entity_id TEXT NOT NULL,
          operation TEXT NOT NULL,
          payload_json TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'Pending',
          retry_count INTEGER NOT NULL DEFAULT 0,
          last_error TEXT,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      await txn.execute('''
        CREATE TABLE backup_history (
          id TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          backup_type TEXT NOT NULL,
          status TEXT NOT NULL,
          items_count INTEGER NOT NULL DEFAULT 0,
          total_bytes INTEGER NOT NULL DEFAULT 0,
          notes TEXT,
          created_at TEXT NOT NULL,
          completed_at TEXT
        )
      ''');

      // Indexes for fast per-user querying and dashboard aggregations
      await txn.execute('CREATE INDEX idx_vehicles_user ON vehicles (user_id, is_deleted)');
      await txn.execute('CREATE UNIQUE INDEX idx_vehicles_user_num ON vehicles (user_id, vehicle_number) WHERE is_deleted = 0');
      await txn.execute('CREATE INDEX idx_invoices_user_date ON invoices (user_id, invoice_date, is_deleted)');
      await txn.execute('CREATE INDEX idx_invoices_vehicle ON invoices (user_id, vehicle_id)');
      await txn.execute('CREATE INDEX idx_invoices_status ON invoices (user_id, payment_status)');
      await txn.execute('CREATE INDEX idx_invoices_sync ON invoices (user_id, sync_status)');
      await txn.execute('CREATE INDEX idx_expenses_user_date ON expenses (user_id, expense_date, is_deleted)');
      await txn.execute('CREATE INDEX idx_expenses_vehicle ON expenses (user_id, vehicle_id)');
      await txn.execute('CREATE INDEX idx_sync_queue_user_status ON sync_queue (user_id, status, created_at)');
      await txn.execute('CREATE INDEX idx_backup_history_user ON backup_history (user_id, created_at)');
    });
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 1) {
      await _onCreate(db, newVersion);
      return;
    }
    if (oldVersion < 2) {
      await db.transaction((txn) async {
        await txn.execute('ALTER TABLE users ADD COLUMN company_address TEXT');
        await txn.execute('ALTER TABLE invoices ADD COLUMN booked_by TEXT');
        await txn.execute("ALTER TABLE invoices ADD COLUMN duty_type TEXT NOT NULL DEFAULT 'Local'");
        await txn.execute("ALTER TABLE invoices ADD COLUMN trip_description TEXT NOT NULL DEFAULT ''");
        await txn.execute('ALTER TABLE invoices ADD COLUMN starting_km REAL NOT NULL DEFAULT 0');
        await txn.execute('ALTER TABLE invoices ADD COLUMN closing_km REAL NOT NULL DEFAULT 0');
        await txn.execute('ALTER TABLE invoices ADD COLUMN local_base_fare REAL NOT NULL DEFAULT 0');
        await txn.execute('ALTER TABLE invoices ADD COLUMN daily_allowance REAL NOT NULL DEFAULT 0');
        await txn.execute('ALTER TABLE invoices ADD COLUMN office_withdrawal REAL NOT NULL DEFAULT 0');
        await txn.execute('ALTER TABLE invoices ADD COLUMN extra_hours REAL NOT NULL DEFAULT 0');
        await txn.execute('ALTER TABLE invoices ADD COLUMN extra_hour_rate REAL NOT NULL DEFAULT 0');
      });
    }
  }

  Future<T> runInTransaction<T>(Future<T> Function(Transaction txn) action) async {
    final db = await database;
    return db.transaction(action);
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
