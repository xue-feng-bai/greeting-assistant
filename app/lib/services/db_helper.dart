import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// sqflite 本地数据库：简历、自定义模板、历史记录。
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  static const _dbName = 'greeting_assistant.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, _dbName),
      version: _dbVersion,
      onCreate: (database, version) async {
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
            result TEXT NOT NULL
          )
        ''');
      },
    );
  }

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

  // ---------- 自定义模板 ----------

  Future<List<StyleTemplate>> getTemplates() async {
    final rows = await (await db).query('templates', orderBy: 'updated_at DESC');
    return rows.map(StyleTemplate.fromMap).toList();
  }

  Future<int> insertTemplate(StyleTemplate template) async =>
      (await db).insert('templates', template.toMap()..remove('id'));

  Future<int> updateTemplate(StyleTemplate template) async => (await db).update(
        'templates',
        template.toMap()..remove('id'),
        where: 'id = ?',
        whereArgs: [template.id],
      );

  Future<int> deleteTemplate(int id) async =>
      (await db).delete('templates', where: 'id = ?', whereArgs: [id]);

  // ---------- 历史记录 ----------

  Future<List<HistoryRecord>> getHistory() async {
    final rows = await (await db).query('history', orderBy: 'created_at DESC');
    return rows.map(HistoryRecord.fromMap).toList();
  }

  Future<int> insertHistory(HistoryRecord record) async =>
      (await db).insert('history', record.toMap()..remove('id'));

  Future<int> deleteHistory(int id) async =>
      (await db).delete('history', where: 'id = ?', whereArgs: [id]);
}
