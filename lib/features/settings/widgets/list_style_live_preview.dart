import 'package:thadam/features/list/models/media_list_models.dart';
import 'package:thadam/core/settings/settings_manager.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/derived_layout_builder.dart';
import 'package:thadam/core/widgets/dynamic_row_height_grid.dart';
import 'package:thadam/core/constants/mock_anime_data.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/list/widgets/media_list_card.dart';

/// A live sample of the chosen list style, built from the actual
/// [MediaListCard] the real lists use so the preview matches 1:1.
class ListStyleLivePreview extends StatelessWidget {
  final AppListStyle style;
  final int gridColumnCount;

  /// Width of one auto-sized grid cell plus its spacing, used to work out how
  /// many columns the available width fits.
  static const double _autoColumnExtent = 170;
  static const double _maxCellWidth = 160;
  static const double _cellSpacing = 10;

  const ListStyleLivePreview({
    super.key,
    required this.style,
    required this.gridColumnCount,
  });

  @override
  Widget build(BuildContext context) {
    if (!style.isGrid) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: _item(0),
      );
    }

    if (gridColumnCount == 0) {
      return DerivedLayoutBuilder<int>(
        derive: (constraints) =>
            ((constraints.maxWidth + _cellSpacing) / _autoColumnExtent)
                .ceil()
                .clamp(1, 8),
        builder: (context, columns) => _grid(columns),
      );
    }

    // With a fixed column count, cap the preview at the width those columns
    // would actually occupy so columns don't stretch unnaturally wide.
    final width =
        gridColumnCount * _maxCellWidth +
        (gridColumnCount - 1) * _cellSpacing +
        24.0;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: _grid(gridColumnCount),
      ),
    );
  }

  /// One row of sample cells — enough to show the column rhythm without
  /// turning the preview into a page of its own.
  Widget _grid(int columns) {
    final itemCount = columns > 0 ? columns : 3;

    // The compact grid sizes rows to their tallest cell, so it needs the
    // dynamic-height grid rather than a fixed aspect ratio.
    if (style == AppListStyle.compactGrid) {
      return DynamicRowHeightGrid(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        crossAxisCount: itemCount,
        crossAxisSpacing: _cellSpacing,
        mainAxisSpacing: _cellSpacing,
        itemCount: itemCount,
        itemBuilder: (context, index) => _item(index),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 8),
      gridDelegate: gridColumnCount > 0
          ? SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: gridColumnCount,
              childAspectRatio: 0.68,
              crossAxisSpacing: _cellSpacing,
              mainAxisSpacing: _cellSpacing,
            )
          : SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: _maxCellWidth,
              childAspectRatio: 0.68,
              crossAxisSpacing: _cellSpacing,
              mainAxisSpacing: _cellSpacing,
            ),
      itemCount: itemCount,
      itemBuilder: (context, index) => _item(index),
    );
  }

  Widget _item(int index) => MediaListCard(
    entry: SettingsManager().activeProvider == AppServiceProvider.mangabaka
        ? const MediaListEntry(
            id: 0,
            mediaId: 0,
            status: 'CURRENT',
            score: 8.8,
            progress: 19,
            progressVolumes: 2,
            repeat: 0,
            title: 'Black Clover',
            coverImage: 'assets/images/series_preview_cover.jpg',
            type: 'MANGA',
            chapters: 50,
          )
        : mockAnimeList[index % mockAnimeList.length],
    style: style,
    padding: const EdgeInsets.symmetric(vertical: 2),
  );
}
