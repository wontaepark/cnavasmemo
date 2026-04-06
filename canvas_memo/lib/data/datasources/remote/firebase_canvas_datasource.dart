import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../../domain/entities/canvas_entity.dart';
import '../../../domain/entities/node_entity.dart';
import '../../../domain/entities/connection_entity.dart';
import '../../../domain/entities/enums.dart';

class FirebaseCanvasDataSource {
  // Check if Firebase was successfully initialized
  bool get isInitialized => Firebase.apps.isNotEmpty;

  FirebaseFirestore? get _firestore => isInitialized ? FirebaseFirestore.instance : null;

  CollectionReference? _canvasCollection(String userId) {
    return _firestore?.collection('users').doc(userId).collection('canvases');
  }

  Future<void> saveCanvas(String userId, CanvasEntity canvas) async {
    if (!isInitialized) return;
    
    final collection = _canvasCollection(userId);
    if (collection == null) return;
    
    final canvasDoc = collection.doc(canvas.id);

    try {
      await _firestore!.runTransaction((transaction) async {
        // 1. Save main canvas doc
        transaction.set(canvasDoc, {
          'name': canvas.name,
          'created_at': canvas.createdAt.toIso8601String(),
          'updated_at': canvas.updatedAt.toIso8601String(),
          'offset_x': canvas.offsetX,
          'offset_y': canvas.offsetY,
          'zoom': canvas.zoomLevel,
          'node_ids': canvas.nodes.map((n) => n.id).toList(),
          'connection_ids': canvas.connections.map((c) => c.id).toList(),
        }, SetOptions(merge: true));

        // 2. Save Nodes to sub-collection
        final nodesColl = canvasDoc.collection('nodes');
        for (var node in canvas.nodes) {
          transaction.set(nodesColl.doc(node.id), {
            'type': node.type.name,
            'x': node.x,
            'y': node.y,
            'width': node.width,
            'height': node.height,
            'content': node.content,
            'color': node.color,
            'tags': node.tags,
            'metadata': node.metadata,
            'updated_at': FieldValue.serverTimestamp(),
          });
        }

        // 3. Save Connections to sub-collection
        final connsColl = canvasDoc.collection('connections');
        for (var conn in canvas.connections) {
          transaction.set(connsColl.doc(conn.id), {
            'from_node_id': conn.fromNodeId,
            'to_node_id': conn.toNodeId,
            'style': conn.style.name,
            'color': conn.color,
          });
        }
      });
    } catch (e) {
      debugPrint('Firestore save error: $e');
    }
  }

  Future<CanvasEntity?> getCanvas(String userId, String canvasId) async {
    if (!isInitialized) {
      debugPrint('Sync ERROR: Firebase not initialized in DataSource.');
      throw 'Firebase not initialized. Check your project setup.';
    }

    try {
      final collection = _canvasCollection(userId);
      if (collection == null) throw 'Firestore collection could not be reached.';

      debugPrint('Sync: Fetching doc $canvasId from users/$userId/canvases...');
      final canvasDoc = await collection.doc(canvasId).get();
      
      // Fallback: If 'canvases/default_canvas' not found, check 'spaces/default'
      if (!canvasDoc.exists) {
        debugPrint('Sync: path canvases/$canvasId not found. Trying legacy fallback: spaces/default');
        try {
          final fallbackDoc = await _firestore!.collection('users').doc(userId).collection('spaces').doc('default').get();
          
          if (fallbackDoc.exists) {
            debugPrint('Sync: Legacy data found in "spaces/default"!');
            final data = fallbackDoc.data() as Map<String, dynamic>;
            return await _processCanvasData(userId, 'default_canvas', data);
          }
        } catch (e) {
          debugPrint('Sync: Safe-ignored failure in legacy fallback path: $e');
        }
        
        debugPrint('Sync: Data not found in any known paths.');
        return null;
      }

      final data = canvasDoc.data() as Map<String, dynamic>;
      return await _processCanvasData(userId, canvasId, data);
    } catch (e) {
      debugPrint('Sync ERROR in FirebaseCanvasDataSource: $e');
      rethrow;
    }
  }

  Future<CanvasEntity> _processCanvasData(String userId, String canvasId, Map<String, dynamic> data) async {
    try {
      final remoteNodeIds = data['node_ids'] != null ? List<String>.from(data['node_ids']) : null;
      final remoteConnIds = data['connection_ids'] != null ? List<String>.from(data['connection_ids']) : null;

      final collection = _canvasCollection(userId);
      if (collection == null) throw 'Firestore collection could not be reached.';
      final canvasDocRef = collection.doc(canvasId);

      final nodesSnap = await canvasDocRef.collection('nodes').get();
      final connsSnap = await canvasDocRef.collection('connections').get();

      final nodes = nodesSnap.docs
          .where((d) => remoteNodeIds == null || remoteNodeIds.contains(d.id))
          .map((d) {
        final nodeData = d.data();
        return NodeEntity(
          id: d.id,
          canvasId: canvasId,
          type: NodeType.values.firstWhere((e) => e.name == nodeData['type']),
          x: (nodeData['x'] as num).toDouble(),
          y: (nodeData['y'] as num).toDouble(),
          width: (nodeData['width'] as num).toDouble(),
          height: (nodeData['height'] as num).toDouble(),
          content: nodeData['content'] as String,
          color: nodeData['color'] as String?,
          tags: List<String>.from(nodeData['tags'] ?? []),
          metadata: Map<String, dynamic>.from(nodeData['metadata'] ?? {}),
        );
      }).toList();

      final connections = connsSnap.docs
          .where((d) => remoteConnIds == null || remoteConnIds.contains(d.id))
          .map((d) {
        final connData = d.data();
        return ConnectionEntity(
          id: d.id,
          canvasId: canvasId,
          fromNodeId: connData['from_node_id'] as String,
          toNodeId: connData['to_node_id'] as String,
          style: ConnectionStyle.values.firstWhere((e) => e.name == connData['style']),
          color: connData['color'] as String?,
        );
      }).toList();

      return CanvasEntity(
        id: canvasId,
        name: data['name'] as String,
        createdAt: DateTime.parse(data['created_at'] as String),
        updatedAt: DateTime.parse(data['updated_at'] as String),
        offsetX: (data['offset_x'] as num).toDouble(),
        offsetY: (data['offset_y'] as num).toDouble(),
        zoomLevel: (data['zoom'] as num).toDouble(),
        nodes: nodes,
        connections: connections,
      );
    } catch (e) {
      debugPrint('Sync ERROR in _processCanvasData: $e');
      rethrow;
    }
  }

  Future<List<CanvasEntity>> getAllCanvases(String userId) async {
    if (!isInitialized) return [];
    
    try {
      final collection = _canvasCollection(userId);
      if (collection == null) return [];
      
      final snap = await collection.get();
      List<CanvasEntity> list = [];
      for (var doc in snap.docs) {
        final canvas = await getCanvas(userId, doc.id);
        if (canvas != null) {
          list.add(canvas);
        }
      }
      return list;
    } catch (e) {
      debugPrint('Firestore getAll error: $e');
      return [];
    }
  }

  Future<void> deleteCanvas(String userId, String canvasId) async {
    if (!isInitialized) return;
    final collection = _canvasCollection(userId);
    if (collection == null) return;
    await collection.doc(canvasId).delete();
  }
}
