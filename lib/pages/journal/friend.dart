import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:onexray/core/db/database/database.dart';
import 'package:onexray/l10n/localizations/app_localizations.dart';
import 'package:onexray/pages/connect/repair/step_ring.dart';
import 'package:onexray/pages/connect/repair/step_row.dart';
import 'package:onexray/pages/journal/frame.dart';
import 'package:onexray/pages/servers/key/key_art.dart';
import 'package:onexray/pages/shared/share/controller.dart';
import 'package:onexray/pages/shared/share/params.dart';
import 'package:onexray/pages/theme/font.dart';
import 'package:onexray/service/journal/achievements.dart';
import 'package:onexray/service/servers/catalog.dart';
import 'package:shadcn_ui/shadcn_ui.dart' show LucideIcons;

typedef FriendKey = ({SharePageParams params, String name});

/// A key as a QR code for another phone's first run.
class FriendPage extends StatefulWidget {
  const FriendPage({super.key, this.loadKeys, this.share, this.awards});

  final Future<List<FriendKey>> Function()? loadKeys;
  final ShareController Function(SharePageParams)? share;
  final Achievements? awards;

  static Future<List<FriendKey>> _keys() async {
    final catalog = await ServerCatalog.read(AppDatabase());
    return [
      for (final source in catalog.sources)
        (
          params: SharePageParams(ShareType.subscription, source.id),
          name: source.name,
        ),
      for (final row in catalog.servers)
        if (ServerCatalog.isManual(row) && catalog.outboundEligible(row))
          (
            params: SharePageParams(ShareType.config, row.id),
            name: catalog.display(row).name,
          ),
    ];
  }

  @override
  State<FriendPage> createState() => _FriendPageState();
}

class _FriendPageState extends State<FriendPage> {
  late final Future<List<FriendKey>> _keys =
      (widget.loadKeys ?? FriendPage._keys)();
  int _selected = 0;
  ShareController? _share;

  @override
  void dispose() {
    unawaited(_share?.close());
    super.dispose();
  }

  Future<void> _show(FriendKey key) async {
    final share = (widget.share ?? ShareController.new)(key.params);
    setState(() => _share = share);
    if (share.state.loading) {
      await share.stream.firstWhere((state) => !state.loading);
    }
    if (!mounted || _share != share) return;
    share.toggleQr();
    unawaited(
      (widget.awards ?? Achievements.instance).count(Achievement.friend),
    );
  }

  void _hide() {
    unawaited(_share?.close());
    setState(() => _share = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return FutureBuilder(
      future: _keys,
      builder: (context, snapshot) {
        final keys = snapshot.data;
        return JournalFrame(
          title: l.tileFriend,
          children: keys == null
              ? [
                  if (snapshot.hasError)
                    JournalNote(l.prototypeTemporarilyUnavailable)
                  else
                    const Center(child: CircularProgressIndicator()),
                ]
              : keys.isEmpty
              ? [
                  const Center(child: KeyArt()),
                  JournalHeading(title: l.friendTitle, detail: l.friendNoKey),
                ]
              : _share == null
              ? _intro(context, l, keys)
              : _code(context, l, keys[_selected]),
        );
      },
    );
  }

  List<Widget> _intro(
    BuildContext context,
    AppLocalizations l,
    List<FriendKey> keys,
  ) => [
    const SizedBox(height: 4),
    const Center(child: KeyArt()),
    JournalHeading(title: l.friendTitle, detail: l.friendHint),
    if (keys.length > 1)
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final (index, key) in keys.indexed)
            ChoiceChip(
              shape: const StadiumBorder(),
              label: Text(key.name),
              selected: index == _selected,
              onSelected: (_) => setState(() => _selected = index),
            ),
        ],
      ),
    FilledButton.icon(
      key: const ValueKey('friend-show'),
      style: FilledButton.styleFrom(minimumSize: journalButtonSize),
      onPressed: () => unawaited(_show(keys[_selected])),
      icon: const Icon(LucideIcons.qrCode, size: 20),
      label: Text(l.friendShow),
    ),
    JournalNote(l.friendLimit),
  ];

  List<Widget> _code(BuildContext context, AppLocalizations l, FriendKey key) =>
      [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              spacing: 14,
              children: [
                BlocBuilder<ShareController, SharePageState>(
                  bloc: _share,
                  builder: (context, state) {
                    final failure = state.linkError.isNotEmpty
                        ? state.linkError
                        : state.qrError;
                    if (failure.isNotEmpty) return JournalNote(failure);
                    final code = state.qrCode;
                    return ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 300),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: code == null
                            ? const Center(child: CircularProgressIndicator())
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: Image.memory(
                                  code,
                                  key: const ValueKey('friend-code'),
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                      ),
                    );
                  },
                ),
                Text(
                  l.friendKey(key.name),
                  textAlign: TextAlign.center,
                  style: AppTypography.panelTitle,
                ),
              ],
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Column(
              children: [
                for (final step in [
                  l.friendStepInstall,
                  l.friendStepScan,
                  l.friendStepPoint,
                ])
                  StepRow(state: RingPart.done, title: step),
              ],
            ),
          ),
        ),
        OutlinedButton(
          key: const ValueKey('friend-hide'),
          style: OutlinedButton.styleFrom(minimumSize: journalButtonSize),
          onPressed: _hide,
          child: Text(l.friendHide),
        ),
      ];
}
