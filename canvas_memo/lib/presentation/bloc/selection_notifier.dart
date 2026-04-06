import 'package:flutter_riverpod/flutter_riverpod.dart';

final selectionProvider = StateNotifierProvider<SelectionNotifier, Set<String>>((ref) {
  return SelectionNotifier();
});

class SelectionNotifier extends StateNotifier<Set<String>> {
  SelectionNotifier() : super({});

  void toggleSelection(String nodeId) {
    final current = Set<String>.from(state);
    if (current.contains(nodeId)) {
      current.remove(nodeId);
    } else {
      current.add(nodeId);
    }
    state = current;
  }

  void selectSingle(String nodeId) {
    state = {nodeId};
  }

  void selectAll(List<String> nodeIds) {
    state = Set<String>.from(nodeIds);
  }

  void clearSelection() {
    state = {};
  }
}
