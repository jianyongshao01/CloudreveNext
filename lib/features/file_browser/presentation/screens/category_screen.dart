import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/file_filter.dart';
import '../../domain/entities/file_item.dart';
import '../../domain/entities/view_mode.dart';
import '../providers/file_browser_provider.dart';
import '../widgets/file_grid_tile.dart';
import '../widgets/file_list_tile.dart';
import 'file_info_screen.dart';

class CategoryScreen extends ConsumerStatefulWidget {
  final FileFilterType category;

  const CategoryScreen({super.key, required this.category});

  @override
  ConsumerState<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends ConsumerState<CategoryScreen> {
  ViewMode _viewMode = ViewMode.list;
  int _selectedTimeFilter = 0;

  static const List<String> _timeFilters = ['最近', '今年', '去年', '更早'];

  String get _apiType => widget.category.apiType;

  List<FileItem> _applyTimeFilter(List<FileItem> files) {
    final now = DateTime.now();
    final currentYearStart = DateTime(now.year, 1, 1);
    final lastYearStart = DateTime(now.year - 1, 1, 1);

    return files.where((file) {
      if (file.updatedAt.isEmpty) return true;
      try {
        final fileDate = DateTime.parse(file.updatedAt);
        switch (_selectedTimeFilter) {
          case 0: // 最近 - last 7 days
            return now.difference(fileDate).inDays <= 7;
          case 1: // 今年
            return fileDate.isAfter(currentYearStart) ||
                fileDate.isAtSameMomentAs(currentYearStart);
          case 2: // 去年
            return fileDate.isAfter(lastYearStart) &&
                fileDate.isBefore(currentYearStart);
          case 3: // 更早
            return fileDate.isBefore(lastYearStart);
          default:
            return true;
        }
      } catch (_) {
        return true;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final searchAsync = ref.watch(searchFilesProvider(_apiType));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.label),
        actions: [
          IconButton(
            icon: Icon(
              _viewMode == ViewMode.list ? Icons.grid_view : Icons.view_list,
            ),
            onPressed: () {
              setState(() {
                _viewMode = _viewMode.toggled;
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Time filter tabs
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor,
                  width: 0.5,
                ),
              ),
            ),
            child: Row(
              children: List.generate(_timeFilters.length, (index) {
                final isSelected = index == _selectedTimeFilter;
                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedTimeFilter = index;
                      });
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        border: isSelected
                            ? Border(
                                bottom: BorderSide(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 2,
                                ),
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _timeFilters[index],
                        style: TextStyle(
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // File list
          Expanded(
            child: searchAsync.when(
              data: (files) {
                final filteredFiles = _applyTimeFilter(files);
                if (filteredFiles.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.grey.shade300,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          '没有找到${widget.category.label}文件',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  );
                }

                if (_viewMode == ViewMode.list) {
                  return ListView.builder(
                    itemCount: filteredFiles.length,
                    itemBuilder: (context, index) {
                      final file = filteredFiles[index];
                      return FileListTile(
                        file: file,
                        isSelected: false,
                        isMultiSelect: false,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FileInfoScreen(file: file),
                            ),
                          );
                        },
                      );
                    },
                  );
                } else {
                  return GridView.builder(
                    padding: const EdgeInsets.all(8),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      childAspectRatio: 0.75,
                    ),
                    itemCount: filteredFiles.length,
                    itemBuilder: (context, index) {
                      final file = filteredFiles[index];
                      return FileGridTile(
                        file: file,
                        isSelected: false,
                        isMultiSelect: false,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FileInfoScreen(file: file),
                            ),
                          );
                        },
                      );
                    },
                  );
                }
              },
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('加载失败: $error'),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () =>
                          ref.invalidate(searchFilesProvider(_apiType)),
                      child: const Text('重试'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
