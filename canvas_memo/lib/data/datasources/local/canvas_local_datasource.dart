import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../domain/entities/canvas_entity.dart';
import '../../../domain/entities/node_entity.dart';
import '../../../domain/entities/connection_entity.dart';
import '../../../domain/entities/enums.dart';

class CanvasLocalDataSource {
  static final CanvasLocalDataSource _instance = CanvasLocalDataSource._internal();
  static Database? _database;

  // Key prefix for SharedPreferences on Web
  static const String _webKeyPrefix = 'canvas_memo_';

  CanvasLocalDataSource._internal();

  factory CanvasLocalDataSource() => _instance;

  Future<Database?> get database async {
    if (kIsWeb) return null;
    if (_database != null) return _database!;
    try {
      _database = await _initDatabase();
      return _database!;
    } catch (e) {
      debugPrint('SQLite initialization failed: $e');
      return null;
    }
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'canvas_memo_app.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Canvases table
    await db.execute('''
      CREATE TABLE canvases(
        id TEXT PRIMARY KEY,
        name TEXT,
        created_at TEXT,
        updated_at TEXT,
        offset_x REAL,
        offset_y REAL,
        zoom REAL
      )
    ''');

    // 2. Nodes table
    await db.execute('''
      CREATE TABLE nodes(
        id TEXT PRIMARY KEY,
        canvas_id TEXT,
        type TEXT,
        x REAL,
        y REAL,
        width REAL,
        height REAL,
        content TEXT,
        color TEXT,
        tags TEXT,
        FOREIGN KEY (canvas_id) REFERENCES canvases (id) ON DELETE CASCADE
      )
    ''');

    // 3. Connections table
    await db.execute('''
      CREATE TABLE connections(
        id TEXT PRIMARY KEY,
        canvas_id TEXT,
        from_node_id TEXT,
        to_node_id TEXT,
        style TEXT,
        color TEXT,
        FOREIGN KEY (canvas_id) REFERENCES canvases (id) ON DELETE CASCADE
      )
    ''');
  }

  // --- CRUD Operations ---

  Future<void> saveCanvas(CanvasEntity canvas) async {
    return saveCanvasWithId(canvas.id, canvas);
  }

  Future<void> saveCanvasWithId(String storageId, CanvasEntity canvas) async {
    if (kIsWeb) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final jsonMap = canvas.toJson();
        final data = jsonEncode(jsonMap);
        await prefs.setString('${_webKeyPrefix}$storageId', data);
        debugPrint('COMMIT SUCCESS: Canvas $storageId (Nodes: ${canvas.nodes.length}) -> SharedPreferences (${data.length} bytes)');
      } catch (e) {
        debugPrint('CRITICAL ERROR: Web persistence failure: $e');
        rethrow;
      }
      return;
    }

    final db = await database;
    if (db == null) return;

    // Use storageId for DB operation if necessary, but for now we follow the same pattern
    await db.transaction((txn) async {
      // Save Canvas
      await txn.insert(
        'canvases',
        {
          'id': storageId,
          'name': canvas.name,
          'created_at': canvas.createdAt.toIso8601String(),
          'updated_at': canvas.updatedAt.toIso8601String(),
          'offset_x': canvas.offsetX,
          'offset_y': canvas.offsetY,
          'zoom': canvas.zoomLevel,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      // Save Nodes
      await txn.delete('nodes', where: 'canvas_id = ?', whereArgs: [storageId]);
      for (var node in canvas.nodes) {
        await txn.insert('nodes', {
          'id': node.id,
          'canvas_id': storageId,
          'type': node.type.name,
          'x': node.x,
          'y': node.y,
          'width': node.width,
          'height': node.height,
          'content': node.content,
          'color': node.color,
          'tags': jsonEncode(node.tags),
        });
      }

      // Save Connections
      await txn.delete('connections', where: 'canvas_id = ?', whereArgs: [storageId]);
      for (var conn in canvas.connections) {
        await txn.insert('connections', {
          'id': conn.id,
          'canvas_id': storageId,
          'from_node_id': conn.fromNodeId,
          'to_node_id': conn.toNodeId,
          'style': conn.style.name,
          'color': conn.color,
        });
      }
    });
  }

  Future<CanvasEntity?> getCanvas(String id) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final data = prefs.getString('${_webKeyPrefix}$id');
      if (data == null) return null;
      return CanvasEntity.fromJson(jsonDecode(data));
    }

    final db = await database;
    if (db == null) return null;

    final canvasMaps = await db.query('canvases', where: 'id = ?', whereArgs: [id]);
    if (canvasMaps.isEmpty) return null;

    final nodeMaps = await db.query('nodes', where: 'canvas_id = ?', whereArgs: [id]);
    final connectionMaps = await db.query('connections', where: 'canvas_id = ?', whereArgs: [id]);

    final nodes = nodeMaps.map((m) {
      return NodeEntity(
        id: m['id'] as String,
        canvasId: m['canvas_id'] as String,
        type: NodeType.values.firstWhere((e) => e.name == m['type']),
        x: (m['x'] as num).toDouble(),
        y: (m['y'] as num).toDouble(),
        width: (m['width'] as num).toDouble(),
        height: (m['height'] as num).toDouble(),
        content: m['content'] as String,
        color: m['color'] as String?,
        tags: m['tags'] != null ? List<String>.from(jsonDecode(m['tags'] as String)) : [],
      );
    }).toList();

    final connections = connectionMaps.map((m) {
      return ConnectionEntity(
        id: m['id'] as String,
        canvasId: m['canvas_id'] as String,
        fromNodeId: m['from_node_id'] as String,
        toNodeId: m['to_node_id'] as String,
        style: ConnectionStyle.values.firstWhere((e) => e.name == m['style']),
        color: m['color'] as String?,
      );
    }).toList();

    final canvasMap = canvasMaps.first;
    return CanvasEntity(
      id: canvasMap['id'] as String,
      name: canvasMap['name'] as String,
      createdAt: DateTime.parse(canvasMap['created_at'] as String),
      updatedAt: DateTime.parse(canvasMap['updated_at'] as String),
      offsetX: (canvasMap['offset_x'] as num).toDouble(),
      offsetY: (canvasMap['offset_y'] as num).toDouble(),
      zoomLevel: (canvasMap['zoom'] as num).toDouble(),
      nodes: nodes,
      connections: connections,
    );
  }

  Future<List<CanvasEntity>> getAllCanvases() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith(_webKeyPrefix));
      final list = <CanvasEntity>[];
      for (final key in keys) {
        final data = prefs.getString(key);
        if (data != null) {
          list.add(CanvasEntity.fromJson(jsonDecode(data)));
        }
      }
      return list;
    }

    final db = await database;
    if (db == null) return [];

    final maps = await db.query('canvases');
    List<CanvasEntity> list = [];
    for (var m in maps) {
      final canvas = await getCanvas(m['id'] as String);
      if (canvas != null) {
        list.add(canvas);
      }
    }
    return list;
  }

  Future<void> deleteCanvas(String id) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('${_webKeyPrefix}$id');
      return;
    }

    final db = await database;
    if (db == null) return;
    await db.delete('canvases', where: 'id = ?', whereArgs: [id]);
  }
}
