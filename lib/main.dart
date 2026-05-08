import 'dart:async';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const MusicPlayer(),
    );
  }
}

class MusicPlayer extends StatefulWidget {
  const MusicPlayer({super.key});

  @override
  State<MusicPlayer> createState() => _MusicPlayerState();
}

class _MusicPlayerState extends State<MusicPlayer>
    with SingleTickerProviderStateMixin {
  final AudioPlayer _player = AudioPlayer();

  String? _filePath;
  String _fileName = 'no track loaded';
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnim;

  // lo-fi palette
  static const _bg = Color(0xFF1A1625);
  static const _card = Color(0xFF241E35);
  static const _accent = Color(0xFFB5DEFF);
  static const _rose = Color(0xFFFF8FA3);
  static const _muted = Color(0xFF9B8BB4);

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          _pulseController.reverse();
        } else if (s == AnimationStatus.dismissed && _isPlaying) {
          _pulseController.forward();
        }
      });

    _pulseAnim = Tween(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _player.onDurationChanged.listen((d) {
      setState(() => _duration = d);
    });

    _player.onPositionChanged.listen((p) {
      setState(() => _position = p);
    });

    _player.onPlayerStateChanged.listen((state) {
      setState(() => _isPlaying = state == PlayerState.playing);
      if (_isPlaying) {
        _pulseController.forward();
      } else {
        _pulseController.stop();
        _pulseController.reset();
      }
    });

    _player.onPlayerComplete.listen((_) {
      setState(() {
        _isPlaying = false;
        _position = Duration.zero;
      });
    });
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
    );
    if (result != null && result.files.single.path != null) {
      final path = result.files.single.path!;
      await _player.stop();
      await _player.setSource(DeviceFileSource(path));
      setState(() {
        _filePath = path;
        _fileName = result.files.single.name
            .replaceAll(RegExp(r'\.[^.]+$'), ''); // strip extension
        _position = Duration.zero;
      });
    }
  }

  Future<void> _togglePlay() async {
    if (_filePath == null) {
      await _pickFile();
      return;
    }
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.resume();
    }
  }

  Future<void> _seek(double value) async {
    final pos = Duration(milliseconds: value.toInt());
    await _player.seek(pos);
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void dispose() {
    _player.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = _duration.inMilliseconds > 0
        ? _position.inMilliseconds / _duration.inMilliseconds
        : 0.0;

    return Scaffold(
      backgroundColor: _bg,
      body: Center(
        child: Container(
          width: 380,
          padding: const EdgeInsets.all(36),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: _accent.withOpacity(0.08),
                blurRadius: 60,
                spreadRadius: 10,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── Album art placeholder ──
              ScaleTransition(
                scale: _pulseAnim,
                child: GestureDetector(
                  onTap: _pickFile,
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          _rose.withOpacity(0.3),
                          _accent.withOpacity(0.1),
                          _bg,
                        ],
                      ),
                      border: Border.all(
                        color: _isPlaying
                            ? _rose.withOpacity(0.6)
                            : _muted.withOpacity(0.2),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      _isPlaying ? Icons.music_note : Icons.music_note_outlined,
                      size: 72,
                      color: _isPlaying
                          ? _rose.withOpacity(0.9)
                          : _muted.withOpacity(0.4),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 32),

              // ── Track name ──
              Text(
                _fileName,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                _filePath == null ? 'tap artwork to load a track' : 'local file',
                style: TextStyle(
                  color: _muted.withOpacity(0.6),
                  fontSize: 12,
                  letterSpacing: 1.5,
                ),
              ),

              const SizedBox(height: 28),

              // ── Progress bar ──
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape:
                      const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape:
                      const RoundSliderOverlayShape(overlayRadius: 14),
                  activeTrackColor: _accent,
                  inactiveTrackColor: _muted.withOpacity(0.2),
                  thumbColor: Colors.white,
                  overlayColor: _accent.withOpacity(0.1),
                ),
                child: Slider(
                  value: (_position.inMilliseconds
                          .toDouble()
                          .clamp(0, _duration.inMilliseconds.toDouble())),
                  max: _duration.inMilliseconds.toDouble().clamp(1, double.infinity),
                  onChanged: _seek,
                ),
              ),

              // ── Time labels ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_fmt(_position),
                        style: TextStyle(color: _muted, fontSize: 12)),
                    Text(_fmt(_duration),
                        style: TextStyle(color: _muted, fontSize: 12)),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Controls ──
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Rewind 10s
                  IconButton(
                    onPressed: () =>
                        _seek((_position.inMilliseconds - 10000).clamp(0, double.infinity).toDouble()),
                    icon: const Icon(Icons.replay_10),
                    color: _muted,
                    iconSize: 28,
                  ),

                  const SizedBox(width: 16),

                  // Play/Pause
                  GestureDetector(
                    onTap: _togglePlay,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _accent.withOpacity(0.15),
                        border: Border.all(color: _accent.withOpacity(0.4)),
                      ),
                      child: Icon(
                        _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: _accent,
                        size: 36,
                      ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // Forward 10s
                  IconButton(
                    onPressed: () =>
                        _seek((_position.inMilliseconds + 10000).clamp(0, _duration.inMilliseconds.toDouble()).toDouble()),
                    icon: const Icon(Icons.forward_10),
                    color: _muted,
                    iconSize: 28,
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // ── Open file button ──
              TextButton.icon(
                onPressed: _pickFile,
                icon: Icon(Icons.folder_open_rounded,
                    color: _muted.withOpacity(0.6), size: 16),
                label: Text(
                  'open file',
                  style: TextStyle(
                    color: _muted.withOpacity(0.6),
                    fontSize: 12,
                    letterSpacing: 2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}