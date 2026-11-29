import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Banco SQLite do app. Cada bloco novo que precisa de tabela aumenta a
/// versão e cria a tabela também no onUpgrade.
///
/// Versão 1: users e app_settings (Bloco 2).
/// Versão 2: routine_items (Bloco 3).
/// Versão 3: coluna status em routine_items, measurements e water_logs (Bloco 4).
/// Versão 4: appointments e appointment_reminders (Bloco 5).
/// Versão 5: notifications (Bloco 6).
/// Versão 6: coluna remote_code em routine_items (código do lembrete na API).
/// Versão 7: coluna remote_id em appointments, water_logs e measurements (id do
///           registro na API, usado para sincronizar e como cache offline).
///
/// Versão 8: emergency_contacts (contatos de emergência, com cache da API).
///
/// A versão 6 junta as duas mudanças de forma que funciona em qualquer ponto de
/// partida (banco na versão 4 ou na 5, com ou sem a tabela de notificações).
class AppDatabase {
  static const String _databaseName = 'elo_vital.db';
  static const int _databaseVersion = 8;

  Database? _database;

  Future<Database> get database async {
    return _database ??= await _open();
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), _databaseName);

    return openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Instalação nova: cria direto o esquema mais recente.
  Future<void> _onCreate(Database db, int version) async {
    await _createUsersTable(db);
    await _createSettingsTable(db);
    await _createRoutineTable(db);
    await _createMeasurementsTable(db);
    await _createWaterLogsTable(db);
    await _createAppointmentsTables(db);
    await _createNotificationsTable(db);
    await _createEmergencyContactsTable(db);
  }

  /// Atualização de quem já tinha o app instalado.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createRoutineTableV2(db);
    }
    if (oldVersion < 3) {
      await db.execute(
        "ALTER TABLE routine_items ADD COLUMN status TEXT NOT NULL DEFAULT 'pending'",
      );
      await db.execute(
        "UPDATE routine_items SET status = 'done' WHERE is_done = 1",
      );
      await _createMeasurementsTable(db);
      await _createWaterLogsTable(db);
    }
    if (oldVersion < 4) {
      await _createAppointmentsTables(db);
    }
    if (oldVersion < 6) {
      // Os dois passos são seguros de repetir: um banco na versão 5 pode ter
      // vindo do Bloco 6 (tem notifications, sem remote_code) ou do patch da
      // API (tem remote_code, sem notifications).
      await _createNotificationsTable(db);
      await _addColumnIfMissing(db, 'routine_items', 'remote_code', 'TEXT');
    }
    if (oldVersion < 7) {
      await _addColumnIfMissing(db, 'appointments', 'remote_id', 'INTEGER');
      await _addColumnIfMissing(db, 'water_logs', 'remote_id', 'INTEGER');
      await _addColumnIfMissing(db, 'measurements', 'remote_id', 'INTEGER');
    }
    if (oldVersion < 8) {
      await _createEmergencyContactsTable(db);
    }
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    if (columns.any((row) => row['name'] == column)) return;

    await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }

  Future<void> _createUsersTable(Database db) {
    return db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL,
        birth_date TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createSettingsTable(Database db) {
    return db.execute('''
      CREATE TABLE app_settings (
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT NOT NULL
      )
    ''');
  }

  /// Esquema atual da rotina (com status).
  Future<void> _createRoutineTable(Database db) {
    return db.execute('''
      CREATE TABLE routine_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        subtitle TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'pending',
        remote_code TEXT
      )
    ''');
  }

  /// Esquema da versão 2 (sem status), usado só no caminho de atualização.
  Future<void> _createRoutineTableV2(Database db) {
    return db.execute('''
      CREATE TABLE routine_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        subtitle TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _createMeasurementsTable(Database db) {
    return db.execute('''
      CREATE TABLE measurements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        systolic INTEGER,
        diastolic INTEGER,
        glucose INTEGER,
        glucose_moment TEXT,
        measured_at TEXT NOT NULL,
        remote_id INTEGER
      )
    ''');
  }

  Future<void> _createWaterLogsTable(Database db) {
    return db.execute('''
      CREATE TABLE water_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        amount_ml INTEGER NOT NULL,
        logged_at TEXT NOT NULL,
        remote_id INTEGER
      )
    ''');
  }

  Future<void> _createAppointmentsTables(Database db) async {
    await db.execute('''
      CREATE TABLE appointments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        specialty TEXT NOT NULL,
        doctor_name TEXT,
        scheduled_at TEXT NOT NULL,
        location TEXT,
        preparation TEXT,
        status TEXT NOT NULL DEFAULT 'scheduled',
        post_notes TEXT,
        origin_appointment_id INTEGER,
        remote_id INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE appointment_reminders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        appointment_id INTEGER NOT NULL,
        minutes_before INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createEmergencyContactsTable(Database db) {
    return db.execute('''
      CREATE TABLE IF NOT EXISTS emergency_contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        phone TEXT NOT NULL,
        relationship TEXT,
        remote_id INTEGER
      )
    ''');
  }

  Future<void> _createNotificationsTable(Database db) {
    return db.execute('''
      CREATE TABLE IF NOT EXISTS notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        message_id TEXT,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        received_at TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        reference_id INTEGER
      )
    ''');
  }
}
