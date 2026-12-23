import 'package:thadam/features/mangabaka/statuses.dart';
import 'package:flutter/material.dart';
import 'package:thadam/features/settings/widgets/settings_picker.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/motion/app_motion.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/features/settings/widgets/list_style_live_preview.dart';

class ListCustomizationScreen extends StatefulWidget {
  const ListCustomizationScreen({super.key});

  @override
  State<ListCustomizationScreen> createState() =>
      _ListCustomizationScreenState();
}

class _ListCustomizationScreenState extends State<ListCustomizationScreen>
    with SingleTickerProviderStateMixin {
  static const double _cardWidth = 108.0;
  static const double _cardStride = 116.0;
  static const Duration _panelSlide = Duration(milliseconds: 320);

  _ScopeTab _tab = _ScopeTab.library;
  late final ScrollController _scrollCtrl;
  late final AnimationController _slideCtrl;
  double _slideSign = 1.0;

  SettingsManager get _s => SettingsManager();

  @override
  void initState() {
    super.initState();
    _scrollCtrl = ScrollController();
    _slideCtrl = AnimationController(
      vsync: this,
      duration: AppMotion.duration(_panelSlide),
      value: 1.0,
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToSelected(animated: false),
    );
  }

  @override
  void dispose() {
    _slideCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  bool get _simkl => _s.activeProvider == AppServiceProvider.simkl;
  bool get _mangaBaka => _s.activeProvider == AppServiceProvider.mangabaka;
  AppListStyle get _currentStyle => _tab == _ScopeTab.library
      ? (_s.separateListStyles
            ? (_mangaBaka ? _s.mangaListStyle : _s.animeListStyle)
            : _s.listStyle)
      : _s.resolvedBrowseListStyle;

  void _setStyle(AppListStyle style) {
    if (_tab == _ScopeTab.library) {
      _s.separateListStyles
          ? (_mangaBaka
                ? _s.setMangaListStyle(style)
                : _s.setAnimeListStyle(style))
          : _s.setListStyle(style);
    } else {
      _s.separateListStyles
          ? _s.setBrowseListStyle(style)
          : _s.setListStyle(style);
    }
  }

  int get _currentCols => _tab == _ScopeTab.library
      ? (_mangaBaka
            ? _s.resolvedMangaGridColumnCount
            : _s.resolvedAnimeGridColumnCount)
      : _s.resolvedBrowseGridColumnCount;

  void _setCols(int v) {
    if (_tab == _ScopeTab.library) {
      _s.separateGridColumnCounts
          ? (_mangaBaka
                ? _s.setMangaGridColumnCount(v)
                : _s.setAnimeGridColumnCount(v))
          : _s.setGridColumnCount(v);
    } else {
      _s.separateGridColumnCounts
          ? _s.setBrowseGridColumnCount(v)
          : _s.setGridColumnCount(v);
    }
  }

  void _switchTab(_ScopeTab tab) {
    if (tab == _tab) return;
    setState(() {
      _slideSign = tab == _ScopeTab.browse ? 1.0 : -1.0;
      _tab = tab;
    });
    _slideCtrl.forward(from: 0.0);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToSelected(animated: false),
    );
  }

  void _scrollToSelected({bool animated = true}) {
    if (!_scrollCtrl.hasClients) return;
    final index = AppListStyle.values.indexOf(_currentStyle);
    if (index == -1) return;
    final target =
        (index * _cardStride -
                MediaQuery.sizeOf(context).width / 2 +
                _cardWidth / 2)
            .clamp(0.0, _scrollCtrl.position.maxScrollExtent);
    if (animated && !_s.minimalDesign) {
      _scrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    } else {
      _scrollCtrl.jumpTo(target);
    }
  }

  bool get _hasSeparation =>
      _s.separateListStyles || _s.separateGridColumnCounts;

  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        surfaceTintColor: Colors.transparent,
        title: const Text('LIST CUSTOMIZATION'),
      ),
      body: ListenableBuilder(
        listenable: _s,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (_hasSeparation) ...[
                _ScopeTabSelector(
                  active: _tab,
                  onChanged: _switchTab,
                  colors: colors,
                ),
                const SizedBox(height: 8),
              ],
              ClipRect(
                child: AnimatedBuilder(
                  animation: _slideCtrl,
                  builder: (context, child) {
                    final t = Curves.easeOutCubic.transform(_slideCtrl.value);
                    return Opacity(
                      opacity: t,
                      child: FractionalTranslation(
                        translation: Offset(_slideSign * (1.0 - t), 0),
                        child: child,
                      ),
                    );
                  },
                  child: _buildPanel(colors),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPanel(ThadamColors colors) {
    final style = _currentStyle;
    final cols = _currentCols;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: AppMotion.duration(const Duration(milliseconds: 300)),
          curve: Curves.easeInOutCubic,
          alignment: Alignment.topCenter,
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: AppMotion.duration(const Duration(milliseconds: 250)),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child: ListStyleLivePreview(
                key: ValueKey(
                  '${style.name}_${_s.showProgressInList}_'
                  '${_s.showRemainingProgress}_'
                  '${_s.showQuickProgress}_${_s.showScoreInList}_'
                  '${_s.showAiringInList}_${cols}_${_s.compactGridTitleRows}',
                ),
                style: style,
                gridColumnCount: cols,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          style.displayName,
          style: AppTypography.sans(
            color: colors.text,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 200,
          child: ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(scrollbars: false),
            child: ListView.separated(
              controller: _scrollCtrl,
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.zero,
              itemCount: AppListStyle.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final s = AppListStyle.values[i];
                final selected = s == style;
                return GestureDetector(
                  onTap: () {
                    _setStyle(s);
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => _scrollToSelected(),
                    );
                  },
                  child: SizedBox(
                    width: 108,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 100,
                          height: 160,
                          decoration: BoxDecoration(
                            color: colors.background,
                            borderRadius: BorderRadius.circular(
                              AppConstants.denseRadius,
                            ),
                            border: Border.all(
                              color: selected
                                  ? colors.accent
                                  : colors.border.withValues(alpha: 0.5),
                              width: selected ? 3 : 1,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(
                              selected
                                  ? AppConstants.denseRadius - 3
                                  : AppConstants.denseRadius - 1,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(selected ? 6 : 8),
                              child: _Thumbnail(style: s, colors: colors),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          s.displayName,
                          style: AppTypography.sans(
                            color: selected ? colors.text : colors.textMuted,
                            fontSize: 10,
                            fontWeight: selected
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 16),
        SettingsGroup(
          title: 'Layout',
          inset: 0,
          children: [
            if (style.isGrid) ...[
              _StepperRow(
                label: _tab == _ScopeTab.library
                    ? 'Library columns'
                    : 'Browse columns',
                value: cols,
                min: 0,
                max: 8,
                minLabel: 'Auto',
                colors: colors,
                onChanged: _setCols,
              ),
              if (style == AppListStyle.compactGrid) ...[
                _StepperRow(
                  label: 'Title rows',
                  value: _s.compactGridTitleRows,
                  min: 1,
                  max: 3,
                  colors: colors,
                  onChanged: _s.setCompactGridTitleRows,
                ),
              ],
            ],
            SettingsSwitchTile(
              icon: LucideIcons.columns_2,
              title: 'Separate Library & Browse styles',
              subtitle: 'Configure list and browse layouts independently.',
              value: _s.separateListStyles,
              onChanged: (v) {
                _s.setSeparateListStyles(v);
                if (!v) _switchTab(_ScopeTab.library);
              },
            ),
            SettingsSwitchTile(
              icon: LucideIcons.grid_3x3,
              title: 'Separate grid column counts',
              subtitle: 'Set different column counts for library and browse.',
              value: _s.separateGridColumnCounts,
              onChanged: (v) {
                _s.setSeparateGridColumnCounts(v);
                if (!v) _switchTab(_ScopeTab.library);
              },
            ),
          ],
        ),
        SettingsGroup(
          title: 'PROGRESS TRACKING',
          inset: 0,
          children: [
            SettingsSwitchTile(
              icon: LucideIcons.chart_column,
              title: 'Show progress',
              subtitle: _mangaBaka
                  ? 'Display chapter count on cards.'
                  : 'Display episode/chapter count on cards.',
              value: _s.showProgressInList,
              onChanged: _s.setShowProgressInList,
            ),
            SettingsSwitchTile(
              icon: LucideIcons.hourglass,
              title: 'Show remaining count',
              subtitle: _mangaBaka
                  ? 'Show how many chapters are left.'
                  : 'Show how many episodes/chapters are left instead of watched.',
              value: _s.showRemainingProgress,
              onChanged: _s.setShowRemainingProgress,
            ),
            SettingsSwitchTile(
              icon: LucideIcons.circle_plus,
              title: 'Show quick progress (+)',
              subtitle:
                  'Show + button on list rows to increment progress quickly.',
              value: _s.showQuickProgress,
              onChanged: _s.setShowQuickProgress,
            ),
            SettingsSwitchTile(
              icon: LucideIcons.star,
              title: 'Show score',
              subtitle: 'Display your score on list cards.',
              value: _s.showScoreInList,
              onChanged: _s.setShowScoreInList,
            ),
            if (!_mangaBaka && !_simkl)
              SettingsSwitchTile(
                icon: LucideIcons.clock,
                title: 'Show airing countdown',
                subtitle: 'Show next episode countdown for airing anime.',
                value: _s.showAiringInList,
                onChanged: _s.setShowAiringInList,
              ),
          ],
        ),
        SettingsGroup(
          title: 'TABS',
          inset: 0,
          children: [
            SettingsSwitchTile(
              icon: LucideIcons.hash,
              title: 'Show tab counts',
              subtitle: 'Show the number of entries on each status tab.',
              value: _s.showListTabCounts,
              onChanged: _s.setShowListTabCounts,
            ),
          ],
        ),
        SettingsGroup(
          title: 'DEFAULT LIST TAB',
          inset: 0,
          children: [
            if (_simkl) ...[
              _DefaultListTabSelector(
                label: 'My List start view',
                value: _s.simklListStart,
                labels: const {
                  'default': 'Use General setting',
                  ...SettingsManager.simklViews,
                },
                onChanged: _s.setSimklListStart,
              ),
              for (final view in SettingsManager.simklViews.entries)
                _DefaultListTabSelector(
                  label: view.value,
                  value: _s.simklTab(view.key),
                  labels: {
                    'ALL': 'All',
                    if (view.key != 'movies') 'CURRENT': 'Watching',
                    'PLANNING': 'Plan to watch',
                    'COMPLETED': 'Completed',
                    if (view.key != 'movies') 'PAUSED': 'On hold',
                    'DROPPED': 'Dropped',
                  },
                  onChanged: (v) => _s.setSimklTab(view.key, v),
                ),
            ] else if (_mangaBaka)
              _DefaultListTabSelector(
                label: 'MangaBaka',
                value: _s.mangaBakaDefaultTab,
                labels: mangaBakaTabs,
                onChanged: _s.setMangaBakaDefaultTab,
              )
            else ...[
              _DefaultListTabSelector(
                label: 'Anime',
                value: _s.animeDefaultTab,
                labels: const {
                  'ALL': 'All',
                  'CURRENT': 'Watching',
                  'PLANNING': 'Plan to watch',
                  'COMPLETED': 'Completed',
                  'PAUSED': 'On hold',
                  'DROPPED': 'Dropped',
                  'REPEATING': 'Rewatching',
                },
                onChanged: _s.setAnimeDefaultTab,
              ),
              _DefaultListTabSelector(
                label: 'Manga',
                value: _s.mangaDefaultTab,
                labels: const {
                  'ALL': 'All',
                  'CURRENT': 'Reading',
                  'PLANNING': 'Plan to read',
                  'COMPLETED': 'Completed',
                  'PAUSED': 'On hold',
                  'DROPPED': 'Dropped',
                  'REPEATING': 'Rereading',
                },
                onChanged: _s.setMangaDefaultTab,
              ),
            ],
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _DefaultListTabSelector extends StatelessWidget {
  final String label;
  final String value;
  final Map<String, String> labels;
  final Future<void> Function(String) onChanged;

  const _DefaultListTabSelector({
    required this.label,
    required this.value,
    required this.labels,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = labels.containsKey(value) ? value : 'ALL';
    return SettingsTile(
      icon: switch (label) {
        'Anime' => LucideIcons.clapperboard,
        'TV series' => LucideIcons.tv,
        'Movies' => LucideIcons.film,
        'My List start view' => LucideIcons.list,
        _ => LucideIcons.book_open,
      },
      title: label,
      subtitle: labels[selected],
      onTap: () => showSettingsPicker<String>(
        context,
        title: label == 'My List start view' ? label : '$label default tab',
        selected: selected,
        options: labels.keys.toList(),
        label: (status) => labels[status]!,
        select: onChanged,
      ),
    );
  }
}

enum _ScopeTab { library, browse }

class _ScopeTabSelector extends StatelessWidget {
  final _ScopeTab active;
  final ValueChanged<_ScopeTab> onChanged;
  final ThadamColors colors;
  const _ScopeTabSelector({
    required this.active,
    required this.onChanged,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final tab in _ScopeTab.values) ...[
          if (tab.index > 0) const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(tab),
              child: AnimatedContainer(
                duration: AppMotion.duration(AppMotion.fast),
                height: 40,
                decoration: BoxDecoration(
                  color: active == tab ? colors.accent : colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(AppConstants.denseRadius),
                ),
                child: Center(
                  child: Text(
                    tab == _ScopeTab.library ? 'LIBRARY' : 'BROWSE',
                    style: AppTypography.display(
                      color: active == tab ? colors.onAccent : colors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final AppListStyle style;
  final ThadamColors colors;
  const _Thumbnail({required this.style, required this.colors});

  @override
  Widget build(BuildContext context) {
    switch (style) {
      case AppListStyle.comfortable:
        return _comfortable();
      case AppListStyle.compact:
        return _compact();
      case AppListStyle.minimalList:
        return _minimal();
      case AppListStyle.coverOnlyGrid:
        return _coverOnlyGrid();
      case AppListStyle.compactGrid:
        return _compactGrid();
    }
  }

  Widget _comfortable() => ListView(
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: List.generate(
      5,
      (_) => Container(
        margin: const EdgeInsets.only(bottom: 5),
        height: 25,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: double.infinity,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(3),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 30,
                    height: 3,
                    decoration: BoxDecoration(
                      color: colors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 22,
                    height: 2,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      for (int i = 0; i < 3; i++) ...[
                        Icon(
                          LucideIcons.star,
                          size: 6,
                          color: colors.star.withValues(alpha: 0.5),
                        ),
                        const SizedBox(width: 1),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _compact() => ListView(
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: List.generate(
      6,
      (_) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        height: 20,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 15,
              height: double.infinity,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(3),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 28,
                    height: 3,
                    decoration: BoxDecoration(
                      color: colors.textMuted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 32,
                    height: 2,
                    decoration: BoxDecoration(
                      color: colors.textMuted.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _minimal() => ListView(
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: List.generate(
      8,
      (_) => Container(
        margin: const EdgeInsets.only(bottom: 3),
        height: 16,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(2),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 12,
              height: double.infinity,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(2),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 34,
              height: 3,
              decoration: BoxDecoration(
                color: colors.textMuted.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _coverOnlyGrid() => GridView.count(
    crossAxisCount: 3,
    mainAxisSpacing: 4,
    crossAxisSpacing: 4,
    childAspectRatio: 0.7,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: List.generate(
      12,
      (_) => Container(
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.1),
            width: 0.5,
          ),
        ),
      ),
    ),
  );

  Widget _compactGrid() => GridView.count(
    crossAxisCount: 3,
    mainAxisSpacing: 4,
    crossAxisSpacing: 4,
    childAspectRatio: 0.62,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    children: List.generate(
      12,
      (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  color: colors.border.withValues(alpha: 0.1),
                  width: 0.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: double.infinity,
            height: 3,
            decoration: BoxDecoration(
              color: colors.textMuted.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
        ],
      ),
    ),
  );
}

class _StepperRow extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final int max;
  final String? minLabel;
  final ThadamColors colors;
  final ValueChanged<int> onChanged;

  const _StepperRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.minLabel,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTypography.sans(
                color: colors.text,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(LucideIcons.circle_minus, color: colors.textMuted),
                onPressed: value > min ? () => onChanged(value - 1) : null,
              ),
              SizedBox(
                width: 32,
                child: Text(
                  value == min && minLabel != null ? minLabel! : '$value',
                  textAlign: TextAlign.center,
                  style: AppTypography.sans(
                    color: colors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                icon: Icon(LucideIcons.circle_plus, color: colors.textMuted),
                onPressed: value < max ? () => onChanged(value + 1) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
