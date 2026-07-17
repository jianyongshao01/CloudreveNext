import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/download_task.dart';
import '../providers/transfer_provider.dart';

class DownloadManagerScreen extends ConsumerStatefulWidget {
  const DownloadManagerScreen({super.key});

  @override
  ConsumerState<DownloadManagerScreen> createState() =>
      _DownloadManagerScreenState();
}

class _DownloadManagerScreenState extends ConsumerState<DownloadManagerScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final downloadState = ref.watch(downloadManagerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('下载管理'),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              text: '下载中',
              icon: downloadState.activeDownloads.isNotEmpty
                  ? Badge(
                      label: Text('${downloadState.activeDownloads.length}'),
                      child: const Icon(Icons.download),
                    )
                  : const Icon(Icons.download),
            ),
            Tab(
              text: '已完成',
              icon: downloadState.completedDownloads.isNotEmpty
                  ? Badge(
                      label: Text('${downloadState.completedDownloads.length}'),
                      child: const Icon(Icons.check_circle_outline),
                    )
                  : const Icon(Icons.check_circle_outline),
            ),
            Tab(
              text: '已失败',
              icon: downloadState.failedDownloads.isNotEmpty
                  ? Badge(
                      label: Text('${downloadState.failedDownloads.length}'),
                      child: const Icon(Icons.error_outline),
                    )
                  : const Icon(Icons.error_outline),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildActiveDownloadsList(downloadState.activeDownloads),
          _buildCompletedDownloadsList(downloadState.completedDownloads),
          _buildFailedDownloadsList(downloadState.failedDownloads),
        ],
      ),
    );
  }

  Widget _buildActiveDownloadsList(List<DownloadTask> downloads) {
    if (downloads.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.download_done, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无下载任务', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: downloads.length,
      itemBuilder: (context, index) {
        final task = downloads[index];
        return _buildActiveItem(task);
      },
    );
  }

  Widget _buildCompletedDownloadsList(List<DownloadTask> downloads) {
    if (downloads.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无已完成下载', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: downloads.length,
      itemBuilder: (context, index) {
        final task = downloads[index];
        return _buildCompletedItem(task);
      },
    );
  }

  Widget _buildFailedDownloadsList(List<DownloadTask> downloads) {
    if (downloads.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无失败下载', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: downloads.length,
      itemBuilder: (context, index) {
        final task = downloads[index];
        return _buildFailedItem(task);
      },
    );
  }

  // --- Active download item ---
  Widget _buildActiveItem(DownloadTask task) {
    final manager = ref.read(downloadManagerProvider.notifier);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    task.fileName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (task.status == DownloadStatus.downloading)
                  IconButton(
                    icon: const Icon(Icons.pause_circle_outline),
                    tooltip: '暂停',
                    onPressed: () => manager.pauseDownload(task.id),
                  )
                else if (task.status == DownloadStatus.paused)
                  IconButton(
                    icon: const Icon(Icons.play_circle_outline, color: Colors.green),
                    tooltip: '继续',
                    onPressed: () => manager.resumeDownload(task.id),
                  ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: '取消下载',
                  onPressed: () => manager.cancelDownload(task.id),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (task.status == DownloadStatus.downloading ||
                task.status == DownloadStatus.paused)
              LinearProgressIndicator(
                value: task.progress,
                backgroundColor: Colors.grey[200],
                valueColor: task.status == DownloadStatus.paused
                    ? const AlwaysStoppedAnimation<Color>(Colors.orange)
                    : const AlwaysStoppedAnimation<Color>(Colors.blue),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _getStatusText(task),
                  style: TextStyle(
                    fontSize: 12,
                    color: _getStatusColor(task),
                  ),
                ),
                Text(
                  '${task.formattedProgress} - ${task.formattedSize}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            if (task.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                task.errorMessage!,
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- Completed download item ---
  Widget _buildCompletedItem(DownloadTask task) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.fileName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    task.formattedSize,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: '删除记录',
              onPressed: () => _showCompletedDeleteDialog(task),
            ),
          ],
        ),
      ),
    );
  }

  // --- Failed download item ---
  Widget _buildFailedItem(DownloadTask task) {
    final manager = ref.read(downloadManagerProvider.notifier);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.error, color: Colors.red, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    task.fileName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 16,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: '删除记录',
                  onPressed: () => manager.removeFailedDownload(task.id),
                ),
              ],
            ),
            if (task.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                task.errorMessage!,
                style: const TextStyle(fontSize: 12, color: Colors.red),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- Dialog for completed download deletion ---
  void _showCompletedDeleteDialog(DownloadTask task) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除下载记录'),
        content: Text('确定要删除 "${task.fileName}" 的下载记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              final manager = ref.read(downloadManagerProvider.notifier);
              manager.removeCompletedDownload(task.id, deleteFile: false);
            },
            child: const Text('仅删除记录'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              final manager = ref.read(downloadManagerProvider.notifier);
              manager.removeCompletedDownload(task.id, deleteFile: true);
            },
            child: const Text('删除记录和文件'),
          ),
        ],
      ),
    );
  }

  String _getStatusText(DownloadTask task) {
    switch (task.status) {
      case DownloadStatus.pending:
        return '等待中';
      case DownloadStatus.downloading:
        return '下载中';
      case DownloadStatus.paused:
        return '已暂停';
      case DownloadStatus.completed:
        return '已完成';
      case DownloadStatus.failed:
        return '失败';
    }
  }

  Color _getStatusColor(DownloadTask task) {
    switch (task.status) {
      case DownloadStatus.pending:
        return Colors.grey;
      case DownloadStatus.downloading:
        return Colors.blue;
      case DownloadStatus.paused:
        return Colors.orange;
      case DownloadStatus.completed:
        return Colors.green;
      case DownloadStatus.failed:
        return Colors.red;
    }
  }
}
