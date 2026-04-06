import 'package:flutter_riverpod/flutter_riverpod.dart';

final tagFilterProvider = StateNotifierProvider<TagFilterNotifier, String?>((ref) {
  return TagFilterNotifier();
});

class TagFilterNotifier extends StateNotifier<String?> {
  TagFilterNotifier() : super(null);

  void setFilter(String? tag) {
    if (state == tag) {
      state = null; // Toggle off if already selected
    } else {
      state = tag;
    }
  }

  void clearFilter() {
    state = null;
  }
}
