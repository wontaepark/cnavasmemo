// lib/domain/entities/connection_entity.dart
import 'enums.dart';

class ConnectionEntity {
  final String id;
  final String canvasId;
  final String fromNodeId;
  final String toNodeId;
  final ConnectionStyle style;
  final String? label;
  final String? color;

  ConnectionEntity({
    required this.id,
    required this.canvasId,
    required this.fromNodeId,
    required this.toNodeId,
    this.style = ConnectionStyle.straight,
    this.label,
    this.color,
  });

  ConnectionEntity copyWith({
    String? id,
    String? canvasId,
    String? fromNodeId,
    String? toNodeId,
    ConnectionStyle? style,
    String? label,
    String? color,
  }) {
    return ConnectionEntity(
      id: id ?? this.id,
      canvasId: canvasId ?? this.canvasId,
      fromNodeId: fromNodeId ?? this.fromNodeId,
      toNodeId: toNodeId ?? this.toNodeId,
      style: style ?? this.style,
      label: label ?? this.label,
      color: color ?? this.color,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'canvas_id': canvasId,
      'from_node_id': fromNodeId,
      'to_node_id': toNodeId,
      'style': style.name,
      'label': label,
      'color': color,
    };
  }

  factory ConnectionEntity.fromMap(Map<String, dynamic> map) {
    return ConnectionEntity(
      id: map['id'],
      canvasId: map['canvas_id'] ?? '',
      fromNodeId: map['from_node_id'] ?? '',
      toNodeId: map['to_node_id'] ?? '',
      style: ConnectionStyle.values.firstWhere(
        (e) => e.name == map['style'],
        orElse: () => ConnectionStyle.straight,
      ),
      label: map['label'],
      color: map['color'],
    );
  }
}
