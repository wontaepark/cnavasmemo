import 'dart:collection';
import '../../domain/entities/canvas_entity.dart';

class CanvasHistoryManager {
  final int maxHistory;
  final DoubleLinkedQueue<CanvasEntity> _undoStack = DoubleLinkedQueue<CanvasEntity>();
  final DoubleLinkedQueue<CanvasEntity> _redoStack = DoubleLinkedQueue<CanvasEntity>();

  CanvasHistoryManager({this.maxHistory = 20});

  /// Pushes a new state to the history. 
  /// Should be called BEFORE a new action is applied.
  void push(CanvasEntity currentState) {
    _undoStack.addLast(currentState);
    if (_undoStack.length > maxHistory) {
      _undoStack.removeFirst();
    }
    _redoStack.clear(); // Any new action invalidates the redo stack
  }

  /// Returns the previous state and moves the current to the redo stack.
  /// The caller must provide the current state to be saved for redo.
  CanvasEntity? undo(CanvasEntity currentState) {
    if (_undoStack.isEmpty) return null;

    final previousState = _undoStack.removeLast();
    _redoStack.addLast(currentState);
    if (_redoStack.length > maxHistory) {
      _redoStack.removeFirst();
    }
    
    return previousState;
  }

  /// Returns the next state and moves the current to the undo stack.
  CanvasEntity? redo(CanvasEntity currentState) {
    if (_redoStack.isEmpty) return null;

    final nextState = _redoStack.removeLast();
    _undoStack.addLast(currentState);
    if (_undoStack.length > maxHistory) {
      _undoStack.removeFirst();
    }

    return nextState;
  }

  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
}
