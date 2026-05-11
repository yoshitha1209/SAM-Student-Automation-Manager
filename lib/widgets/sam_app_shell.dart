import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';
import '../screens/role_selection_screen.dart';
import 'keep_alive_child.dart';

/// One page inside the global SAM shell.
class SamShellPage {
  const SamShellPage({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;
}

/// App-wide navigation shell.
/// - Bottom bar shows the first 4 pages + a "More" button.
/// - "More" opens a drawer listing every page.
/// - Logout is always in the drawer (never clutters the bottom bar).
class SamAppShell extends StatefulWidget {
  const SamAppShell({
    super.key,
    required this.profile,
    required this.authService,
    required this.roleLabel,
    required this.pages,
    this.headerGradientColors,
    this.avatarIcon = Icons.person_rounded,
    this.initialIndex = 0,
    this.onIndexChanged,
  });

  final UserProfile profile;
  final AuthService authService;
  final String roleLabel;
  final List<SamShellPage> pages;
  final List<Color>? headerGradientColors;
  final IconData avatarIcon;
  final int initialIndex;
  final void Function(int)? onIndexChanged;

  @override
  State<SamAppShell> createState() => _SamAppShellState();
}

class _SamAppShellState extends State<SamAppShell> {
  late int _index;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey();

  static const int _pinned = 4;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
  }

  @override
  void didUpdateWidget(SamAppShell old) {
    super.didUpdateWidget(old);
    if (widget.initialIndex != old.initialIndex) {
      _index = widget.initialIndex;
    }
  }

  List<Color> get _colors =>
      widget.headerGradientColors ??
      [
        Theme.of(context).colorScheme.primary,
        Theme.of(context).colorScheme.primary.withValues(alpha: 0.75),
      ];

  Future<void> _logout() async {
    await widget.authService.logout();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        RoleSelectionScreen.routeName,
        (route) => false,
      );
    }
  }

  void _go(int i) {
    setState(() => _index = i);
    widget.onIndexChanged?.call(i);
    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.pages;
    final accent = _colors.first;

    // Bottom bar items: first _pinned pages + "More"
    final bottomPages = pages.take(_pinned).toList();
    // Current bottom-bar index: if _index >= _pinned, highlight "More"
    final bottomIndex = _index < _pinned ? _index : _pinned;

    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        title: Text(pages[_index].title),
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      drawer: _AppDrawer(
        pages: pages,
        currentIndex: _index,
        profile: widget.profile,
        roleLabel: widget.roleLabel,
        avatarIcon: widget.avatarIcon,
        accentColors: _colors,
        onSelect: _go,
        authService: widget.authService,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: bottomIndex,
        onDestinationSelected: (i) {
          if (i == _pinned) {
            // "More" tapped — open drawer
            _scaffoldKey.currentState?.openDrawer();
          } else {
            _go(i);
          }
        },
        destinations: [
          for (final p in bottomPages)
            NavigationDestination(icon: Icon(p.icon), label: p.title),
          const NavigationDestination(
            icon: Icon(Icons.grid_view_rounded),
            label: 'More',
          ),
        ],
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              _colors.first.withValues(alpha: 0.08),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: IndexedStack(
          index: _index,
          children: pages
              .map((p) => KeepAliveChild(child: p.child))
              .toList(growable: false),
        ),
      ),
    );
  }
}

// ─── Drawer ───────────────────────────────────────────────────────────────────
class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.pages,
    required this.currentIndex,
    required this.profile,
    required this.roleLabel,
    required this.avatarIcon,
    required this.accentColors,
    required this.onSelect,
    required this.authService,
  });

  final List<SamShellPage> pages;
  final int currentIndex;
  final UserProfile profile;
  final String roleLabel;
  final IconData avatarIcon;
  final List<Color> accentColors;
  final void Function(int) onSelect;
  final AuthService authService;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          // ── Header ──────────────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 20,
              left: 20,
              right: 20,
              bottom: 20,
            ),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: accentColors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
                child: Icon(avatarIcon, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile.name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                      Text(roleLabel,
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 12)),
                      if (profile.classIds.isNotEmpty)
                        Text(profile.classIds.join(', '),
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 11)),
                    ]),
              ),
            ]),
          ),

          // ── Nav items ────────────────────────────────────────────────────
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: pages.length,
              itemBuilder: (context, i) {
                final p = pages[i];
                final selected = i == currentIndex;
                final accent = accentColors.first;
                return ListTile(
                  leading: Icon(p.icon,
                      color: selected ? accent : null, size: 22),
                  title: Text(p.title,
                      style: TextStyle(
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.normal,
                          color: selected ? accent : null,
                          fontSize: 14)),
                  selected: selected,
                  selectedTileColor: accent.withValues(alpha: 0.08),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  onTap: () => onSelect(i),
                );
              },
            ),
          ),

          // ── Logout ───────────────────────────────────────────────────────
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: Colors.red),
            title: const Text('Logout',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
            onTap: () async {
              // Show confirmation dialog
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Logout'),
                  content: const Text('Are you sure you want to logout?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Logout', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
              
              if (confirmed == true) {
                try {
                  // Clear session
                  await SessionService.instance.clearSession();
                  // Sign out from Firebase
                  await authService.logout();
                  // Navigate to role selection
                  if (context.mounted) {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      RoleSelectionScreen.routeName,
                      (route) => false,
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error during logout: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              }
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// ─── Misc reusable tabs ───────────────────────────────────────────────────────
class SamProfileTab extends StatelessWidget {
  const SamProfileTab({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Your profile',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          _tile(context, 'Email', profile.email),
          _tile(context, 'Name', profile.name),
          _tile(context, 'Phone', profile.phoneNumber ?? '—'),
          _tile(context, 'Admission No', profile.admissionNo ?? '—'),
          _tile(context, 'Roles', profile.roles.join(', ')),
          _tile(context, 'Classes',
              profile.classIds.isEmpty ? '—' : profile.classIds.join(', ')),
        ],
      ),
    );
  }

  static Widget _tile(BuildContext context, String label, String value) =>
      Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: ListTile(
          title: Text(label,
              style: Theme.of(context).textTheme.labelMedium),
          subtitle: Text(value,
              style: Theme.of(context).textTheme.bodyLarge),
        ),
      );
}

class SamPlaceholderTab extends StatelessWidget {
  const SamPlaceholderTab({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.construction_rounded,
            size: 56, color: Theme.of(context).colorScheme.outline),
        const SizedBox(height: 16),
        Text(title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium),
      ]),
    );
  }
}
