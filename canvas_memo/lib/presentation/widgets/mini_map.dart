import 'package:flutter/material.dart';
import '../../domain/entities/node_entity.dart';
import 'infinite_canvas.dart';

class MiniMap extends StatelessWidget {
  final List<NodeEntity> nodes;
  final InfiniteCanvasController controller;
  final double width;
  final double height;

  const MiniMap({
    super.key,
    required this.nodes,
    required this.controller,
    this.width = 200,
    this.height = 150,
  });

  @override
  Widget build(BuildContext context) {
    if (nodes.isEmpty) return const SizedBox.shrink();

    // Calculate the bounding box of all nodes
    double minX = nodes.first.x;
    double maxX = nodes.first.x + nodes.first.width;
    double minY = nodes.first.y;
    double maxY = nodes.first.y + nodes.first.height;

    for (final node in nodes) {
      minX = minX < node.x ? minX : node.x;
      maxX = maxX > (node.x + node.width) ? maxX : (node.x + node.width);
      minY = minY < node.y ? minY : node.y;
      maxY = maxY > (node.y + node.height) ? maxY : (node.y + node.height);
    }

    // Add some padding to the bounding box
    final padding = 100.0;
    minX -= padding;
    maxX += padding;
    minY -= padding;
    maxY += padding;

    final contentWidth = maxX - minX;
    final contentHeight = maxY - minY;
    
    // Scale to fit the mini-map dimensions
    final scale = (width / contentWidth) < (height / contentHeight)
        ? (width / contentWidth)
        : (height / contentHeight);

    return GestureDetector(
      onTapUp: (details) {
        // Calculate canvas coordinates from local click
        final localX = details.localPosition.dx;
        final localY = details.localPosition.dy;
        
        final canvasX = (localX / scale) + minX;
        final canvasY = (localY / scale) + minY;
        
        // Use Overlay or context to get viewport size? 
        // For simple MVP we can assume full screen or use a fixed size.
        // Better: InfiniteCanvas should provide this or we use MediaQuery.
        final viewportSize = MediaQuery.of(context).size;
        controller.moveTo(Offset(canvasX, canvasY), viewportSize);
      },
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Stack(
            children: [
              // Nodes preview
              ...nodes.map((node) {
                return Positioned(
                  left: (node.x - minX) * scale,
                  top: (node.y - minY) * scale,
                  width: node.width * scale,
                  height: node.height * scale,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
              // Viewport indicator (Optional but good for UX)
              AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final viewportSize = MediaQuery.of(context).size;
                  final viewX = (-controller.offset.dx / controller.zoom);
                  final viewY = (-controller.offset.dy / controller.zoom);
                  final viewW = viewportSize.width / controller.zoom;
                  final viewH = viewportSize.height / controller.zoom;

                  return Positioned(
                    left: (viewX - minX) * scale,
                    top: (viewY - minY) * scale,
                    width: viewW * scale,
                    height: viewH * scale,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.blue, width: 1),
                        color: Colors.blue.withOpacity(0.1),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
