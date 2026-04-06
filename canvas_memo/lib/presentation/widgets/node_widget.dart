import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../../domain/entities/node_entity.dart';
import '../../domain/entities/enums.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'dart:convert';
import 'infinite_canvas.dart';

abstract class NodeWidget extends StatefulWidget {
  final NodeEntity node;
  final Function(NodeEntity) onUpdate;
  final Function(NodeEntity) onDelete;
  final Function(double, double) onDragUpdate;
  final VoidCallback? onDragStart; 
  final VoidCallback? onDragEnd; 
  final double zoom;
  final bool isSelected;
  final VoidCallback? onSelectionToggle;
  const NodeWidget({
    super.key,
    required this.node,
    required this.onUpdate,
    required this.onDelete,
    required this.onDragUpdate,
    this.onDragStart,
    this.onDragEnd,
    this.zoom = 1.0,
    this.isSelected = false,
    this.onSelectionToggle,
  });
}
enum ResizeDirection { top, bottom, left, right, topLeft, topRight, bottomLeft, bottomRight }

class NodeContainer extends StatefulWidget {
  final NodeEntity node;
  final Widget child;
  final VoidCallback? onTap;
  final double zoom;
  final bool isSelected;
  final VoidCallback? onSelectionToggle;
  final Function(NodeEntity)? onUpdate;
  final VoidCallback? onDelete;
  final Function(double, double) onDragUpdate;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;
  final VoidCallback? onDoubleTap;
  const NodeContainer({
    super.key,
    required this.node,
    required this.child,
    this.onTap,
    this.onDoubleTap,
    this.onSelectionToggle,
    required this.onDragUpdate,
    this.onDragStart,
    this.onDragEnd,
    this.onUpdate,
    this.onDelete,
    this.zoom = 1.0,
    this.isSelected = false,
  });

  @override
  State<NodeContainer> createState() => _NodeContainerState();
}

class _NodeContainerState extends State<NodeContainer> {
  // Capture initial state at the start of a drag/resize
  Offset? _initialFocalPoint;
  double _initialX = 0;
  double _initialY = 0;
  double _initialWidth = 0;
  double _initialHeight = 0;

  void _onScaleStart(ScaleStartDetails details) {
    if (widget.onDragStart != null) widget.onDragStart!();
    _initialFocalPoint = details.focalPoint;
    _initialX = widget.node.x;
    _initialY = widget.node.y;
    _initialWidth = widget.node.width;
    _initialHeight = widget.node.height;
  }

  void _onScaleEnd(ScaleEndDetails details) {
    if (widget.onDragEnd != null) widget.onDragEnd!();
    _initialFocalPoint = null;
  }

  @override
  Widget build(BuildContext context) {
    const handleThickness = 12.0;
    const minWidth = 100.0;
    const minHeight = 50.0;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Main Content (Drag to move)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            if (widget.onSelectionToggle != null) {
              widget.onSelectionToggle!();
            }
          },
          onDoubleTap: widget.onDoubleTap,
          onScaleStart: _onScaleStart,
          onScaleUpdate: (details) {
            if (_initialFocalPoint == null) return;
            
            // Total displacement from start in canvas space
            final displacement = (details.focalPoint - _initialFocalPoint!) / widget.zoom;
            
            // For moving, we don't update state here, we notify parent of the delta
            // Actually, for consistency with resizing, we could calculate absolute too
            // But let's stick to the current onDragUpdate which handles multi-selection
            // We just need to make sure the delta is 1:1 with zoom
            const speedBoost = 1.0; // Reset speed boost for 1:1 feel
            final dx = details.focalPointDelta.dx / (widget.zoom / speedBoost);
            final dy = details.focalPointDelta.dy / (widget.zoom / speedBoost);
            widget.onDragUpdate(dx, dy);
          },
          onScaleEnd: _onScaleEnd,
          child: RepaintBoundary(
            child: Container(
              width: widget.node.width,
              height: widget.node.height,
            decoration: BoxDecoration(
              color: widget.node.type == NodeType.group 
                ? Colors.blue.withOpacity(0.04) 
                : (widget.node.color != null 
                    ? Color(int.parse(widget.node.color!.replaceFirst('#', '0xFF'))) 
                    : const Color(0xFFFFF59D)),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: widget.isSelected ? Colors.blue : Colors.grey.withOpacity(0.1),
                width: widget.isSelected ? 3.0 : 1.5,
              ),
              boxShadow: [
                if (widget.isSelected) 
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.3),
                    blurRadius: 15,
                    spreadRadius: 2,
                  ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Stack(
              children: [
                widget.child,
                if (widget.onDelete != null)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton(
                      icon: Icon(Icons.close, size: 16, color: Colors.grey[400]),
                      onPressed: widget.onDelete,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 8,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...widget.node.tags.map((tag) => Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: _buildTag(tag),
                        )),
                        _buildAddTagButton(context),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
        // Resize Handles (Only when selected)
        if (widget.isSelected && widget.onUpdate != null) ...[
          _buildResizeHandle(ResizeDirection.topLeft, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.topRight, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.bottomLeft, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.bottomRight, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.top, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.bottom, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.left, handleThickness, minWidth, minHeight),
          _buildResizeHandle(ResizeDirection.right, handleThickness, minWidth, minHeight),
        ],
      ],
    );
  }

  Widget _buildTag(String tag) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.08),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tag, style: const TextStyle(fontSize: 9, color: Colors.black54)),
          const SizedBox(width: 2),
          GestureDetector(
            onTap: () {
              if (widget.onUpdate != null) {
                final newTags = List<String>.from(widget.node.tags)..remove(tag);
                widget.onUpdate!(widget.node.copyWith(tags: newTags));
              }
            },
            child: const Icon(Icons.close, size: 10, color: Colors.black38),
          ),
        ],
      ),
    );
  }

  Widget _buildAddTagButton(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final controller = TextEditingController();
        final result = await showDialog<String>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('태그 추가', style: TextStyle(fontSize: 16)),
            content: TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(hintText: '태그 입력'),
              onSubmitted: (value) => Navigator.pop(context, value),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
              TextButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('추가')),
            ],
          ),
        );
        if (result != null && result.isNotEmpty && widget.onUpdate != null) {
          final newTags = List<String>.from(widget.node.tags)..add(result);
          widget.onUpdate!(widget.node.copyWith(tags: newTags));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.black.withOpacity(0.1)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Icon(Icons.add, size: 10, color: Colors.black38),
      ),
    );
  }

  Widget _buildResizeHandle(ResizeDirection dir, double thickness, double minW, double minH) {
    double? top, bottom, left, right, width, height;
    MouseCursor cursor;

    switch (dir) {
      case ResizeDirection.top:
        top = -thickness / 2; left = thickness; right = thickness; height = thickness;
        cursor = SystemMouseCursors.resizeUpDown;
        break;
      case ResizeDirection.bottom:
        bottom = -thickness / 2; left = thickness; right = thickness; height = thickness;
        cursor = SystemMouseCursors.resizeUpDown;
        break;
      case ResizeDirection.left:
        left = -thickness / 2; top = thickness; bottom = thickness; width = thickness;
        cursor = SystemMouseCursors.resizeLeftRight;
        break;
      case ResizeDirection.right:
        right = -thickness / 2; top = thickness; bottom = thickness; width = thickness;
        cursor = SystemMouseCursors.resizeLeftRight;
        break;
      case ResizeDirection.topLeft:
        top = -thickness / 2; left = -thickness / 2; width = thickness; height = thickness;
        cursor = SystemMouseCursors.resizeUpLeftDownRight;
        break;
      case ResizeDirection.topRight:
        top = -thickness / 2; right = -thickness / 2; width = thickness; height = thickness;
        cursor = SystemMouseCursors.resizeUpRightDownLeft;
        break;
      case ResizeDirection.bottomLeft:
        bottom = -thickness / 2; left = -thickness / 2; width = thickness; height = thickness;
        cursor = SystemMouseCursors.resizeUpRightDownLeft;
        break;
      case ResizeDirection.bottomRight:
        bottom = -thickness / 2; right = -thickness / 2; width = thickness; height = thickness;
        cursor = SystemMouseCursors.resizeUpLeftDownRight;
        break;
    }

    return Positioned(
      top: top, bottom: bottom, left: left, right: right,
      width: width, height: height,
      child: MouseRegion(
        cursor: cursor,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _onScaleStart,
          onScaleUpdate: (details) {
            if (_initialFocalPoint == null || widget.onUpdate == null) return;
            
            // Cumulative displacement from start in canvas space
            final displacement = (details.focalPoint - _initialFocalPoint!) / widget.zoom;
            final double dx = displacement.dx;
            final double dy = displacement.dy;
            
            double newX = _initialX;
            double newY = _initialY;
            double newWidth = _initialWidth;
            double newHeight = _initialHeight;

            // Horizontal Resize
            if (dir == ResizeDirection.left || dir == ResizeDirection.topLeft || dir == ResizeDirection.bottomLeft) {
              final possibleWidth = _initialWidth - dx;
              if (possibleWidth >= minW) {
                newWidth = possibleWidth;
                newX = _initialX + dx;
              } else {
                // If it hits the minimum, cap the X movement to match the actual width change
                final deltaToMin = _initialWidth - minW;
                newWidth = minW;
                newX = _initialX + deltaToMin;
              }
            } else if (dir == ResizeDirection.right || dir == ResizeDirection.topRight || dir == ResizeDirection.bottomRight) {
              newWidth = (_initialWidth + dx).clamp(minW, double.infinity);
            }

            // Vertical Resize
            if (dir == ResizeDirection.top || dir == ResizeDirection.topLeft || dir == ResizeDirection.topRight) {
              final possibleHeight = _initialHeight - dy;
              if (possibleHeight >= minH) {
                newHeight = possibleHeight;
                newY = _initialY + dy;
              } else {
                final deltaToMin = _initialHeight - minH;
                newHeight = minH;
                newY = _initialY + deltaToMin;
              }
            } else if (dir == ResizeDirection.bottom || dir == ResizeDirection.bottomLeft || dir == ResizeDirection.bottomRight) {
              newHeight = (_initialHeight + dy).clamp(minH, double.infinity);
            }

            // ONLY update if there's an actual change to avoid redundant state emissions
            if (newX != widget.node.x || newY != widget.node.y || newWidth != widget.node.width || newHeight != widget.node.height) {
              widget.onUpdate!(widget.node.copyWith(x: newX, y: newY, width: newWidth, height: newHeight));
            }
          },
          child: Container(color: Colors.transparent),
        ),
      ),
    );
  }
}

class TextNodeWidget extends NodeWidget {
  const TextNodeWidget({
    super.key,
    required super.node,
    required super.onUpdate,
    required super.onDelete,
    required super.onDragUpdate,
    super.onDragStart,
    super.zoom,
    super.isSelected,
    super.onSelectionToggle,
    super.onDragEnd,
  });

  @override
  State<TextNodeWidget> createState() => _TextNodeWidgetState();
}

class _TextNodeWidgetState extends State<TextNodeWidget> {
  late quill.QuillController _controller;
  bool _isEditing = false;
  final FocusNode _focusNode = FocusNode();

  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    if (widget.node.content.isNotEmpty) {
      try {
        final doc = quill.Document.fromJson(jsonDecode(widget.node.content));
        _controller = quill.QuillController(
          document: doc,
          selection: const TextSelection.collapsed(offset: 0),
        );
      } catch (e) {
        _controller = quill.QuillController.basic();
        _controller.document.insert(0, widget.node.content);
      }
    } else {
      _controller = quill.QuillController.basic();
    }
    _controller.addListener(_onContentChanged);
  }

  void _onContentChanged() {
    debugPrint('SAVE_TRACE: _onContentChanged triggered in TextNodeWidget');
    _saveTimer?.cancel();
    // Reduced to 100ms for near-immediate sync with the app state
    _saveTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) {
        // CRITICAL: We removed the _isEditing check here to ensure that if the controller content 
        // changed for ANY reason (user typing, sync, etc.), it gets persisted to the app state.
        _saveContent();
      } else {
        debugPrint('SAVE_TRACE: _saveTimer skipped (Mounted: false)');
      }
    });
  }

  @override
  void didUpdateWidget(TextNodeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync external content changes back into the controller, 
    // but ONLY if we aren't currently editing (to avoid cursor jumps)
    if (widget.node.content != oldWidget.node.content && !_isEditing) {
      if (widget.node.content.isNotEmpty) {
        try {
          final doc = quill.Document.fromJson(jsonDecode(widget.node.content));
          _controller.document.replace(0, _controller.document.length, doc.toDelta());
        } catch (e) {
          // Fallback if not JSON
          _controller.document.delete(0, _controller.document.length);
          _controller.document.insert(0, widget.node.content);
        }
      } else {
        _controller.document.delete(0, _controller.document.length);
      }
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _controller.removeListener(_onContentChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _saveContent() {
    final contentJson = jsonEncode(_controller.document.toDelta().toJson());
    debugPrint('SAVE_TRACE: _saveContent called. New length: ${contentJson.length}');
    if (contentJson != widget.node.content) {
      debugPrint('SAVE_TRACE: Content changed. Notifying parent via onUpdate...');
      widget.onUpdate(widget.node.copyWith(content: contentJson));
    } else {
      debugPrint('SAVE_TRACE: Content matched exactly. No update needed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return NodeContainer(
      node: widget.node,
      zoom: widget.zoom,
      isSelected: widget.isSelected,
      onSelectionToggle: widget.onSelectionToggle,
      onTap: () {
        final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
        
        if (!isMultiSelect) {
          setState(() {
            _isEditing = true;
            _controller.readOnly = false;
          });
          _focusNode.requestFocus();
        }
      },
      onDragStart: widget.onDragStart,
      onDragEnd: widget.onDragEnd,
      onDragUpdate: (dx, dy) {
        widget.onDragUpdate(dx, dy);
      },
      onUpdate: widget.onUpdate,
      onDelete: () => widget.onDelete(widget.node),
      child: Column(
        children: [
          if (_isEditing)
            quill.QuillSimpleToolbar(
              controller: _controller,
              config: const quill.QuillSimpleToolbarConfig(
                // Safe build configuration for flutter_quill 11.5.0
                showFontSize: true,
                showFontFamily: true,
                showBoldButton: true,
                showItalicButton: true,
                showUnderLineButton: true,
                showStrikeThrough: true,
                showColorButton: true,
                showBackgroundColorButton: true,
                showListNumbers: true,
                showListBullets: true,
                showSearchButton: false,
                multiRowsDisplay: false,
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: quill.QuillEditor.basic(
                controller: _controller,
                focusNode: _focusNode,
                config: quill.QuillEditorConfig(
                  autoFocus: false,
                  expands: true,
                  padding: EdgeInsets.zero,
                  scrollable: true,
                  onTapOutside: (event, focusNode) {
                    // UX IMPROVEMENT: We don't exit edit mode immediately on tap outside anymore, 
                    // unless it's a double tap or certain condition, to allow clicking the toolbar.
                    // Instead, we just let the focus be handled naturally or via explicit 'Done' action if needed.
                    // For now, we'll keep _isEditing = true while focus is in the scope.
                  },
                ),
              ),
            ),
          ),
          if (_isEditing)
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    setState(() {
                      _isEditing = false;
                      _controller.readOnly = true;
                    });
                    _saveContent();
                    FocusScope.of(context).unfocus();
                  },
                  child: const Text('완료', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ChecklistNodeWidget extends NodeWidget {
  const ChecklistNodeWidget({
    super.key,
    required super.node,
    required super.onUpdate,
    required super.onDelete,
    required super.onDragUpdate,
    super.onDragStart,
    super.zoom,
    super.isSelected,
    super.onSelectionToggle,
    super.onDragEnd,
  });

  @override
  State<ChecklistNodeWidget> createState() => _ChecklistNodeWidgetState();
}

class _ChecklistNodeWidgetState extends State<ChecklistNodeWidget> {
  List<Map<String, dynamic>> _getItems() {
    final items = widget.node.metadata['items'];
    if (items is List) {
      return List<Map<String, dynamic>>.from(items.map((e) => Map<String, dynamic>.from(e)));
    }
    return [];
  }

  void _updateItems(List<Map<String, dynamic>> items) {
    widget.onUpdate(widget.node.copyWith(
      metadata: {...widget.node.metadata, 'items': items},
    ));
  }

  @override
  Widget build(BuildContext context) {
    final items = _getItems();

    return NodeContainer(
      node: widget.node,
      zoom: widget.zoom,
      isSelected: widget.isSelected,
      onSelectionToggle: widget.onSelectionToggle,
      onTap: widget.onSelectionToggle,
      onDragStart: widget.onDragStart,
      onDragEnd: widget.onDragEnd,
      onDragUpdate: (dx, dy) {
        widget.onDragUpdate(dx, dy);
      },
      onUpdate: widget.onUpdate,
      onDelete: () => widget.onDelete(widget.node),
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return CheckboxListTile(
                  value: item['checked'] ?? false,
                  dense: true,
                  title: Text(
                    item['text'] ?? '',
                    style: TextStyle(
                      decoration: item['checked'] == true ? TextDecoration.lineThrough : null,
                      color: item['checked'] == true ? Colors.grey : null,
                    ),
                  ),
                  onChanged: (val) {
                    final newItems = List<Map<String, dynamic>>.from(items);
                    newItems[index]['checked'] = val;
                    _updateItems(newItems);
                  },
                  secondary: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () {
                      final newItems = List<Map<String, dynamic>>.from(items);
                      newItems.removeAt(index);
                      _updateItems(newItems);
                    },
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: TextButton.icon(
              icon: const Icon(Icons.add, size: 16),
              label: const Text("항목 추가"),
              onPressed: () async {
                final text = await _showAddItemDialog();
                if (text != null && text.isNotEmpty) {
                  final newItems = List<Map<String, dynamic>>.from(items);
                  newItems.add({'text': text, 'checked': false});
                  _updateItems(newItems);
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<String?> _showAddItemDialog() {
    String text = "";
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("체크박스 항목 추가"),
        content: TextField(
          autofocus: true,
          onChanged: (val) => text = val,
          onSubmitted: (val) => Navigator.of(context).pop(val),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("취소")),
          TextButton(onPressed: () => Navigator.of(context).pop(text), child: const Text("추가")),
        ],
      ),
    );
  }
}

class GroupNodeWidget extends NodeWidget {
  final List<NodeEntity> children;

  const GroupNodeWidget({
    super.key,
    required super.node,
    required super.onUpdate,
    required super.onDelete,
    required super.onDragUpdate,
    super.onDragStart,
    required this.children,
    super.zoom,
    super.isSelected,
    super.onSelectionToggle,
    super.onDragEnd,
  });

  @override
  State<GroupNodeWidget> createState() => _GroupNodeWidgetState();
}

class _GroupNodeWidgetState extends State<GroupNodeWidget> {
  @override
  Widget build(BuildContext context) {
    return NodeContainer(
      node: widget.node,
      zoom: widget.zoom,
      isSelected: widget.isSelected,
      onSelectionToggle: widget.onSelectionToggle,
      onTap: widget.onSelectionToggle,
      onDragStart: widget.onDragStart,
      onDragEnd: widget.onDragEnd,
      onDragUpdate: widget.onDragUpdate,
      onUpdate: widget.onUpdate,
      onDelete: () => widget.onDelete(widget.node),
      child: Container(
        width: widget.node.width,
        height: widget.node.height,
        decoration: BoxDecoration(
          // Use a non-null but extremely transparent color to ensure it's a hit test target
          color: widget.isSelected ? Colors.blue.withOpacity(0.1) : Colors.yellow.withOpacity(0.02),
          border: Border.all(
            color: widget.isSelected ? Colors.blue : Colors.yellow.withOpacity(0.3),
            width: 2,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            // Group label
            Positioned(
              top: 8,
              left: 12,
              child: Row(
                children: [
                  Icon(Icons.group_work, size: 16, color: widget.isSelected ? Colors.blue : Colors.orange[300]),
                  const SizedBox(width: 4),
                  Text(
                    widget.node.content.isEmpty ? "그룹 (${widget.children.length})" : widget.node.content,
                    style: TextStyle(
                      fontSize: 12,
                      color: widget.isSelected ? Colors.blue : Colors.orange[800],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            // Opaque area within the NodeContainer to catch hits but NOT block parent dragging
            const Positioned.fill(
              child: SizedBox.shrink(), 
            ),
          ],
        ),
      ),
    );
  }
}
