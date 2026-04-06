import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import '../../domain/entities/node_entity.dart';
import '../../domain/entities/enums.dart';
import 'node_widget.dart';
import 'infinite_canvas.dart';

class ImageNodeWidget extends NodeWidget {
  const ImageNodeWidget({
    super.key,
    required super.node,
    required super.onDelete,
    required super.onUpdate,
    required super.onDragUpdate,
    super.onDragStart,
    super.zoom,
    super.isSelected,
    super.onSelectionToggle,
    super.onDragEnd,
  });

  @override
  State<ImageNodeWidget> createState() => _ImageNodeWidgetState();
}

class _ImageNodeWidgetState extends State<ImageNodeWidget> {
  bool _isEditing = false;
  late TextEditingController _urlController;
  final ImagePicker _picker = ImagePicker();
  Timer? _saveTimer;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.node.content);
    _urlController.addListener(_onUrlChanged);
  }

  @override
  void didUpdateWidget(ImageNodeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.node.content != oldWidget.node.content && !_isEditing) {
      _urlController.text = widget.node.content;
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _urlController.removeListener(_onUrlChanged);
    _urlController.dispose();
    super.dispose();
  }

  void _onUrlChanged() {
    debugPrint('SAVE_TRACE: _onUrlChanged triggered in ImageNodeWidget');
    _saveTimer?.cancel();
    // Reduced to 100ms for near-immediate sync with the app state
    _saveTimer = Timer(const Duration(milliseconds: 100), () {
      if (mounted) {
        // CRITICAL: Aligned with TextNodeWidget to always save content regardless of _isEditing state
        debugPrint('SAVE_TRACE: Image URL change detected. Notifying parent via onUpdate...');
        widget.onUpdate(widget.node.copyWith(content: _urlController.text));
      } else {
        debugPrint('SAVE_TRACE: Image save timer skipped (Mounted: false)');
      }
    });
  }

  // 🎨 Multi-Source Cache: Keeps the local blob visible while the permanent one loads
  static final Map<String, String> _sessionBlobCache = {};

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      // Remember this blob for this node in this session
      _sessionBlobCache[widget.node.id] = image.path;
      widget.onUpdate(widget.node.copyWith(content: image.path));
      setState(() => _isEditing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasContent = widget.node.content.isNotEmpty;
    final bool isUrl = widget.node.content.startsWith('http');
    
    // Check if we have a locally cached blob for this node
    final String? cachedBlob = _sessionBlobCache[widget.node.id];

    return NodeContainer(
      node: widget.node,
      zoom: widget.zoom,
      isSelected: widget.isSelected,
      onSelectionToggle: widget.onSelectionToggle,
      onTap: () {
        final isMultiSelect = HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isShiftPressed;
        
        if (widget.onSelectionToggle != null) {
          widget.onSelectionToggle!();
        }
        
        if (!isMultiSelect) {
          setState(() {
            _isEditing = true;
          });
        }
      },
      onDoubleTap: () {
        setState(() => _isEditing = true);
      },
      onDragStart: widget.onDragStart,
      onDragEnd: widget.onDragEnd,
      onDragUpdate: (dx, dy) {
        widget.onDragUpdate(dx, dy);
      },
      onUpdate: widget.onUpdate,
      onDelete: () => widget.onDelete(widget.node),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasContent && !_isEditing)
              _buildImage(isUrl, cachedBlob)
            else
              _buildPlaceholder(),
            
            // 🔄 Small Syncing Indicator
            if (widget.node.metadata['isSyncing'] == true)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildImage(bool isUrl, String? cachedBlob) {
    if (isUrl) {
      return Stack(
        fit: StackFit.expand,
        children: [
          // 1. Fallback: Show the original blob if we have it in this session
          if (cachedBlob != null)
            Image.network(
              cachedBlob,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          
          // 2. Main layer: The permanent URL with smooth fade-in
          CachedNetworkImage(
            imageUrl: widget.node.content,
            fit: BoxFit.cover,
            // If we have a blob, use it as placeholder!
            placeholder: (context, url) => cachedBlob != null 
              ? const SizedBox.shrink() // Already showing fallback in Stack
              : const Center(child: CircularProgressIndicator()),
            errorWidget: (context, url, error) => cachedBlob != null
              ? const SizedBox.shrink() // Keep fallback visible
              : const Center(child: Icon(Icons.broken_image, color: Colors.grey)),
          ),
        ],
      );
    } else {
      // Direct local/blob image
      return Image.network(
        widget.node.content,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(Icons.broken_image, color: Colors.grey),
        ),
      );
    }
  }

  Widget _buildPlaceholder() {
    return Container(
      color: Colors.grey[200],
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.image, color: Colors.grey, size: 32),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.photo_library, size: 16),
            label: const Text("이미지 선택", style: TextStyle(fontSize: 12)),
          ),
          const SizedBox(height: 8),
          const Text("또는 URL 입력:", style: TextStyle(fontSize: 10, color: Colors.grey)),
          const SizedBox(height: 4),
          TextField(
            controller: _urlController,
            decoration: const InputDecoration(
              hintText: 'http://...',
              border: OutlineInputBorder(),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            ),
            style: const TextStyle(fontSize: 12),
            onSubmitted: (value) {
              setState(() => _isEditing = false);
              widget.onUpdate(widget.node.copyWith(content: value));
            },
          ),
        ],
      ),
    );
  }
}
