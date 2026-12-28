import 'package:flutter/material.dart';

import '../lyrics/lrclib.dart';
import '../session.dart';

const _step = Duration(milliseconds: 250);

class LyricsScreen extends StatelessWidget {
  const LyricsScreen({super.key, required this.session});
  final LyricsSession session;

  void _openPicker(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => _VersionPicker(session: session),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final track = session.track;
          return Scaffold(
            appBar: AppBar(
              backgroundColor: Colors.black,
              title: track == null
                  ? const Text('Halo Lyrics')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text(track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
              actions: [
                if (track != null)
                  IconButton(
                    tooltip: 'Choose other lyrics',
                    icon: const Icon(Icons.manage_search),
                    onPressed: () => _openPicker(context),
                  ),
              ],
            ),
            body: SafeArea(child: _body(context)),
          );
        },
      );

  Widget _body(BuildContext context) {
    if (!session.authorized) {
      return const _Message(
        'This app needs to see what the Music app is playing.\n\n'
        'Open Settings, then Apps, Halo Lyrics, and turn on Media & Apple Music.',
      );
    }
    return switch (session.status) {
      LyricsStatus.idle => const _Message('Play a song in the Music app.'),
      LyricsStatus.loading => const Center(child: CircularProgressIndicator()),
      LyricsStatus.missing => _Message(
          'No synced lyrics found for this song.',
          action: 'Search by hand',
          onAction: () => _openPicker(context),
        ),
      LyricsStatus.failed =>
        _Message(session.error, action: 'Try again', onAction: session.loadLyrics),
      LyricsStatus.ready => Column(
          children: [
            if (session.lengthMismatch case final gap?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'These lyrics are for a recording ${gap.abs().round()} s '
                  '${gap > 0 ? 'longer' : 'shorter'}. The timing may be off.',
                  style: TextStyle(color: Theme.of(context).colorScheme.primary),
                ),
              ),
            Expanded(
              child: _LineList(
                key: ValueKey((session.track?.key, session.version?.id)),
                session: session,
              ),
            ),
            _TimingBar(session: session),
          ],
        ),
    };
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              if (action != null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: onAction, child: Text(action!)),
              ],
            ],
          ),
        ),
      );
}

class _LineList extends StatefulWidget {
  const _LineList({super.key, required this.session});
  final LyricsSession session;

  @override
  State<_LineList> createState() => _LineListState();
}

class _LineListState extends State<_LineList> {
  late final List<GlobalKey> _keys = [for (final _ in widget.session.lines) GlobalKey()];
  int _shown = -2;

  void _follow() {
    final current = widget.session.current;
    if (current == _shown) return;
    _shown = current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _keys.isEmpty ? null : _keys[current < 0 ? 0 : current].currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(target,
          alignment: 0.4, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    _follow();
    // A plain column, so that every line has a position to scroll to.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: box.maxHeight * 0.4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < session.lines.length; i++)
              GestureDetector(
                key: _keys[i],
                behavior: HitTestBehavior.opaque,
                onLongPress: () {
                  session.syncTo(i);
                  Feedback.forLongPress(context);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    session.lines[i].text.isEmpty ? '♪' : session.lines[i].text,
                    style: TextStyle(
                      fontSize: 28,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: i == session.current
                          ? Colors.white
                          : i == session.current + 1
                              ? Colors.white70
                              : Colors.white30,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimingBar extends StatelessWidget {
  const _TimingBar({required this.session});
  final LyricsSession session;

  @override
  Widget build(BuildContext context) {
    final seconds = session.shift.inMilliseconds / 1000;
    final label = seconds == 0
        ? 'On time'
        : '${seconds.abs().toStringAsFixed(2)} s ${seconds < 0 ? 'earlier' : 'later'}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                    onPressed: () => session.nudge(-_step), child: const Text('Earlier')),
              ),
              SizedBox(
                width: 130,
                child: TextButton(
                  onPressed: seconds == 0 ? null : session.resetShift,
                  child: Text(label, textAlign: TextAlign.center),
                ),
              ),
              Expanded(
                child: FilledButton.tonal(
                    onPressed: () => session.nudge(_step), child: const Text('Later')),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Hold a line as it is sung to line up the lyrics.'
            '${session.romanized ? ' Romanized automatically.' : ''}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _VersionPicker extends StatefulWidget {
  const _VersionPicker({required this.session});
  final LyricsSession session;

  @override
  State<_VersionPicker> createState() => _VersionPickerState();
}

class _VersionPickerState extends State<_VersionPicker> {
  late final _track = widget.session.track!;
  late final _text = TextEditingController(
    text: widget.session.status == LyricsStatus.missing
        ? cleanTitle(_track.title)
        : '${cleanTitle(_track.title)} ${primaryArtist(_track.artist)}',
  );
  late Future<List<LyricsVersion>> _results = _search();

  Future<List<LyricsVersion>> _search() =>
      widget.session.lrclib.searchText(_text.text.trim(), _track.duration);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _length(double s) => '${s ~/ 60}:${(s.round() % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          children: [
            TextField(
              controller: _text,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: 'Song and artist',
                helperText: 'This recording is ${_length(_track.duration)} long',
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => setState(() => _results = _search()),
            ),
            Expanded(
              child: FutureBuilder(
                future: _results,
                builder: (context, result) {
                  if (result.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (result.hasError) return _Message('${result.error}');
                  final versions = result.data!;
                  if (versions.isEmpty) return const _Message('No synced lyrics found.');
                  return ListView(
                    children: [
                      for (final v in versions)
                        ListTile(
                          title: Text(v.title),
                          subtitle: Text('${v.artist} · ${v.script.name}'),
                          trailing: Text(_length(v.duration)),
                          selected: v.id == widget.session.version?.id,
                          onTap: () {
                            // The song may have changed while this was open.
                            if (widget.session.track?.key == _track.key) widget.session.choose(v);
                            Navigator.pop(context);
                          },
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      );
}
