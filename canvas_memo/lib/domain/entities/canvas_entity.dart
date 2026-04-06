// lib/domain/entities/canvas_entity.dart
import 'node_entity.dart';
import 'connection_entity.dart';

class CanvasEntity {
  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<NodeEntity> nodes;
  final List<ConnectionEntity> connections;
  final double offsetX;
  final double offsetY;
  final double zoomLevel;

  CanvasEntity({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.nodes = const [],
    this.connections = const [],
    this.offsetX = 0.0,
    this.offsetY = 0.0,
    this.zoomLevel = 1.0,
  });

  CanvasEntity copyWith({
    String? id,
    String? name,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<NodeEntity>? nodes,
    List<ConnectionEntity>? connections,
    double? offsetX,
    double? offsetY,
    double? zoomLevel,
  }) {
    return CanvasEntity(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      nodes: nodes ?? this.nodes,
      connections: connections ?? this.connections,
      offsetX: offsetX ?? this.offsetX,
      offsetY: offsetY ?? this.offsetY,
      zoomLevel: zoomLevel ?? this.zoomLevel,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'nodes': nodes.map((n) => n.toMap()).toList(),
      'connections': connections.map((c) => c.toMap()).toList(),
      'offsetX': offsetX,
      'offsetY': offsetY,
      'zoomLevel': zoomLevel,
    };
  }

  factory CanvasEntity.fromJson(Map<String, dynamic> json) {
    return CanvasEntity(
      id: json['id'],
      name: json['name'],
      createdAt: DateTime.parse(json['createdAt']),
      updatedAt: DateTime.parse(json['updatedAt']),
      nodes: (json['nodes'] as List?)?.map((n) => NodeEntity.fromMap(n)).toList() ?? [],
      connections: (json['connections'] as List?)?.map((c) => ConnectionEntity.fromMap(c)).toList() ?? [],
      offsetX: (json['offsetX'] as num?)?.toDouble() ?? 0.0,
      offsetY: (json['offsetY'] as num?)?.toDouble() ?? 0.0,
      zoomLevel: (json['zoomLevel'] as num?)?.toDouble() ?? 1.0,
    );
  }
}
