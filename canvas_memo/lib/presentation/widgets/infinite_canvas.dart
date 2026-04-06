import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

class InfiniteCanvasController extends ChangeNotifier {
  Offset _offset = Offset.zero;
  double _zoom = 1.0;

  Offset get offset => _offset;
  double get zoom => _zoom;

  void pan(Offset delta) {
    _offset += delta;
    notifyListeners();
  }

  void zoomAt(Offset focalPoint, double scale) {
    // focalPoint is in global/container coordinates.
    // Calculate new zoom level
    double newZoom = (_zoom * scale).clamp(0.1, 5.0);
    
    // Adjust offset to keep the focalPoint at the same position
    _offset = focalPoint - (focalPoint - _offset) * (newZoom / _zoom);
    _zoom = newZoom;
    
    notifyListeners();
  }

  void resetView() {
    _offset = Offset.zero;
    _zoom = 1.0;
    notifyListeners();
  }

  void moveTo(Offset canvasPoint, Size viewportSize) {
    _offset = (viewportSize.center(Offset.zero)) - (canvasPoint * _zoom);
    notifyListeners();
  }
}

class InfiniteCanvas extends StatefulWidget {
  final InfiniteCanvasController controller;
  final Widget child;
  final VoidCallback? onTap;

  const InfiniteCanvas({
    super.key,
    required this.controller,
    required this.child,
    this.onTap,
  });

  @override
  State<InfiniteCanvas> createState() => _InfiniteCanvasState();
}

class _InfiniteCanvasState extends State<InfiniteCanvas> {
  double _initialZoom = 1.0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        return Listener(
          onPointerSignal: (pointerSignal) {
            if (pointerSignal is PointerScrollEvent) {
              final scale = pointerSignal.scrollDelta.dy > 0 ? 0.9 : 1.1;
              widget.controller.zoomAt(pointerSignal.localPosition, scale);
            }
          },
          child: GestureDetector(
            onTap: widget.onTap,
            onScaleStart: (details) {
              _initialZoom = widget.controller.zoom;
            },
            onScaleUpdate: (details) {
              // Use focalPointDelta for panning
              if (details.scale == 1.0) {
                widget.controller.pan(details.focalPointDelta);
              } else {
                // Use scale for zooming, relative to the start of the gesture
                final newZoomScale = _initialZoom * details.scale / widget.controller.zoom;
                widget.controller.zoomAt(details.localFocalPoint, newZoomScale);
              }
            },
            child: Container(
              color: Colors.transparent, // Capture all gestures
              width: double.infinity,
              height: double.infinity,
              child: Transform(
                transform: Matrix4.identity()
                  ..translate(widget.controller.offset.dx, widget.controller.offset.dy)
                  ..scale(widget.controller.zoom),
                child: widget.child,
              ),
            ),
          ),
        );
      },
    );
  }
}
