import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../domain/entities/canvas_entity.dart';
import '../../domain/entities/node_entity.dart';
import '../../domain/entities/connection_entity.dart';
import '../../domain/entities/enums.dart';
import '../../data/datasources/local/canvas_local_datasource.dart';
import '../../data/datasources/remote/firebase_canvas_datasource.dart';
import '../../services/storage/storage_service.dart';
import '../../core/constants/templates.dart';
import '../../services/canvas/canvas_history_manager.dart';
import '../../core/globals.dart';
import 'auth_notifier.dart';

final canvasProvider = StateNotifierProvider<CanvasNotifier, AsyncValue<CanvasEntity>>((ref) {
  final user = ref.watch(authNotifierProvider).value;
  return CanvasNotifier(user);
});

class CanvasNotifier extends StateNotifier<AsyncValue<CanvasEntity>> {
  final CanvasLocalDataSource _localDataSource = CanvasLocalDataSource();
  final FirebaseCanvasDataSource _remoteDataSource = FirebaseCanvasDataSource();
  final StorageService _storageService = StorageService();
  final _uuid = const Uuid();
  final _historyManager = CanvasHistoryManager(maxHistory: 20);
  final User? _user;
  Timer? _debounceTimer;

  CanvasNotifier(this._user) : super(const AsyncValue.loading()) {
    _loadInitialCanvas();
  }

  String get _localCanvasKey => _user != null ? 'canvas_${_user!.uid}' : 'canvas_guest';

  Future<void> _loadInitialCanvas() async {
    try {
      CanvasEntity? remoteCanvas;
      CanvasEntity? localCanvas;
      
      // 1. Load Local first (Using User-specific key for session persistence)
      debugPrint('Sync: Loading local data with key: $_localCanvasKey');
      localCanvas = await _localDataSource.getCanvas(_localCanvasKey);
      
      // Migration: If no user-specific data, try legacy key 'default_canvas'
      if (localCanvas == null && _user != null) {
        debugPrint('Sync: No user-specific local data. Trying legacy migration from default_canvas...');
        localCanvas = await _localDataSource.getCanvas('default_canvas');
      }
      
      // 2. Load Remote if logged in
      if (_user != null) {
        try {
          debugPrint('Sync: Searching for ANY canvas for UID: ${_user!.uid}');
          final allCanvases = await _remoteDataSource.getAllCanvases(_user!.uid);
          
          if (allCanvases.isNotEmpty) {
            // Sort by most recent update to retrieve the "Global Golden" data
            allCanvases.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
            remoteCanvas = allCanvases.first;
            debugPrint('Sync: Cloud data FOUND (Deep Search). Count: ${allCanvases.length}, BestMatch: ${remoteCanvas.id}');
          } else {
            debugPrint('Sync: Cloud check completed - No canvases found in whole collection.');
            scaffoldMessengerKey.currentState?.showSnackBar(
              const SnackBar(
                content: Text('클라우드에 저장된 자료를 찾을 수 없습니다. (새로운 작업 공간입니다)'),
                backgroundColor: Colors.grey,
              ),
            );
          }
        } catch (e) {
          debugPrint('Sync ERROR: Remote load failed with exception: $e');
          // Show RED snackbar for diagnostic feedback
          scaffoldMessengerKey.currentState?.showSnackBar(
            SnackBar(
              content: Text('클라우드 복구 실패: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 4),
              action: SnackBarAction(label: '재시도', onPressed: _loadInitialCanvas, textColor: Colors.white),
            ),
          );
        }
      }
      
      // 3. Resolve conflict by choosing the best quality and most recent data
      CanvasEntity? canvas;
      if (localCanvas != null && remoteCanvas != null) {
        final int localQuality = _calculateCanvasQuality(localCanvas);
        final int remoteQuality = _calculateCanvasQuality(remoteCanvas);
        
        debugPrint('Sync: Quality Scores -> Local: $localQuality, Remote: $remoteQuality');

        if (localQuality > remoteQuality) {
          canvas = localCanvas;
          debugPrint('Sync: Local has better quality data. Using Local.');
        } else if (remoteQuality > localQuality) {
          canvas = remoteCanvas;
          debugPrint('Sync: Remote has better quality (Golden Data). Using Remote.');
        } else if (!remoteCanvas.updatedAt.isAfter(localCanvas.updatedAt)) {
          canvas = localCanvas;
          debugPrint('Sync: Quality equal. Local is newer/equal (${localCanvas.updatedAt}).');
        } else {
          canvas = remoteCanvas;
          debugPrint('Sync: Quality equal. Remote is newer (${remoteCanvas.updatedAt}).');
        }
      } else {
        canvas = localCanvas ?? remoteCanvas;
        debugPrint('Sync: Only one source found (LocalExists: ${localCanvas != null}, RemoteExists: ${remoteCanvas != null})');
      }
      
      // 3.5. Ensure synchronization and key consistency
      if (canvas != null) {
        debugPrint('Sync: Normalizing local storage for key: $_localCanvasKey');
        await _localDataSource.saveCanvasWithId(_localCanvasKey, canvas);
        if (canvas == remoteCanvas && localCanvas != canvas) {
          debugPrint('Sync: Overwriting Local with Remote Golden data to ensure persistence.');
        }
      }

      // 4. Create default if absolutely nothing found
      if (canvas == null) {
        debugPrint('Sync: No data found anywhere. Creating fresh workspace.');
        canvas = CanvasEntity(
          id: 'default_canvas',
          name: 'My Workspace',
          createdAt: DateTime.now(),
          updatedAt: DateTime(2000), 
          nodes: [],
        );
      }
      
      // 4.5. Clean up "stuck" sync flags from previous sessions
      final cleanedNodes = canvas.nodes.map((node) {
        if (node.metadata.containsKey('isSyncing')) {
          final newMetadata = Map<String, dynamic>.from(node.metadata);
          newMetadata['isSyncing'] = false;
          return node.copyWith(metadata: newMetadata);
        }
        return node;
      }).toList();
      canvas = canvas.copyWith(nodes: cleanedNodes);
      
      state = AsyncValue.data(canvas);

      // Provide visual feedback for successful cloud recovery
      if (remoteCanvas != null && canvas == remoteCanvas && _user != null) {
        debugPrint('Sync: Cloud Recovery SUCCESS UI Feedback.');
        scaffoldMessengerKey.currentState?.showSnackBar(
          const SnackBar(
            content: Text('클라우드 자료가 성공적으로 복구되었습니다.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }

      debugPrint('Sync: Load completed. Nodes: ${canvas.nodes.length}');
    } catch (e, stack) {
      debugPrint('Sync Error: $e');
      state = AsyncValue.error(e, stack);
    }
  }

  int _calculateCanvasQuality(CanvasEntity canvas) {
    int score = 0;
    for (var node in canvas.nodes) {
      if (node.type == NodeType.image) {
        if (node.content.startsWith('http')) {
          score += 1000; // Permanent URL is Golden
        } else if (node.content.startsWith('blob:')) {
          score -= 5000; // Transient Blob is Malformed for a fresh session
        }
      } else if (node.content.isNotEmpty) {
        score += 10; // Any content is good
      }
    }
    return score;
  }

  Future<void> _saveCanvas(CanvasEntity canvas) async {
    debugPrint('SAVE_TRACE: Starting commit for canvas (${canvas.id}). Nodes: ${canvas.nodes.length}');
    try {
      await _localDataSource.saveCanvasWithId(_localCanvasKey, canvas);
      if (_user != null) {
        await _remoteDataSource.saveCanvas(_user!.uid, canvas);
      }
    } catch (e) {
      debugPrint('SAVE_TRACE ERROR: Global save failed: $e');
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _saveToHistory() {
    state.whenData((canvas) {
      _historyManager.push(canvas);
    });
  }

  Future<void> undo() async {
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final prevState = _historyManager.undo(currentCanvas);
    if (prevState != null) {
      state = AsyncValue.data(prevState);
      await _saveCanvas(prevState);
    }
  }

  Future<void> redo() async {
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final nextState = _historyManager.redo(currentCanvas);
    if (nextState != null) {
      state = AsyncValue.data(nextState);
      await _saveCanvas(nextState);
    }
  }

  Future<void> addNode(NodeType type, double x, double y) async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final newNode = NodeEntity(
      id: _uuid.v4(),
      canvasId: currentCanvas.id,
      type: type,
      x: x,
      y: y,
      width: 150,
      height: 100,
      content: type == NodeType.text ? 'New Note' : '',
      color: '#FFF59D',
    );

    final updatedCanvas = currentCanvas.copyWith(
      nodes: [...currentCanvas.nodes, newNode],
      updatedAt: DateTime.now(),
    );

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  void _removeSyncingFlag(String nodeId) {
    final currentCanvas = state.value;
    if (currentCanvas == null) return;
    
    final node = currentCanvas.nodes.firstWhere((n) => n.id == nodeId);
    final newMetadata = Map<String, dynamic>.from(node.metadata);
    newMetadata['isSyncing'] = false;
    
    final updatedNode = node.copyWith(metadata: newMetadata);
    final updatedNodes = currentCanvas.nodes.map((n) => n.id == nodeId ? updatedNode : n).toList();
    final updatedCanvas = currentCanvas.copyWith(nodes: updatedNodes, updatedAt: DateTime.now());
    state = AsyncValue.data(updatedCanvas);
  }

  Future<void> updateNode(NodeEntity updatedNode) async {
    debugPrint('SAVE_TRACE: updateNode entry for node ${updatedNode.id}');
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    // 1. Immediate UI update (especially for local blob images)
    // Add isSyncing flag if a background upload is starting
    final bool willUpload = updatedNode.type == NodeType.image && 
        _user != null && 
        updatedNode.content.isNotEmpty && 
        !updatedNode.content.startsWith('http');

    NodeEntity intermediateNode = updatedNode;
    if (willUpload) {
      final newMetadata = Map<String, dynamic>.from(updatedNode.metadata);
      newMetadata['isSyncing'] = true;
      intermediateNode = updatedNode.copyWith(metadata: newMetadata);
    }

    final initialNodes = currentCanvas.nodes.map((n) => n.id == intermediateNode.id ? intermediateNode : n).toList();
    final initialCanvas = currentCanvas.copyWith(nodes: initialNodes, updatedAt: DateTime.now());
    state = AsyncValue.data(initialCanvas);
    await _saveCanvas(initialCanvas);

    // 2. Background Upload
    if (willUpload) {
      debugPrint('SAVE_TRACE: Non-persistent image detected. Starting background upload...');
      try {
        final downloadUrl = await _storageService.uploadImage(_user!.uid, updatedNode.content);
        
        if (downloadUrl != null) {
          debugPrint('SAVE_TRACE: Background upload success! Updating node to permanent URL.');
          final newMetadata = Map<String, dynamic>.from(updatedNode.metadata);
          newMetadata['isSyncing'] = false;
          final persistentNode = updatedNode.copyWith(content: downloadUrl, metadata: newMetadata);
          
          final latestCanvas = state.value;
          if (latestCanvas != null) {
            final latestNodes = latestCanvas.nodes.map((n) => n.id == persistentNode.id ? persistentNode : n).toList();
            final finalCanvas = latestCanvas.copyWith(nodes: latestNodes, updatedAt: DateTime.now());
            state = AsyncValue.data(finalCanvas);
            await _saveCanvas(finalCanvas);
          }
        } else {
          debugPrint('SAVE_TRACE ERROR: Background upload returned null.');
          // Remove syncing flag on error
          _removeSyncingFlag(updatedNode.id);
          scaffoldMessengerKey.currentState?.showSnackBar(
            const SnackBar(
              content: Text('이미지 서버 업로드에 실패했습니다. (새로고침 시 이미지가 사라질 수 있습니다.)'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } catch (e) {
        debugPrint('SAVE_TRACE ERROR: Background upload exception: $e');
        _removeSyncingFlag(updatedNode.id);
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text('업로드 중 오류 발생: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }

    // The group movement logic has been moved to moveNodes 
    // to avoid redundant updates and 'double movement' bugs.
  }

  void startHistoryTransaction() {
    _saveToHistory();
  }

  Future<void> finalizeMovement() async {
    final currentCanvas = state.value;
    if (currentCanvas != null) {
      await _saveCanvas(currentCanvas);
    }
  }

  void moveNodes(List<String> nodeIds, double dx, double dy) {
    final currentCanvas = state.value;
    if (currentCanvas == null || nodeIds.isEmpty) return;

    // 1. Identify all nodes to move (including children of moved groups)
    final Set<String> allIdsToMove = Set.from(nodeIds);
    for (final id in nodeIds) {
      try {
        final node = currentCanvas.nodes.firstWhere((n) => n.id == id);
        if (node.type == NodeType.group) {
          final childIds = List<String>.from(node.metadata['childIds'] ?? []);
          allIdsToMove.addAll(childIds);
        }
      } catch (_) {}
    }

    // 2. Perform movement efficiently in-memory
    final updatedNodes = currentCanvas.nodes.map((n) {
      if (allIdsToMove.contains(n.id)) {
        return n.copyWith(x: n.x + dx, y: n.y + dy);
      }
      return n;
    }).toList();

    // 3. Update state only (NO _saveCanvas during drag for performance)
    state = AsyncValue.data(currentCanvas.copyWith(
      nodes: updatedNodes,
      updatedAt: DateTime.now(),
    ));
  }

  Future<void> groupSelectedNodes(Set<String> selectedIds) async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null || selectedIds.length < 2) return;

    final nodesToGroup = currentCanvas.nodes.where((n) => selectedIds.contains(n.id)).toList();
    
    double minX = nodesToGroup.map((n) => n.x).reduce((a, b) => a < b ? a : b);
    double minY = nodesToGroup.map((n) => n.y).reduce((a, b) => a < b ? a : b);
    double maxX = nodesToGroup.map((n) => n.x + n.width).reduce((a, b) => a > b ? a : b);
    double maxY = nodesToGroup.map((n) => n.y + n.height).reduce((a, b) => a > b ? a : b);

    final groupNode = NodeEntity(
      id: _uuid.v4(),
      canvasId: currentCanvas.id,
      type: NodeType.group,
      x: minX - 20,
      y: minY - 40,
      width: maxX - minX + 40,
      height: maxY - minY + 60,
      content: 'Group',
      metadata: {'childIds': selectedIds.toList()},
    );

    final updatedCanvas = currentCanvas.copyWith(
      nodes: [...currentCanvas.nodes, groupNode],
      updatedAt: DateTime.now(),
    );

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  Future<void> ungroupNodes(String groupId) async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final updatedNodes = currentCanvas.nodes.where((n) => n.id != groupId).toList();
    final updatedCanvas = currentCanvas.copyWith(nodes: updatedNodes, updatedAt: DateTime.now());

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  Future<void> addConnection(String fromId, String toId) async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final newConnection = ConnectionEntity(
      id: _uuid.v4(),
      canvasId: currentCanvas.id,
      fromNodeId: fromId,
      toNodeId: toId,
    );

    final updatedCanvas = currentCanvas.copyWith(
      connections: [...currentCanvas.connections, newConnection],
      updatedAt: DateTime.now(),
    );

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  Future<void> deleteNode(String nodeId) async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final updatedNodes = currentCanvas.nodes.where((n) => n.id != nodeId).toList();
    final updatedConnections = currentCanvas.connections
        .where((c) => c.fromNodeId != nodeId && c.toNodeId != nodeId)
        .toList();

    final updatedCanvas = currentCanvas.copyWith(
      nodes: updatedNodes,
      connections: updatedConnections,
      updatedAt: DateTime.now(),
    );

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  Future<void> cycleLastConnectionStyle() async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null || currentCanvas.connections.isEmpty) return;

    final lastConn = currentCanvas.connections.last;
    final nextStyle = ConnectionStyle.values[
      (lastConn.style.index + 1) % ConnectionStyle.values.length
    ];

    final updatedConnections = List<ConnectionEntity>.from(currentCanvas.connections);
    updatedConnections[updatedConnections.length - 1] = lastConn.copyWith(style: nextStyle);

    final updatedCanvas = currentCanvas.copyWith(
      connections: updatedConnections,
      updatedAt: DateTime.now(),
    );

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  Future<void> applyTemplate(TemplateType type, double centerX, double centerY) async {
    _saveToHistory();
    final currentCanvas = state.value;
    if (currentCanvas == null) return;

    final template = canvasTemplates[type];
    if (template == null) return;

    final Map<String, String> idMap = {};
    final List<NodeEntity> newNodes = [];

    for (final def in template.nodes) {
      final nodeId = _uuid.v4();
      idMap[def.id] = nodeId;
      newNodes.add(NodeEntity(
        id: nodeId,
        canvasId: currentCanvas.id,
        type: def.type,
        x: centerX + def.relativeX,
        y: centerY + def.relativeY,
        width: 150,
        height: 100,
        content: def.content,
        color: def.color ?? '#FFF59D',
      ));
    }

    final List<ConnectionEntity> newConnections = [];
    for (final def in template.connections) {
      if (idMap.containsKey(def.fromId) && idMap.containsKey(def.toId)) {
        newConnections.add(ConnectionEntity(
          id: _uuid.v4(),
          canvasId: currentCanvas.id,
          fromNodeId: idMap[def.fromId]!,
          toNodeId: idMap[def.toId]!,
          style: def.style,
        ));
      }
    }

    // 3. Create an automatic Group Node for the template
    double minX = newNodes.map((n) => n.x).reduce((a, b) => a < b ? a : b);
    double minY = newNodes.map((n) => n.y).reduce((a, b) => a < b ? a : b);
    double maxX = newNodes.map((n) => n.x + n.width).reduce((a, b) => a > b ? a : b);
    double maxY = newNodes.map((n) => n.y + n.height).reduce((a, b) => a > b ? a : b);

    final String groupName = type == TemplateType.mindmap ? '마인드맵 그룹' : 
                          type == TemplateType.brainstorming ? '브레인스토밍 그룹' : '플로우차트 그룹';

    final groupNode = NodeEntity(
      id: _uuid.v4(),
      canvasId: currentCanvas.id,
      type: NodeType.group,
      x: minX - 20,
      y: minY - 40,
      width: maxX - minX + 40,
      height: maxY - minY + 60,
      content: groupName,
      metadata: {'childIds': newNodes.map((n) => n.id).toList()},
    );

    final updatedCanvas = currentCanvas.copyWith(
      nodes: [...currentCanvas.nodes, ...newNodes, groupNode],
      connections: [...currentCanvas.connections, ...newConnections],
      updatedAt: DateTime.now(),
    );

    state = AsyncValue.data(updatedCanvas);
    await _saveCanvas(updatedCanvas);
  }

  Future<void> reloadCanvasData() async {
    _loadInitialCanvas();
  }

  Future<void> createNewProject(String name) async {
    if (_user == null) return;
    
    final newId = _uuid.v4();
    final newCanvas = CanvasEntity(
      id: newId,
      name: name,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      nodes: [],
    );

    state = AsyncValue.data(newCanvas);
    await _saveCanvas(newCanvas);
    
    scaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(content: Text('새 프로젝트 "$name" 생성 완료')),
    );
  }

  Future<void> switchProject(String canvasId) async {
    if (_user == null) return;
    
    state = const AsyncValue.loading();
    try {
      final canvas = await _remoteDataSource.getCanvas(_user!.uid, canvasId);
      if (canvas != null) {
        state = AsyncValue.data(canvas);
        await _localDataSource.saveCanvasWithId('canvas_${_user!.uid}', canvas);
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('"${canvas.name}" 프로젝트로 전환됨')),
        );
      } else {
        throw '프로젝트를 찾을 수 없습니다.';
      }
    } catch (e) {
      state = AsyncValue.error(e, StackTrace.current);
      scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('전환 실패: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> deleteProject(String canvasId) async {
    if (_user == null) return;
    
    try {
      await _remoteDataSource.deleteCanvas(_user!.uid, canvasId);
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('프로젝트가 삭제되었습니다.')),
      );
      
      // If deleted current one, switch back to initial search
      if (state.value?.id == canvasId) {
        await _loadInitialCanvas();
      }
    } catch (e) {
      scaffoldMessengerKey.currentState?.showSnackBar(
        SnackBar(content: Text('삭제 실패: $e'), backgroundColor: Colors.red),
      );
    }
  }
}
