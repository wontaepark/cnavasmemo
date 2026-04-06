import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../bloc/canvas_notifier.dart';
import '../bloc/auth_notifier.dart';
import '../../data/datasources/remote/firebase_canvas_datasource.dart';

class ProjectListDialog extends ConsumerStatefulWidget {
  const ProjectListDialog({super.key});

  @override
  ConsumerState<ProjectListDialog> createState() => _ProjectListDialogState();
}

class _ProjectListDialogState extends ConsumerState<ProjectListDialog> {
  final FirebaseCanvasDataSource _remoteDataSource = FirebaseCanvasDataSource();
  final TextEditingController _nameController = TextEditingController();

  void _showCreateDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('새 프로젝트 생성'),
        content: TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            hintText: '프로젝트 이름을 입력하세요',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_nameController.text.isNotEmpty) {
                ref.read(canvasProvider.notifier).createNewProject(_nameController.text);
                _nameController.clear();
                Navigator.pop(context); // Close create dialog
                Navigator.pop(context); // Close list dialog
              }
            },
            child: const Text('생성'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).value;
    final currentCanvas = ref.watch(canvasProvider).value;

    if (user == null) {
      return const Center(child: Text('로그인이 필요합니다.'));
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 400,
        height: 500,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '내 프로젝트',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle, color: Colors.blue, size: 32),
                  onPressed: _showCreateDialog,
                  tooltip: '새 프로젝트 추가',
                ),
              ],
            ),
            const Divider(height: 30),
            Expanded(
              child: FutureBuilder(
                future: _remoteDataSource.getAllCanvases(user.uid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(child: Text('로드 오류: ${snapshot.error}'));
                  }

                  final projects = snapshot.data ?? [];
                  if (projects.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.folder_open, size: 48, color: Colors.grey[400]),
                          const SizedBox(height: 16),
                          const Text('저장된 프로젝트가 없습니다.'),
                        ],
                      ),
                    );
                  }

                  // Sort by most recent
                  projects.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

                  return ListView.separated(
                    itemCount: projects.length,
                    separatorBuilder: (context, index) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final project = projects[index];
                      final isCurrent = project.id == currentCanvas?.id;

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isCurrent ? Colors.blue : Colors.grey[200],
                          child: Icon(
                            isCurrent ? Icons.edit : Icons.description,
                            color: isCurrent ? Colors.white : Colors.grey[600],
                            size: 20,
                          ),
                        ),
                        title: Text(
                          project.name,
                          style: TextStyle(
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                            color: isCurrent ? Colors.blue[800] : null,
                          ),
                        ),
                        subtitle: Text(
                          '수정일: ${project.updatedAt.toString().split('.')[0]}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isCurrent)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                                onPressed: () {
                                  _showDeleteConfirm(project.id, project.name);
                                },
                              ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: () {
                          ref.read(canvasProvider.notifier).switchProject(project.id);
                          Navigator.pop(context);
                        },
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('닫기'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteConfirm(String id, String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('프로젝트 삭제'),
        content: Text('"$name" 프로젝트를 영구적으로 삭제하시겠습니까?\n이 작업은 되돌릴 수 없습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              ref.read(canvasProvider.notifier).deleteProject(id);
              Navigator.pop(context); // Close confirm
              setState(() {}); // Refresh list
            },
            child: const Text('삭제', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
