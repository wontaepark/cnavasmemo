import 'dart:convert';
import 'enums.dart';

class NodeEntity {
  final String id;
  final String canvasId;
  final NodeType type;
  final double x;
  final double y;
  final double width;
  final double height;
  final String content;
  final Map<String, dynamic> metadata;
  final List<String> tags;
  final String? color;

  NodeEntity({
    required this.id,
    required this.canvasId,
    required this.type,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.content,
    this.metadata = const {},
    this.tags = const [],
    this.color,
  });

  NodeEntity copyWith({
    String? id,
    String? canvasId,
    NodeType? type,
    double? x,
    double? y,
    double? width,
    double? height,
    String? content,
    Map<String, dynamic>? metadata,
    List<String>? tags,
    String? color,
  }) {
    return NodeEntity(
      id: id ?? this.id,
      canvasId: canvasId ?? this.canvasId,
      type: type ?? this.type,
      x: x ?? this.x,
      y: y ?? this.y,
      width: width ?? this.width,
      height: height ?? this.height,
      content: content ?? this.content,
      metadata: metadata ?? this.metadata,
      tags: tags ?? this.tags,
      color: color ?? this.color,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'canvas_id': canvasId,
      'type': type.name,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
      'content': content,
      'metadata': jsonEncode(metadata),
      'tags': jsonEncode(tags),
      'color': color,
    };
  }

  factory NodeEntity.fromMap(Map<String, dynamic> map) {
    return NodeEntity(
      id: map['id'],
      canvasId: map['canvas_id'] ?? '',
      type: NodeType.values.firstWhere(
        (e) => e.name == map['type'],
        orElse: () => NodeType.text,
      ),
      x: (map['x'] as num).toDouble(),
      y: (map['y'] as num).toDouble(),
      width: (map['width'] as num).toDouble(),
      height: (map['height'] as num).toDouble(),
      content: map['content'] ?? '',
      metadata: map['metadata'] != null 
          ? Map<String, dynamic>.from(jsonDecode(map['metadata'])) 
          : {},
      tags: map['tags'] != null 
          ? List<String>.from(jsonDecode(map['tags'])) 
          : [],
      color: map['color'],
    );
  }
}
