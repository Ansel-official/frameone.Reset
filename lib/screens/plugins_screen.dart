import 'package:flutter/material.dart';
import 'package:frameone/models/plugin_manifest.dart';
import 'package:frameone/plugins/builtin_plugins.dart';

class PluginsScreen extends StatelessWidget {
  const PluginsScreen({
    super.key,
    required this.plugins,
    required this.onImport,
    required this.onToggle,
    required this.onDelete,
    required this.onTemplate,
  });
  final List<PluginManifest> plugins;
  final VoidCallback onImport;
  final void Function(String id, bool enabled) onToggle;
  final ValueChanged<String> onDelete;
  final VoidCallback onTemplate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('插件'),
        actions: [
          TextButton.icon(
            onPressed: onTemplate,
            icon: const Icon(Icons.download_outlined, size: 17),
            label: const Text('清单模板'),
          ),
          TextButton.icon(
            onPressed: onImport,
            icon: const Icon(Icons.add, size: 17),
            label: const Text('安装'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.07),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.verified_user_outlined, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '安全、可审计的插件接口',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'FrameOne Plugin API 1.0 使用声明式清单与像素操作白名单。V1.0 不加载第三方任意 Dart、脚本或本机代码；需要新算法的开发者可在 lib/plugins/plugin_api.dart 基础上编译扩展。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '已安装 ${plugins.length}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          ...plugins.map(
            (plugin) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(5),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(14, 8, 8, 12),
                leading: Container(
                  width: 38,
                  height: 38,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.extension_outlined,
                    size: 19,
                    color: plugin.enabled
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                title: Row(
                  children: [
                    Text(
                      plugin.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'v${plugin.version}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 3),
                    Text(
                      plugin.description,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${plugin.author ?? '社区开发者'}  ·  操作 ${plugin.operation}  ·  ${plugin.parameters.length} 个参数',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                trailing: plugin.builtIn
                    ? const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: Text('内置', style: TextStyle(fontSize: 11)),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: plugin.enabled,
                            onChanged: (value) => onToggle(plugin.id, value),
                          ),
                          IconButton(
                            tooltip: '卸载插件',
                            onPressed: () => onDelete(plugin.id),
                            icon: const Icon(Icons.delete_outline, size: 17),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '允许的操作：${allowedPluginOperations.join('、')}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onTemplate,
            icon: const Icon(Icons.description_outlined, size: 17),
            label: const Text('下载 .fplugin 清单示例'),
          ),
        ],
      ),
    );
  }
}

extension _BuiltInCheck on PluginManifest {
  bool get builtIn => builtInPlugins.any((plugin) => plugin.id == id);
}
