import '../../domain/entities/enums.dart';

class TemplateNodeDefinition {
  final String id; // Local ID for connection mapping
  final NodeType type;
  final double relativeX;
  final double relativeY;
  final String content;
  final String? color;

  const TemplateNodeDefinition({
    required this.id,
    required this.type,
    required this.relativeX,
    required this.relativeY,
    this.content = '',
    this.color,
  });
}

class TemplateConnectionDefinition {
  final String fromId;
  final String toId;
  final ConnectionStyle style;

  const TemplateConnectionDefinition({
    required this.fromId,
    required this.toId,
    this.style = ConnectionStyle.curved,
  });
}

class TemplateDefinition {
  final String name;
  final List<TemplateNodeDefinition> nodes;
  final List<TemplateConnectionDefinition> connections;

  const TemplateDefinition({
    required this.name,
    required this.nodes,
    this.connections = const [],
  });
}

final Map<TemplateType, TemplateDefinition> canvasTemplates = {
  TemplateType.mindmap: const TemplateDefinition(
    name: '마인드맵',
    nodes: [
      TemplateNodeDefinition(id: 'root', type: NodeType.text, relativeX: 0, relativeY: 0, content: '중심 주제', color: '#BBDEFB'), // Light Blue
      TemplateNodeDefinition(id: 'n1', type: NodeType.text, relativeX: -250, relativeY: -150, content: '가지 1'),
      TemplateNodeDefinition(id: 'n2', type: NodeType.text, relativeX: 250, relativeY: -150, content: '가지 2'),
      TemplateNodeDefinition(id: 'n3', type: NodeType.text, relativeX: -250, relativeY: 150, content: '가지 3'),
      TemplateNodeDefinition(id: 'n4', type: NodeType.text, relativeX: 250, relativeY: 150, content: '가지 4'),
    ],
    connections: [
      TemplateConnectionDefinition(fromId: 'root', toId: 'n1'),
      TemplateConnectionDefinition(fromId: 'root', toId: 'n2'),
      TemplateConnectionDefinition(fromId: 'root', toId: 'n3'),
      TemplateConnectionDefinition(fromId: 'root', toId: 'n4'),
    ],
  ),
  TemplateType.brainstorming: const TemplateDefinition(
    name: '브레인스토밍',
    nodes: [
      TemplateNodeDefinition(id: 'c1', type: NodeType.text, relativeX: -150, relativeY: -100, content: '아이디어 A'),
      TemplateNodeDefinition(id: 'c2', type: NodeType.text, relativeX: 150, relativeY: -120, content: '아이디어 B'),
      TemplateNodeDefinition(id: 'c3', type: NodeType.text, relativeX: -200, relativeY: 120, content: '아이디어 C'),
      TemplateNodeDefinition(id: 'c4', type: NodeType.text, relativeX: 0, relativeY: 200, content: '아이디어 D'),
      TemplateNodeDefinition(id: 'c5', type: NodeType.text, relativeX: 220, relativeY: 100, content: '아이디어 E'),
      TemplateNodeDefinition(id: 'c6', type: NodeType.text, relativeX: 100, relativeY: -250, content: '아이디어 F'),
    ],
  ),
  TemplateType.flowchart: const TemplateDefinition(
    name: '플로우차트',
    nodes: [
      TemplateNodeDefinition(id: 'f1', type: NodeType.text, relativeX: 0, relativeY: -200, content: '시작', color: '#C8E6C9'), // Light Green
      TemplateNodeDefinition(id: 'f2', type: NodeType.text, relativeX: 0, relativeY: 0, content: '프로세스 1'),
      TemplateNodeDefinition(id: 'f3', type: NodeType.text, relativeX: 0, relativeY: 200, content: '프로세스 2'),
      TemplateNodeDefinition(id: 'f4', type: NodeType.text, relativeX: 0, relativeY: 400, content: '종료', color: '#FFCDD2'), // Light Red
    ],
    connections: [
      TemplateConnectionDefinition(fromId: 'f1', toId: 'f2', style: ConnectionStyle.straight),
      TemplateConnectionDefinition(fromId: 'f2', toId: 'f3', style: ConnectionStyle.straight),
      TemplateConnectionDefinition(fromId: 'f3', toId: 'f4', style: ConnectionStyle.straight),
    ],
  ),
};
