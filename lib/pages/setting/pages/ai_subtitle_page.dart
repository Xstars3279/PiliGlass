import 'package:PiliPlus/common/revamp.dart';
import 'package:PiliPlus/common/ui_tokens.dart';
import 'package:PiliPlus/common/widgets/scaffold/simple_scaffold.dart';
import 'package:PiliPlus/services/ai_subtitle_service.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

class AiSubtitleSettingPage extends StatefulWidget {
  const AiSubtitleSettingPage({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<AiSubtitleSettingPage> createState() => _AiSubtitleSettingPageState();
}

class _AiSubtitleSettingPageState extends State<AiSubtitleSettingPage> {
  late final AiSubtitleService _service = AiSubtitleService.to;

  @override
  void initState() {
    super.initState();
    _service.refreshStats();
  }

  Future<void> _selectLang() async {
    final current = AiSubtitleLang.fromCode(Pref.aiSubtitleLang);
    final selected = await showDialog<AiSubtitleLang>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('识别语言'),
        children: [
          for (final lang in AiSubtitleLang.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, lang),
              child: Row(
                children: [
                  Expanded(child: Text(lang.label)),
                  if (lang == current)
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: ColorScheme.of(context).primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null && selected != current) {
      await GStorage.setting.put(SettingBoxKey.aiSubtitleLang, selected.code);
      if (mounted) setState(() {});
    }
  }

  Future<void> _selectCacheLimit() async {
    final current = AiSubtitleCacheLimit.fromMb(Pref.aiSubtitleCacheLimitMb);
    final selected = await showDialog<AiSubtitleCacheLimit>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('字幕缓存上限'),
        children: [
          for (final limit in AiSubtitleCacheLimit.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, limit),
              child: Row(
                children: [
                  Expanded(child: Text(limit.label)),
                  if (limit == current)
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: ColorScheme.of(context).primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null && selected != current) {
      await AiSubtitleService.setCacheLimitMb(selected.mb);
      if (mounted) setState(() {});
    }
  }

  Future<void> _editCloudText({
    required String title,
    required String storageKey,
    required String initialValue,
    required String hint,
    bool obscure = false,
    List<(String label, String value)> presets = const [],
  }) async {
    final ctrl = TextEditingController(text: initialValue);
    final saved = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: ctrl,
                obscureText: obscure,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: hint,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (presets.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final p in presets)
                      ActionChip(
                        label: Text(p.$1, style: const TextStyle(fontSize: 12)),
                        onPressed: () => ctrl.text = p.$2,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (saved != null) {
      await GStorage.setting.put(storageKey, saved);
      if (mounted) setState(() {});
    }
  }

  String _maskKey(String key) {
    final k = key.trim();
    if (k.isEmpty) return '未设置';
    if (k.length <= 8) return '••••••••';
    return '${k.substring(0, 4)}••••${k.substring(k.length - 4)}';
  }

  Future<void> _selectMaxChars() async {
    final current = AiSubtitleMaxChars.fromCount(Pref.aiSubtitleMaxChars);
    final selected = await showDialog<AiSubtitleMaxChars>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('单条字幕最长字数'),
        children: [
          for (final item in AiSubtitleMaxChars.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, item),
              child: Row(
                children: [
                  Expanded(child: Text(item.label)),
                  if (item == current)
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: ColorScheme.of(context).primary,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null && selected != current) {
      await GStorage.setting.put(
        SettingBoxKey.aiSubtitleMaxChars,
        selected.count,
      );
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return SimpleScaffold(
      appBar: widget.showAppBar && !Revamp.enabled
          ? AppBar(title: const Text('AI 字幕'))
          : null,
      body: RevampLargeTitle(
        title: 'AI 字幕',
        body: ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewPaddingOf(context).bottom + 24,
          ),
          children: [
            _buildSectionTitle(context, '识别设置'),
            RevampGroup(
              margin: const EdgeInsets.symmetric(horizontal: UiSpace.page),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.subtitles_outlined),
                    title: const Text('启用 AI 字幕'),
                    subtitle: const Text('无官方字幕时允许调用云端 API 生成字幕'),
                    value: Pref.aiSubtitleEnabled,
                    onChanged: (v) async {
                      await GStorage.setting.put(
                        SettingBoxKey.aiSubtitleEnabled,
                        v,
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.translate_rounded),
                    title: const Text('识别语言'),
                    subtitle: Text(
                      AiSubtitleLang.fromCode(Pref.aiSubtitleLang).label,
                    ),
                    onTap: _selectLang,
                  ),
                  ListTile(
                    leading: const Icon(Icons.short_text_rounded),
                    title: const Text('单条字幕最长字数'),
                    subtitle: Text(
                      AiSubtitleMaxChars.fromCount(
                        Pref.aiSubtitleMaxChars,
                      ).label,
                    ),
                    onTap: _selectMaxChars,
                  ),
                ],
              ),
            ),
            _buildSectionTitle(context, '云端 API 设置（OpenAI Whisper 兼容）'),
            RevampGroup(
              margin: const EdgeInsets.symmetric(horizontal: UiSpace.page),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.link_rounded),
                    title: const Text('API 地址'),
                    subtitle: Text(
                      Pref.aiSubtitleCloudUrl,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _editCloudText(
                      title: '云端 API 地址',
                      storageKey: SettingBoxKey.aiSubtitleCloudUrl,
                      initialValue: Pref.aiSubtitleCloudUrl,
                      hint: 'https://api.openai.com/v1',
                      presets: const [
                        ('OpenAI', 'https://api.openai.com/v1'),
                        ('Groq', 'https://api.groq.com/openai/v1'),
                        ('硅基流动', 'https://api.siliconflow.cn/v1'),
                      ],
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.key_rounded),
                    title: const Text('API Key'),
                    subtitle: Text(_maskKey(Pref.aiSubtitleCloudKey)),
                    onTap: () => _editCloudText(
                      title: '云端 API Key',
                      storageKey: SettingBoxKey.aiSubtitleCloudKey,
                      initialValue: Pref.aiSubtitleCloudKey,
                      hint: 'sk-...',
                      obscure: true,
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.model_training_outlined),
                    title: const Text('识别模型'),
                    subtitle: Text(Pref.aiSubtitleCloudModel),
                    onTap: () => _editCloudText(
                      title: '云端识别模型',
                      storageKey: SettingBoxKey.aiSubtitleCloudModel,
                      initialValue: Pref.aiSubtitleCloudModel,
                      hint: 'whisper-1',
                      presets: const [
                        ('whisper-1', 'whisper-1'),
                        ('whisper-large-v3-turbo', 'whisper-large-v3-turbo'),
                        ('SenseVoiceSmall', 'FunAudioLLM/SenseVoiceSmall'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _buildSectionTitle(context, '本地字幕缓存'),
            RevampGroup(
              margin: const EdgeInsets.symmetric(horizontal: UiSpace.page),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.data_usage_outlined),
                    title: const Text('字幕缓存上限'),
                    subtitle: Text(
                      '当前上限：${AiSubtitleCacheLimit.fromMb(Pref.aiSubtitleCacheLimitMb).label}（超出后自动清理最旧缓存）',
                    ),
                    onTap: _selectCacheLimit,
                  ),
                  Obx(
                    () => ListTile(
                      leading: const Icon(Icons.folder_open_outlined),
                      title: const Text('查看字幕缓存'),
                      subtitle: Text(
                        '已缓存 ${_service.cacheFileCount.value} 个文件（${AiSubtitleService.formatBytes(_service.cacheSizeBytes.value)}）',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await Get.to(() => const _AiSubtitleCachePage());
                        _service.refreshStats();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: ColorScheme.of(context).primary,
      ),
    ),
  );
}

class _AiSubtitleCachePage extends StatefulWidget {
  const _AiSubtitleCachePage();

  @override
  State<_AiSubtitleCachePage> createState() => _AiSubtitleCachePageState();
}

class _AiSubtitleCachePageState extends State<_AiSubtitleCachePage> {
  final AiSubtitleService _service = AiSubtitleService.to;
  late List<AiSubtitleCacheEntry> _entries;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _entries = _service.listCachedSubtitles();
  }

  String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')} '
        '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _viewEntry(AiSubtitleCacheEntry entry) async {
    final segments = _service.loadCachedSubtitles(entry.cacheKey) ?? const [];
    final preview = segments.isEmpty
        ? '（空字幕文件）'
        : segments
              .map(
                (s) =>
                    '[${_fmtClock(s.startSec)} - ${_fmtClock(s.endSec)}] ${s.text}',
              )
              .join('\n');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          entry.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 360,
          child: SingleChildScrollView(
            child: SelectableText(
              preview,
              style: const TextStyle(fontSize: 13, height: 1.45),
            ),
          ),
        ),
        actions: [
          if (segments.isNotEmpty)
            TextButton(
              onPressed: () {
                Clipboard.setData(
                  ClipboardData(text: AiSubtitleSegment.toSrt(segments)),
                );
                SmartDialog.showToast('已复制 SRT 字幕到剪贴板');
              },
              child: const Text('复制 SRT'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  static String _fmtClock(double sec) {
    final s = sec.round().clamp(0, 359999);
    final m = s ~/ 60;
    final rem = s % 60;
    return '${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  Future<void> _deleteEntry(AiSubtitleCacheEntry entry) async {
    await _service.deleteCachedSubtitle(entry.cacheKey);
    if (mounted) {
      setState(_reload);
    }
  }

  Future<void> _clearAll() async {
    if (_entries.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空全部字幕缓存？'),
        content: Text('将删除本地 ${_entries.length} 条 AI 字幕缓存文件。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.clearCache();
      if (mounted) {
        setState(_reload);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = ColorScheme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('字幕缓存管理'),
        actions: [
          if (_entries.isNotEmpty)
            IconButton(
              tooltip: '清空全部',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: _clearAll,
            ),
        ],
      ),
      body: _entries.isEmpty
          ? Center(
              child: Text(
                '暂无本地 AI 字幕缓存',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            )
          : ListView.separated(
              padding: EdgeInsets.only(
                top: 8,
                bottom: MediaQuery.viewPaddingOf(context).bottom + 24,
              ),
              itemCount: _entries.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 16),
              itemBuilder: (context, index) {
                final entry = _entries[index];
                return ListTile(
                  leading: const Icon(Icons.subtitles_outlined),
                  title: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    '${entry.segmentCount} 句 · ${AiSubtitleService.formatBytes(entry.sizeBytes)} · ${_formatDate(entry.updatedAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: '删除',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _deleteEntry(entry),
                  ),
                  onTap: () => _viewEntry(entry),
                );
              },
            ),
    );
  }
}
