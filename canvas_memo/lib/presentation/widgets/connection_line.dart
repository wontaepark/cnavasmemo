import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../domain/entities/connection_entity.dart';
import '../../domain/entities/enums.dart';

class ConnectionPainter extends CustomPainter {
  final Offset fromPosition;
  final Offset toPosition;
  final Size? fromSize;
  final Size? toSize;
  final ConnectionStyle style;
  final Color color;

  ConnectionPainter({
    required this.fromPosition,
    required this.toPosition,
    this.fromSize,
    this.toSize,
    this.style = ConnectionStyle.straight,
    this.color = Colors.black,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    
    // As per requirement 2: Connect center points
    // However, to make it look good, we can stop at the boundary if sizes are provided.
    // If the instruction "connect center points" is literal, we use fromPosition/toPosition.
    Offset start = fromPosition;
    Offset end = toPosition;

    // Optional: Boundary intersection for better visuals
    if (toSize != null) {
       end = _getIntersectionPoint(fromPosition, toPosition, toSize!);
    }
    if (fromSize != null) {
       start = _getIntersectionPoint(toPosition, fromPosition, fromSize!);
    }

    path.moveTo(start.dx, start.dy);

    if (style == ConnectionStyle.curved) {
      // Improved Bézier Curve
      final controlPoint1 = Offset(start.dx + (end.dx - start.dx) / 2, start.dy);
      final controlPoint2 = Offset(start.dx + (end.dx - start.dx) / 2, end.dy);
      path.cubicTo(
        controlPoint1.dx, controlPoint1.dy,
        controlPoint2.dx, controlPoint2.dy,
        end.dx, end.dy,
      );
    } else {
      path.lineTo(end.dx, end.dy);
    }

    if (style == ConnectionStyle.dashed || style == ConnectionStyle.dotted) {
      _drawDashedPath(canvas, path, paint, style == ConnectionStyle.dotted);
    } else {
      canvas.drawPath(path, paint);
    }

    _drawArrowHead(canvas, start, end, paint);
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint, bool isDotted) {
    final dashWidth = isDotted ? 2.0 : 8.0;
    final dashSpace = isDotted ? 4.0 : 6.0;
    
    final metrics = path.computeMetrics();
    for (final metric in metrics) {
      double distance = 0.0;
      while (distance < metric.length) {
        final length = math.min(dashWidth, metric.length - distance);
        canvas.drawPath(
          metric.extractPath(distance, distance + length),
          paint,
        );
        distance += dashWidth + dashSpace;
      }
    }
  }

  Offset _getIntersectionPoint(Offset center1, Offset center2, Size size) {
    final double w = size.width / 2;
    final double h = size.height / 2;
    
    final double dx = center2.dx - center1.dx;
    final double dy = center2.dy - center1.dy;
    
    if (dx.abs() < 0.001 && dy.abs() < 0.001) return center2;
    
    final double scaleX = dx.abs() > 1e-6 ? w / dx.abs() : double.infinity;
    final double scaleY = dy.abs() > 1e-6 ? h / dy.abs() : double.infinity;
    
    final double scale = math.min(scaleX, scaleY);
    
    return Offset(center2.dx - dx * scale, center2.dy - dy * scale);
  }

  void _drawArrowHead(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const double arrowSize = 14.0;
    final angle = math.atan2(p2.dy - p1.dy, p2.dx - p1.dx);

    final arrowPaint = Paint()
      ..color = paint.color
      ..style = PaintingStyle.fill;

    final arrowPath = Path();
    arrowPath.moveTo(p2.dx, p2.dy);
    arrowPath.lineTo(
      p2.dx - arrowSize * math.cos(angle - math.pi / 7),
      p2.dy - arrowSize * math.sin(angle - math.pi / 7),
    );
    arrowPath.lineTo(
      p2.dx - arrowSize * math.cos(angle + math.pi / 7),
      p2.dy - arrowSize * math.sin(angle + math.pi / 7),
    );
    arrowPath.close();

    canvas.drawPath(arrowPath, arrowPaint);
  }

  @override
  bool shouldRepaint(covariant ConnectionPainter oldDelegate) {
    return oldDelegate.fromPosition != fromPosition ||
        oldDelegate.toPosition != toPosition ||
        oldDelegate.fromSize != fromSize ||
        oldDelegate.toSize != toSize ||
        oldDelegate.style != style ||
        oldDelegate.color != color;
  }
}

class ConnectionWidget extends StatelessWidget {
  final ConnectionEntity connection;
  final Offset fromPosition;
  final Offset toPosition;
  final Size? fromSize;
  final Size? toSize;

  const ConnectionWidget({
    super.key,
    required this.connection,
    required this.fromPosition,
    required this.toPosition,
    this.fromSize,
    this.toSize,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ConnectionPainter(
        fromPosition: fromPosition,
        toPosition: toPosition,
        fromSize: fromSize,
        toSize: toSize,
        style: connection.style,
        color: connection.color != null 
          ? Color(int.parse(connection.color!.replaceFirst('#', '0xFF'))) 
          : Colors.black.withOpacity(0.6),
      ),
    );
  }
}
