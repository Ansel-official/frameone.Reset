import 'package:flutter/material.dart';
import 'package:frameone/models/photo_asset.dart';
import 'package:frameone/state/app_state.dart';
import 'package:frameone/widgets/common.dart';
import 'package:frameone/widgets/photo_tile.dart';
import 'package:provider/provider.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onOpen,
    required this.onCapture,
    required this.onDelete,
  });
  final ValueChanged<PhotoAsset> onOpen;
  final VoidCallback onCapture;
  final ValueChanged<PhotoAsset> onDelete;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _query = '';
  String _filter = '全部';
  String _sort = '最新';

  List<PhotoAsset> get _visible {
    final state = context.read<AppState>();
    final query = _query.trim().toLowerCase();
    final photos = state.photos.where((photo) {
      if (query.isNotEmpty && !photo.name.toLowerCase().contains(query)) {
        return false;
      }
      if (_filter == '收藏' && !photo.favorite) return false;
      if (_filter == '已评级' && photo.rating == 0) return false;
      return true;
    }).toList();
    photos.sort((a, b) {
      return switch (_sort) {
        '最早' => a.createdAt.compareTo(b.createdAt),
        '名称' => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        '评级' => b.rating.compareTo(a.rating),
        _ => b.createdAt.compareTo(a.createdAt),
      };
    });
    return photos;
  }

  Future<void> _photoMenu(PhotoAsset photo, Offset position) async {
    final state = context.read<AppState>();
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(40, 40),
        Offset.zero & MediaQuery.sizeOf(context),
      ),
      items: [
        const PopupMenuItem(
          value: 'edit',
          child: ListTile(
            leading: Icon(Icons.edit_outlined),
            title: Text('编辑照片'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        PopupMenuItem(
          value: 'favorite',
          child: ListTile(
            leading: Icon(
              photo.favorite ? Icons.star_outline : Icons.star_border,
            ),
            title: Text(photo.favorite ? '取消收藏' : '收藏'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const PopupMenuItem(
          value: 'rate5',
          child: ListTile(
            leading: Icon(Icons.star_rounded),
            title: Text('标记 5 星'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const PopupMenuItem(
          value: 'export',
          child: ListTile(
            leading: Icon(Icons.ios_share_outlined),
            title: Text('导出照片'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: ListTile(
            leading: Icon(Icons.delete_outline),
            title: Text('移除照片'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'edit':
        widget.onOpen(photo);
      case 'favorite':
        await state.toggleFavorite(photo.id);
      case 'rate5':
        await state.ratePhoto(photo.id, photo.rating == 5 ? 0 : 5);
      case 'export':
        state.selectPhoto(photo.id);
        await state.exportCurrentPhoto();
      case 'delete':
        widget.onDelete(photo);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final photos = _visible;
    final totalBytes = state.photos.fold<int>(
      0,
      (sum, photo) => sum + photo.bytesLength,
    );
    final wide = MediaQuery.sizeOf(context).width >= 860;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text('资料库'),
            const SizedBox(width: 10),
            Text(
              '${state.photos.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '导入照片 (I)',
            onPressed: state.importPhotos,
            icon: const Icon(Icons.add_photo_alternate_outlined),
          ),
          IconButton(
            tooltip: '拍摄照片 (C)',
            onPressed: widget.onCapture,
            icon: const Icon(Icons.photo_camera_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: state.photos.isEmpty
          ? EmptyState(
              title: '从一张照片开始',
              message: '照片只保存在这台设备。导入 JPEG、PNG、WebP、BMP 或 TIFF，进入完整的调色与导出工作流。',
              actions: [
                ElevatedButton.icon(
                  onPressed: state.importPhotos,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('导入照片'),
                ),
                OutlinedButton.icon(
                  onPressed: widget.onCapture,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('打开相机'),
                ),
              ],
            )
          : Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 24 : 14,
                    8,
                    wide ? 24 : 14,
                    14,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: wide ? 260 : 160,
                        child: TextField(
                          onChanged: (value) => setState(() => _query = value),
                          decoration: const InputDecoration(
                            hintText: '搜索文件名',
                            prefixIcon: Icon(Icons.search, size: 17),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          children: ['全部', '收藏', '已评级'].map((filter) {
                            return FilterChip(
                              label: Text(filter),
                              selected: _filter == filter,
                              onSelected: (_) =>
                                  setState(() => _filter = filter),
                              showCheckmark: false,
                            );
                          }).toList(),
                        ),
                      ),
                      if (wide) ...[
                        const SizedBox(width: 12),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _sort,
                            items: const [
                              DropdownMenuItem(
                                value: '最新',
                                child: Text('最新导入'),
                              ),
                              DropdownMenuItem(
                                value: '最早',
                                child: Text('最早导入'),
                              ),
                              DropdownMenuItem(value: '名称', child: Text('按名称')),
                              DropdownMenuItem(value: '评级', child: Text('按评级')),
                            ],
                            onChanged: (value) =>
                                setState(() => _sort = value ?? '最新'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: photos.isEmpty
                      ? const Center(
                          child: Text(
                            '没有符合筛选条件的照片',
                            style: TextStyle(color: Colors.grey),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final extent =
                                (state.settings.librarySize + (wide ? 80 : 0))
                                    .clamp(150.0, 360.0);
                            return GridView.builder(
                              padding: EdgeInsets.fromLTRB(
                                wide ? 24 : 8,
                                16,
                                wide ? 24 : 8,
                                16,
                              ),
                              gridDelegate:
                                  SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: extent,
                                    mainAxisSpacing: 8,
                                    crossAxisSpacing: 8,
                                    childAspectRatio: wide ? 1.35 : 1.05,
                                  ),
                              itemCount: photos.length,
                              itemBuilder: (context, index) {
                                final photo = photos[index];
                                return GestureDetector(
                                  onLongPress: () =>
                                      _photoMenu(photo, const Offset(40, 40)),
                                  child: PhotoTile(
                                    photo: photo,
                                    onOpen: () => widget.onOpen(photo),
                                    onFavorite: () =>
                                        state.toggleFavorite(photo.id),
                                    onMenu: () =>
                                        _photoMenu(photo, const Offset(40, 40)),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
                const Divider(),
                SizedBox(
                  height: 34,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Text(
                          '${photos.length} 张照片',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          formatBytes(totalBytes),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const Spacer(),
                        if (!wide)
                          Text(
                            '长按照片可管理',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (wide)
                          Text(
                            '单击编辑 · 右键管理 · I 导入 · C 拍摄',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
