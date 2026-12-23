import 'package:thadam/features/settings/widgets/account_picker.dart';
import 'package:thadam/core/widgets/design/thadam_nav.dart';
import 'package:flutter/material.dart';
import 'package:thadam/core/widgets/design/thadam_refresh_indicator.dart';
import 'package:flutter_lucide/flutter_lucide.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:thadam/core/theme/thadam_colors.dart';
import 'package:thadam/core/theme/app_typography.dart';
import 'package:thadam/core/constants/app_constants.dart';
import 'package:thadam/core/settings/settings_enums.dart';
import 'package:thadam/features/settings/screens/settings_hub_screen.dart';
import 'package:thadam/features/settings/screens/accounts_settings_screen.dart';
import 'package:thadam/features/settings/widgets/settings_tile.dart';

class ProfileLayout extends StatelessWidget {
  const ProfileLayout({
    super.key,
    required this.provider,
    required this.connected,
    required this.loading,
    required this.onRefresh,
    required this.children,
  });
  final AppServiceProvider provider;
  final bool connected, loading;
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    final actionStyle = MediaQuery.sizeOf(context).width < 410
        ? IconButton.styleFrom(
            minimumSize: const Size(42, 48),
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          )
        : null;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.minimal ? colors.surface : colors.background,
        elevation: 0,
        toolbarHeight: colors.minimal ? 56 : 76,
        titleSpacing: 16,
        title: Text(
          'Profile',
          style: AppTypography.sans(
            color: colors.text,
            fontSize: AppTypography.pageTitleSize(colors.minimal),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            style: actionStyle,
            tooltip: 'Switch account',
            icon: Icon(LucideIcons.arrow_left_right, color: colors.textMuted),
            onPressed: () => showAccountPicker(context),
          ),
          IconButton(
            style: actionStyle,
            icon: Icon(LucideIcons.refresh_cw, color: colors.textMuted),
            onPressed: loading || !connected ? null : onRefresh,
            tooltip: 'Refresh profile',
          ),
          IconButton(
            style: actionStyle,
            icon: Icon(LucideIcons.settings, color: colors.textMuted),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsHubScreen()),
            ),
            tooltip: 'Settings',
          ),
        ],
      ),
      body: ThadamRefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: EdgeInsets.only(
            top: 12,
            bottom: context.bottomBarPadding + 16,
          ),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (loading)
              if (colors.minimal)
                const Center(child: Text('Loading profile…'))
              else
                const LinearProgressIndicator(),

            if (!connected) _buildGuestBanner(context, colors, provider),
            ...children,
            const SizedBox(height: 16),
            const SettingsSectionHeader('ACCOUNT & APP'),
            SettingsTile(
              icon: LucideIcons.users,
              title: '${provider.displayName} account',
              subtitle: 'Manage your ${provider.displayName} connection',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AccountsSettingsScreen(),
                ),
              ),
            ),
            SettingsTile(
              icon: LucideIcons.sliders_horizontal,
              title: 'App Preferences',
              subtitle: 'General, appearance, list customization, content',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsHubScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuestBanner(
    BuildContext context,
    ThadamColors colors,
    AppServiceProvider provider,
  ) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppConstants.cardRadius),
        border: Border.all(color: colors.border, width: 0.5),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: colors.accent.withValues(alpha: 0.15),
            child: Icon(provider.icon, size: 31, color: colors.accent),
          ),
          const SizedBox(height: 16),
          Text(
            'GUEST USER',
            style: AppTypography.display(color: colors.text, fontSize: 18),
          ),
          const SizedBox(height: 6),
          Text(
            'Connect your ${provider.displayName} account in Settings to view your profile and synchronize lists.',
            textAlign: TextAlign.center,
            style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AccountsSettingsScreen(),
                ),
              ).then((_) => onRefresh());
            },
            child: Text('CONNECT ${provider.displayName.toUpperCase()}'),
          ),
        ],
      ),
    );
  }
}

class ProfileIdentity extends StatelessWidget {
  const ProfileIdentity({
    super.key,
    required this.provider,
    required this.name,
    this.avatarUrl,
    this.banner,
    this.handle,
  });
  final String provider, name;
  final String? avatarUrl, handle;
  final Widget? banner;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Column(
      children: [
        if (banner != null && colors.minimal)
          Padding(padding: const EdgeInsets.only(bottom: 12), child: banner)
        else if (banner != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: banner,
            ),
          ),
        // User card
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: colors.minimal
              ? const EdgeInsets.symmetric(vertical: 6)
              : const EdgeInsets.all(20),
          decoration: colors.minimal
              ? null
              : BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppConstants.cardRadius),
                  border: Border.all(color: colors.border, width: 0.5),
                ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: (avatarUrl != null && avatarUrl!.isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: avatarUrl!,
                        fadeInDuration: colors.minimal
                            ? Duration.zero
                            : const Duration(milliseconds: 500),
                        fadeOutDuration: colors.minimal
                            ? Duration.zero
                            : const Duration(milliseconds: 1000),
                        width: colors.minimal ? 54 : 64,
                        height: colors.minimal ? 54 : 64,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) =>
                            _avatarPlaceholder(colors, name),
                      )
                    : _avatarPlaceholder(colors, name),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTypography.display(
                        color: colors.text,
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (handle != null)
                      Text(
                        handle!,
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    if (colors.minimal)
                      Text(
                        '$provider · Connected',
                        style: AppTypography.sans(
                          color: colors.textMuted,
                          fontSize: 13,
                        ),
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              provider.toUpperCase(),
                              style: AppTypography.display(
                                color: colors.accent,
                                fontSize: 10,
                              ),
                            ),
                          ),

                          Text(
                            'Connected',
                            style: AppTypography.sans(
                              color: colors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _avatarPlaceholder(ThadamColors colors, String name) {
    return Container(
      width: colors.minimal ? 54 : 64,
      height: colors.minimal ? 54 : 64,
      color: colors.accent.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name[0].toUpperCase() : 'U',
        style: AppTypography.display(color: colors.accent, fontSize: 24),
      ),
    );
  }
}

class ProfileBio extends StatefulWidget {
  const ProfileBio(this.text, {super.key, this.expanded});
  final String text;
  final Widget? expanded;
  @override
  State<ProfileBio> createState() => _ProfileBioState();
}

class _ProfileBioState extends State<ProfileBio> {
  bool _bioExpanded = false;
  @override
  Widget build(BuildContext context) {
    final colors = context.thadamColors;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_bioExpanded && widget.expanded != null)
            widget.expanded!
          else
            Text(
              widget.text,
              maxLines: _bioExpanded ? null : 2,
              overflow: _bioExpanded
                  ? TextOverflow.visible
                  : TextOverflow.ellipsis,
              style: AppTypography.sans(color: colors.textMuted, fontSize: 13),
            ),
          TextButton(
            onPressed: () => setState(() => _bioExpanded = !_bioExpanded),
            child: Text(_bioExpanded ? 'Close' : 'Show more'),
          ),
        ],
      ),
    );
  }
}
