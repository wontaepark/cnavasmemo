import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../bloc/canvas_notifier.dart';
import '../bloc/tag_filter_provider.dart';

class TagFilterBar extends ConsumerWidget {
  const TagFilterBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canvasAsync = ref.watch(canvasProvider);
    final selectedTag = ref.watch(tagFilterProvider);

    return canvasAsync.when(
      data: (canvas) {
        final allTags = canvas.nodes
            .expand((node) => node.tags)
            .toSet()
            .toList()
          ..sort();

        return Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white, // Opaque for better visibility
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.grey[200]!, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                Icons.tag_rounded, 
                color: allTags.isEmpty ? Colors.grey[400] : Colors.deepPurple, 
                size: 20
              ),
              const SizedBox(width: 12),
              Expanded(
                child: allTags.isEmpty
                    ? Center(
                        child: Text(
                          '노드에 태그를 추가하여 필터링하세요',
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      )
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: allTags.length,
                        separatorBuilder: (context, index) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final tag = allTags[index];
                          final isSelected = selectedTag == tag;

                          return FilterChip(
                            label: Text(
                              tag,
                              style: TextStyle(
                                fontSize: 12,
                                color: isSelected ? Colors.white : Colors.black87,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                            selected: isSelected,
                            onSelected: (_) => ref.read(tagFilterProvider.notifier).setFilter(tag),
                            selectedColor: Colors.deepPurple,
                            checkmarkColor: Colors.white,
                            backgroundColor: Colors.grey[100],
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isSelected ? Colors.transparent : Colors.grey[300]!,
                              ),
                            ),
                          );
                        },
                      ),
              ),
              if (selectedTag != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => ref.read(tagFilterProvider.notifier).clearFilter(),
                  tooltip: '필터 초기화',
                ),
              ],
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
    );
  }
}
