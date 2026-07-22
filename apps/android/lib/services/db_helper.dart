import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';
import 'diagnostic_logger.dart';

/// sqflite 本地数据库：简历、系统提示词、历史记录。
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  static const _dbName = 'greeting_assistant.db';
  static const _dbVersion = 3;

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    final stopwatch = Stopwatch()..start();
    DiagnosticLogger.instance.info('database.open.start', {
      'schema_version': _dbVersion,
    });
    return openDatabase(
      p.join(dir, _dbName),
      version: _dbVersion,
      onCreate: (database, version) async {
        DiagnosticLogger.instance.info('database.create.start', {
          'schema_version': version,
        });
        await database.execute('''
          CREATE TABLE resumes(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            content TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE templates(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            content TEXT NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE history(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            created_at INTEGER NOT NULL,
            jd_summary TEXT NOT NULL,
            resume_name TEXT NOT NULL,
            style_name TEXT NOT NULL,
            result TEXT NOT NULL,
            job_title TEXT,
            job_summary TEXT,
            company_name TEXT,
            recruiter_name TEXT,
            summary_status TEXT NOT NULL DEFAULT 'legacy'
          )
        ''');
        await _createSystemPromptsTable(database);
        DiagnosticLogger.instance.info('database.create.completed', {
          'schema_version': version,
        });
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        DiagnosticLogger.instance.info('database.upgrade.start', {
          'old_version': oldVersion,
          'new_version': newVersion,
        });
        if (oldVersion < 2) await _createSystemPromptsTable(database);
        if (oldVersion < 3) {
          await database.execute(
            'ALTER TABLE history ADD COLUMN job_title TEXT',
          );
          await database.execute(
            'ALTER TABLE history ADD COLUMN job_summary TEXT',
          );
          await database.execute(
            'ALTER TABLE history ADD COLUMN company_name TEXT',
          );
          await database.execute(
            'ALTER TABLE history ADD COLUMN recruiter_name TEXT',
          );
          await database.execute(
            "ALTER TABLE history ADD COLUMN summary_status TEXT NOT NULL DEFAULT 'legacy'",
          );
        }
        DiagnosticLogger.instance.info('database.upgrade.completed', {
          'old_version': oldVersion,
          'new_version': newVersion,
        });
      },
      onOpen: (_) {
        DiagnosticLogger.instance.info('database.open.completed', {
          'schema_version': _dbVersion,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        });
      },
    ).catchError((Object error, StackTrace stack) {
      DiagnosticLogger.instance.error(
        'database.open.failure',
        fields: {
          'schema_version': _dbVersion,
          'elapsed_ms': stopwatch.elapsedMilliseconds,
        },
        error: error,
        stackTrace: stack,
      );
      throw error;
    });
  }

  static Future<void> _createSystemPromptsTable(Database database) =>
      database.execute('''
        CREATE TABLE system_prompts(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          content TEXT NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');

  // ---------- 简历 ----------

  Future<List<Resume>> getResumes() async {
    final rows = await (await db).query('resumes', orderBy: 'updated_at DESC');
    return rows.map(Resume.fromMap).toList();
  }

  Future<int> insertResume(Resume resume) async =>
      (await db).insert('resumes', resume.toMap()..remove('id'));

  Future<int> updateResume(Resume resume) async => (await db).update(
    'resumes',
    resume.toMap()..remove('id'),
    where: 'id = ?',
    whereArgs: [resume.id],
  );

  Future<int> deleteResume(int id) async =>
      (await db).delete('resumes', where: 'id = ?', whereArgs: [id]);

  // ---------- 系统提示词 ----------

  Future<List<SystemPrompt>> getSystemPrompts() async {
    final rows = await (await db).query(
      'system_prompts',
      orderBy: 'updated_at DESC',
    );
    return rows.map(SystemPrompt.fromMap).toList();
  }

  Future<int> insertSystemPrompt(SystemPrompt prompt) async =>
      (await db).insert('system_prompts', prompt.toMap()..remove('id'));

  Future<int> updateSystemPrompt(SystemPrompt prompt) async =>
      (await db).update(
        'system_prompts',
        prompt.toMap()..remove('id'),
        where: 'id = ?',
        whereArgs: [prompt.id],
      );

  Future<int> deleteSystemPrompt(int id) async =>
      (await db).delete('system_prompts', where: 'id = ?', whereArgs: [id]);

  // ---------- 历史记录 ----------

  Future<List<HistoryRecord>> getHistory() async {
    final rows = await (await db).query('history', orderBy: 'created_at DESC');
    return rows.map(HistoryRecord.fromMap).toList();
  }

  Future<int> insertHistory(HistoryRecord record) async =>
      (await db).insert('history', record.toMap()..remove('id'));

  Future<int> updateHistoryMetadata(
    int id, {
    String? jobTitle,
    String? jobSummary,
    String? companyName,
    String? recruiterName,
    required String summaryStatus,
  }) async => (await db).update(
    'history',
    {
      'job_title': jobTitle,
      'job_summary': jobSummary,
      'company_name': companyName,
      'recruiter_name': recruiterName,
      'summary_status': summaryStatus,
    },
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<int> deleteHistory(int id) async =>
      (await db).delete('history', where: 'id = ?', whereArgs: [id]);
}
