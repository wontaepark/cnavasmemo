import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/infinite_canvas.dart';
import '../widgets/node_widget.dart';
import '../widgets/connection_line.dart';
import '../widgets/image_node_widget.dart';
import '../widgets/mini_map.dart';
import '../bloc/canvas_notifier.dart';
import '../bloc/selection_notifier.dart';
import '../bloc/tag_filter_provider.dart';
import '../bloc/auth_notifier.dart';
import '../../domain/entities/enums.dart';
import '../../core/constants/templates.dart';
import '../widgets/tag_filter_bar.dart';
import '../widgets/project_dialog.dart';

class CanvasPage extends ConsumerStatefulWidget {
  const CanvasPage({super.key});

  @override
  ConsumerState<CanvasPage> createState() => _CanvasPageState();
}

class _CanvasPageState extends ConsumerState<CanvasPage> {
  late InfiniteCanvasController _canvasController;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _canvasController = InfiniteCanvasController();
  }

  @override
  void dispose() {
    _canvasController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canvasAsync = ref.watch(canvasProvider);
    final selectedIds = ref.watch(selectionProvider);
    final selectedTag = ref.watch(tagFilterProvider);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          ref.read(canvasProvider.notifier).undo();
        },
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () {
          ref.read(canvasProvider.notifier).redo();
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): () {
          ref.read(canvasProvider.notifier).redo();
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          ref.read(selectionProvider.notifier).clearSelection();
        },
        const SingleActivator(LogicalKeyboardKey.keyA, control: true): () {
          if (canvasAsync.hasValue) {
            ref.read(selectionProvider.notifier).selectAll(
              canvasAsync.value!.nodes.map((n) => n.id).toList(),
            );
          }
        },
      },
      child: Focus(
        autofocus: true,
        focusNode: _focusNode,
        child: Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                Text(
                  'CanvasMemo',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: (ref.watch(authNotifierProvider).value != null) 
                        ? Colors.blue.withOpacity(0.1) 
                        : Colors.green.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: (ref.watch(authNotifierProvider).value != null) 
                          ? Colors.blue.withOpacity(0.5) 
                          : Colors.green.withOpacity(0.5)
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        (ref.watch(authNotifierProvider).value != null) ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, 
                        size: 14, 
                        color: (ref.watch(authNotifierProvider).value != null) ? Colors.blue : Colors.green
                      ),
                      const SizedBox(width: 4),
                      Text(
                        (ref.watch(authNotifierProvider).value != null) 
                          ? '${canvasAsync.value?.name ?? "Cloud Synced"}' 
                          : 'Auto-saved (Local)',
                        style: TextStyle(
                          fontSize: 10, 
                          color: (ref.watch(authNotifierProvider).value != null) ? Colors.blue : Colors.green, 
                          fontWeight: FontWeight.bold
                        ),
                      ),
                    ],
                  ),
                ),
                if (ref.watch(authNotifierProvider).value != null)
                  IconButton(
                    tooltip: '프로젝트 목록 보기',
                    icon: const Icon(Icons.folder_shared_outlined, color: Colors.blueAccent, size: 20),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (context) => const ProjectListDialog(),
                      );
                    },
                  ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Undo (Ctrl+Z)',
                icon: const Icon(Icons.undo),
                onPressed: () => ref.read(canvasProvider.notifier).undo(),
              ),
              IconButton(
                tooltip: 'Redo (Ctrl+Y)',
                icon: const Icon(Icons.redo),
                onPressed: () => ref.read(canvasProvider.notifier).redo(),
              ),
              const VerticalDivider(width: 20, indent: 12, endIndent: 12),
              IconButton(
                tooltip: '텍스트 메모 추가',
                icon: const Icon(Icons.text_fields_rounded),
                onPressed: () {
                  final viewportCenter = MediaQuery.of(context).size.center(Offset.zero);
                  final center = (viewportCenter - _canvasController.offset) / _canvasController.zoom;
                  ref.read(canvasProvider.notifier).addNode(NodeType.text, center.dx, center.dy);
                },
              ),
              IconButton(
                tooltip: '체크리스트 추가',
                icon: const Icon(Icons.checklist_rounded),
                onPressed: () {
                  final viewportCenter = MediaQuery.of(context).size.center(Offset.zero);
                  final center = (viewportCenter - _canvasController.offset) / _canvasController.zoom;
                  ref.read(canvasProvider.notifier).addNode(NodeType.checklist, center.dx, center.dy);
                },
              ),
              IconButton(
                tooltip: '이미지 추가',
                icon: const Icon(Icons.image_outlined),
                onPressed: () {
                  final viewportCenter = MediaQuery.of(context).size.center(Offset.zero);
                  final center = (viewportCenter - _canvasController.offset) / _canvasController.zoom;
                  ref.read(canvasProvider.notifier).addNode(NodeType.image, center.dx, center.dy);
                },
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: selectedIds.length == 2 ? '선택된 두 노드 연결' : '연결할 노드 2개를 선택하세요',
                icon: Icon(
                  Icons.link,
                  color: selectedIds.length == 2 ? Colors.blue : null,
                ),
                onPressed: selectedIds.length == 2 ? () {
                  final ids = selectedIds.toList();
                  ref.read(canvasProvider.notifier).addConnection(ids[0], ids[1]);
                  ref.read(selectionProvider.notifier).clearSelection();
                } : null,
              ),
              IconButton(
                tooltip: '연결선 스타일 전환',
                icon: const Icon(Icons.style),
                onPressed: () => ref.read(canvasProvider.notifier).cycleLastConnectionStyle(),
              ),
              IconButton(
                tooltip: '클라우드 자료 불러오기',
                icon: const Icon(Icons.cloud_download_outlined, color: Colors.blueAccent),
                onPressed: () {
                  ref.read(canvasProvider.notifier).reloadCanvasData();
                },
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: selectedIds.length > 1 ? '그룹화' : '2개 이상의 노드를 선택하세요',
                icon: Icon(
                  Icons.layers,
                  color: selectedIds.length > 1 ? Colors.orange : null,
                ),
                onPressed: selectedIds.length > 1 ? () {
                  ref.read(canvasProvider.notifier).groupSelectedNodes(selectedIds);
                  ref.read(selectionProvider.notifier).clearSelection();
                } : null,
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.center_focus_strong_rounded),
                onPressed: () => _canvasController.resetView(),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<TemplateType>(
                tooltip: '템플릿 적용',
                icon: const Icon(Icons.auto_awesome_motion_rounded, color: Colors.purpleAccent),
                onOpened: () {
                  // Ensure focus is on canvas when using menu
                  _focusNode.requestFocus();
                },
                onSelected: (type) {
                  final viewportCenter = MediaQuery.of(context).size.center(Offset.zero);
                  final center = (viewportCenter - _canvasController.offset) / _canvasController.zoom;
                  ref.read(canvasProvider.notifier).applyTemplate(type, center.dx, center.dy);
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: TemplateType.mindmap,
                    child: Row(
                      children: [
                        Icon(Icons.hub_outlined, color: Colors.blue[600]),
                        const SizedBox(width: 8),
                        const Text('마인드맵'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: TemplateType.brainstorming,
                    child: Row(
                      children: [
                        Icon(Icons.tips_and_updates_outlined, color: Colors.orange[600]),
                        const SizedBox(width: 8),
                        const Text('브레인스토밍'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: TemplateType.flowchart,
                    child: Row(
                      children: [
                        Icon(Icons.account_tree_outlined, color: Colors.green[600]),
                        const SizedBox(width: 8),
                        const Text('플로우차트'),
                      ],
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: '로그아웃',
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  await ref.read(authNotifierProvider.notifier).logout();
                },
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: canvasAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, stack) => Center(child: Text('Error: $err')),
            data: (canvas) {
              return Stack(
                children: [
                  InfiniteCanvas(
                    controller: _canvasController,
                    onTap: () {
                      final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
                      if (!isMultiSelect) {
                        ref.read(selectionProvider.notifier).clearSelection();
                      }
                      _focusNode.requestFocus();
                    },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
              if (canvas.nodes.isEmpty)
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.edit_note, size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text(
                        '시작하려면 상단의 [+] 버튼을 눌러주세요',
                        style: TextStyle(color: Colors.grey[600], fontSize: 18),
                      ),
                    ],
                  ),
                ),
              // Connections
              ...canvas.connections.map((conn) {
                // Safe lookup: Only render if both nodes exist in current canvas state
                final fromNodes = canvas.nodes.where((n) => n.id == conn.fromNodeId);
                final toNodes = canvas.nodes.where((n) => n.id == conn.toNodeId);
                
                if (fromNodes.isEmpty || toNodes.isEmpty) {
                  return const SizedBox.shrink(); // Skip orphan connections
                }
                
                final fromNode = fromNodes.first;
                final toNode = toNodes.first;
                
                return ConnectionWidget(
                  connection: conn,
                  fromPosition: Offset(fromNode.x + fromNode.width / 2, fromNode.y + fromNode.height / 2),
                  toPosition: Offset(toNode.x + toNode.width / 2, toNode.y + toNode.height / 2),
                  fromSize: Size(fromNode.width, fromNode.height),
                  toSize: Size(toNode.width, toNode.height),
                );
              }),
              // Nodes
              ListenableBuilder(
                listenable: _canvasController,
                builder: (context, _) {
                  final sortedNodes = canvas.nodes.where((node) {
                    if (selectedTag == null) return true;
                    return node.tags.contains(selectedTag);
                  }).toList();
                  
                  // Z-ORDER OPTIMIZATION: Sort nodes so groups are rendered first (at the bottom)
                  // to prevent them from obscuring their children.
                  sortedNodes.sort((a, b) {
                    if (a.type == NodeType.group && b.type != NodeType.group) return -1;
                    if (a.type != NodeType.group && b.type == NodeType.group) return 1;
                    return 0;
                  });

                  return Stack(
                    clipBehavior: Clip.none,
                    children: sortedNodes.map((node) {
                      Widget nodeWidget;
                      final onDragUpdate = (double dx, double dy) {
                        if (selectedIds.contains(node.id)) {
                          ref.read(canvasProvider.notifier).moveNodes(selectedIds.toList(), dx, dy);
                        } else {
                          ref.read(canvasProvider.notifier).moveNodes([node.id], dx, dy);
                        }
                      };
                      final onDragStart = () {
                        ref.read(canvasProvider.notifier).startHistoryTransaction();
                      };

                      switch (node.type) {
                        case NodeType.text:
                          nodeWidget = TextNodeWidget(
                            key: ValueKey(node.id),
                            node: node,
                            zoom: _canvasController.zoom,
                            isSelected: selectedIds.contains(node.id),
                            onSelectionToggle: () {
                              final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
                              if (isMultiSelect) {
                                ref.read(selectionProvider.notifier).toggleSelection(node.id);
                              } else {
                                ref.read(selectionProvider.notifier).selectSingle(node.id);
                              }
                            },
                            onUpdate: (updated) => ref.read(canvasProvider.notifier).updateNode(updated),
                            onDelete: (n) => ref.read(canvasProvider.notifier).deleteNode(node.id),
                            onDragUpdate: onDragUpdate,
                            onDragStart: onDragStart,
                            onDragEnd: () => ref.read(canvasProvider.notifier).finalizeMovement(),
                          );
                          break;
                        case NodeType.checklist:
                          nodeWidget = ChecklistNodeWidget(
                            key: ValueKey(node.id),
                            node: node,
                            zoom: _canvasController.zoom,
                            isSelected: selectedIds.contains(node.id),
                            onSelectionToggle: () {
                              final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
                              if (isMultiSelect) {
                                ref.read(selectionProvider.notifier).toggleSelection(node.id);
                              } else {
                                ref.read(selectionProvider.notifier).selectSingle(node.id);
                              }
                            },
                            onUpdate: (updated) => ref.read(canvasProvider.notifier).updateNode(updated),
                            onDelete: (n) => ref.read(canvasProvider.notifier).deleteNode(node.id),
                            onDragUpdate: onDragUpdate,
                            onDragStart: onDragStart,
                            onDragEnd: () => ref.read(canvasProvider.notifier).finalizeMovement(),
                          );
                          break;
                        case NodeType.image:
                          nodeWidget = ImageNodeWidget(
                            key: ValueKey(node.id),
                            node: node,
                            zoom: _canvasController.zoom,
                            isSelected: selectedIds.contains(node.id),
                            onSelectionToggle: () {
                              final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
                              if (isMultiSelect) {
                                ref.read(selectionProvider.notifier).toggleSelection(node.id);
                              } else {
                                ref.read(selectionProvider.notifier).selectSingle(node.id);
                              }
                            },
                            onUpdate: (updated) => ref.read(canvasProvider.notifier).updateNode(updated),
                            onDelete: (n) => ref.read(canvasProvider.notifier).deleteNode(node.id),
                            onDragUpdate: onDragUpdate,
                            onDragStart: onDragStart,
                            onDragEnd: () => ref.read(canvasProvider.notifier).finalizeMovement(),
                          );
                          break;
                        case NodeType.group:
                          final childIds = List<String>.from(node.metadata['childIds'] ?? []);
                          final children = canvas.nodes.where((n) => childIds.contains(n.id)).toList();
                          nodeWidget = GroupNodeWidget(
                            key: ValueKey(node.id),
                            node: node,
                            children: children,
                            zoom: _canvasController.zoom,
                            isSelected: selectedIds.contains(node.id),
                            onSelectionToggle: () {
                              final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
                              if (isMultiSelect) {
                                ref.read(selectionProvider.notifier).toggleSelection(node.id);
                              } else {
                                ref.read(selectionProvider.notifier).selectSingle(node.id);
                              }
                            },
                            onUpdate: (updated) => ref.read(canvasProvider.notifier).updateNode(updated),
                            onDelete: (n) => ref.read(canvasProvider.notifier).ungroupNodes(node.id),
                            onDragUpdate: onDragUpdate,
                            onDragStart: onDragStart,
                            onDragEnd: () => ref.read(canvasProvider.notifier).finalizeMovement(),
                          );
                          break;
                        default:
                          nodeWidget = const SizedBox.shrink();
                      }

                      return Positioned(
                        left: node.x,
                        top: node.y,
                        child: nodeWidget,
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
                  // Tag Filter Bar Overlay
                  Positioned(
                    top: 20,
                    left: 20,
                    right: 20,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 800),
                        child: const TagFilterBar(),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          floatingActionButton: canvasAsync.when(
            data: (canvas) => MiniMap(
              nodes: canvas.nodes,
              controller: _canvasController,
            ),
            loading: () => null,
            error: (_, __) => null,
          ),
        ),
      ),
    );
  }
}
