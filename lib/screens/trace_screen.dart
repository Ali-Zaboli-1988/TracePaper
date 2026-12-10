import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../font_catalog.dart';

/// وضعیت‌های ممکن صفحه اصلی tracing.
enum TraceStatus {
  initializing,
  ready,
  permissionDenied,
  noCamera,
  error,
}

/// حالت نمایش تصویر مرجع.
enum _DisplayMode { normal, line, invert }

/// پیشوند تصویرهایی که اپ از روی متن می‌سازد.
const String _kGeneratedPrefix = 'tracepaper_text_';

/// پیشوند تصویرهای کپی‌شده از گالری.
const String _kImportedPrefix = 'tracepaper_img_';

/// ترازهای قابل انتخاب برای متن.
const List<TextAlign> _kTextAligns = <TextAlign>[
  TextAlign.right,
  TextAlign.center,
  TextAlign.left,
];

/// متن نمونه در فهرست انتخاب فونت.
const String _kSampleFa = 'خط و نقش';
const String _kSampleEn = 'Trace Paper';

class TraceScreen extends StatefulWidget {
  const TraceScreen({super.key});

  @override
  State<TraceScreen> createState() => _TraceScreenState();
}

class _TraceScreenState extends State<TraceScreen> with WidgetsBindingObserver {
  // ---- دوربین ----
  CameraController? _controller;
  TraceStatus _status = TraceStatus.initializing;
  String _errorMessage = '';
  bool _isBusy = false;
  bool _restartPending = false;
  int _generation = 0;

  bool _torchOn = false;
  bool _focusLocked = false;

  // ---- overlay ----
  final ImagePicker _picker = ImagePicker();
  String? _imagePath;
  double _opacity = 0.5;
  Offset _offset = Offset.zero;
  double _scale = 1.0;
  double _rotation = 0.0;
  double _baseScale = 1.0;
  double _baseRotation = 0.0;
  bool _locked = false;

  // ---- حالت نمایش ----
  _DisplayMode _displayMode = _DisplayMode.normal;
  bool _mirror = false;
  int _quarterTurns = 0;
  bool _showGrid = false;
  bool _controlsVisible = true;

  // ---- تنظیم دقیق ----
  bool _showNudge = false;
  double _nudgeStep = 1.0;

  // ---- متن ----
  final List<AppFont> _fonts = buildFontList();
  String _lastText = '';
  bool _isRendering = false;
  int _inkColorValue = 0xFF000000;
  bool _outline = false;
  bool _thickStroke = false;
  int _alignIndex = 1;
  String _fontFamily = kDefaultFontFamily;
  double _fontSize = 140;
  double _lineHeight = 2.4;

  // ---- ذخیره‌سازی ----
  SharedPreferences? _prefs;
  Directory? _storageDir;
  bool _settingsLoaded = false;
  bool _showHint = false;

  static const String _kImagePath = 'overlay_image_path';
  static const String _kOpacity = 'overlay_opacity';
  static const String _kOffsetX = 'overlay_offset_x';
  static const String _kOffsetY = 'overlay_offset_y';
  static const String _kScale = 'overlay_scale';
  static const String _kRotation = 'overlay_rotation';
  static const String _kLocked = 'overlay_locked';
  static const String _kHintSeen = 'hint_seen';
  static const String _kLastText = 'last_text';
  static const String _kDisplayMode = 'display_mode';
  static const String _kMirror = 'overlay_mirror';
  static const String _kQuarter = 'overlay_quarter_turns';
  static const String _kGrid = 'overlay_grid';
  static const String _kInkColor = 'text_ink_color';
  static const String _kOutline = 'text_outline';
  static const String _kThick = 'text_thick_stroke';
  static const String _kAlign = 'text_align';
  static const String _kNudgeStep = 'nudge_step';
  static const String _kFontFamily = 'text_font_family';
  static const String _kFontSize = 'text_font_size';
  static const String _kLineHeight = 'text_line_height';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable();
    _loadSettings();
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WakelockPlus.disable();
    _generation++;
    _disposeCamera();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      WakelockPlus.disable();
      _generation++;
      if (_controller != null) {
        _disposeCamera();
      }
      if (mounted) {
        setState(() {
          _status = TraceStatus.initializing;
          _torchOn = false;
          _focusLocked = false;
        });
      }
      return;
    }

    if (state == AppLifecycleState.resumed) {
      WakelockPlus.enable();
      if (_controller == null) {
        _startCamera();
      }
    }
  }

  // ---- ذخیره و بازیابی تنظیمات ----

  Future<void> _loadSettings() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    final String? savedPath = prefs.getString(_kImagePath);
    final bool imageStillExists =
        savedPath != null && File(savedPath).existsSync();

    final int modeIndex = prefs.getInt(_kDisplayMode) ?? 0;
    final String savedFamily =
        prefs.getString(_kFontFamily) ?? kDefaultFontFamily;
    final String family = resolveFamily(savedFamily, _fonts);

    setState(() {
      _prefs = prefs;
      _settingsLoaded = true;
      _imagePath = imageStillExists ? savedPath : null;
      _opacity = prefs.getDouble(_kOpacity) ?? 0.5;
      _offset = Offset(
        prefs.getDouble(_kOffsetX) ?? 0.0,
        prefs.getDouble(_kOffsetY) ?? 0.0,
      );
      _scale = prefs.getDouble(_kScale) ?? 1.0;
      _rotation = prefs.getDouble(_kRotation) ?? 0.0;
      _locked = prefs.getBool(_kLocked) ?? false;
      _lastText = prefs.getString(_kLastText) ?? '';
      _displayMode = _DisplayMode
          .values[modeIndex.clamp(0, _DisplayMode.values.length - 1)];
      _mirror = prefs.getBool(_kMirror) ?? false;
      _quarterTurns = (prefs.getInt(_kQuarter) ?? 0) % 4;
      _showGrid = prefs.getBool(_kGrid) ?? false;
      _inkColorValue = prefs.getInt(_kInkColor) ?? 0xFF000000;
      _outline = prefs.getBool(_kOutline) ?? false;
      _thickStroke = prefs.getBool(_kThick) ?? false;
      _alignIndex =
          (prefs.getInt(_kAlign) ?? 1).clamp(0, _kTextAligns.length - 1);
      _nudgeStep = prefs.getDouble(_kNudgeStep) ?? 1.0;
      _fontFamily = family;
      _fontSize = (prefs.getDouble(_kFontSize) ?? 140).clamp(60, 320);
      _lineHeight =
          (prefs.getDouble(_kLineHeight) ?? baseHeightOf(family, _fonts))
              .clamp(1.0, 4.0);
      _showHint = !(prefs.getBool(_kHintSeen) ?? false);
    });
  }

  Future<void> _saveSettings() async {
    final SharedPreferences? prefs = _prefs;
    if (prefs == null) return;

    if (_imagePath == null) {
      await prefs.remove(_kImagePath);
    } else {
      await prefs.setString(_kImagePath, _imagePath!);
    }
    await prefs.setDouble(_kOpacity, _opacity);
    await prefs.setDouble(_kOffsetX, _offset.dx);
    await prefs.setDouble(_kOffsetY, _offset.dy);
    await prefs.setDouble(_kScale, _scale);
    await prefs.setDouble(_kRotation, _rotation);
    await prefs.setBool(_kLocked, _locked);
    await prefs.setInt(_kDisplayMode, _displayMode.index);
    await prefs.setBool(_kMirror, _mirror);
    await prefs.setInt(_kQuarter, _quarterTurns);
    await prefs.setBool(_kGrid, _showGrid);
    await prefs.setDouble(_kNudgeStep, _nudgeStep);
  }

  Future<void> _dismissHint() async {
    setState(() => _showHint = false);
    await _prefs?.setBool(_kHintSeen, true);
  }

  // ---- پوشه دائمی تصویرها ----

  Future<Directory> _getStorageDir() async {
    final Directory? cached = _storageDir;
    if (cached != null) return cached;

    Directory dir;
    try {
      final Directory appRoot = Directory.systemTemp.parent;
      dir = Directory(
        '${appRoot.path}${Platform.pathSeparator}app_flutter'
        '${Platform.pathSeparator}tracepaper_images',
      );
      await dir.create(recursive: true);
    } catch (_) {
      dir = Directory.systemTemp;
    }
    _storageDir = dir;
    return dir;
  }

  Future<void> _deleteIfOwned(String path) async {
    final String name = path.split(Platform.pathSeparator).last;
    final bool owned = name.startsWith(_kGeneratedPrefix) ||
        name.startsWith(_kImportedPrefix);
    if (!owned) return;
    try {
      final File file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // پاک نشدن فایل مشکلی برای کاربر ایجاد نمی‌کند.
    }
  }

  // ---- دوربین ----

  Future<void> _disposeCamera() async {
    final CameraController? controller = _controller;
    _controller = null;
    await controller?.dispose();
  }

  Future<void> _startCamera() async {
    if (_isBusy) {
      _restartPending = true;
      return;
    }
    _isBusy = true;
    final int gen = ++_generation;

    if (mounted) {
      setState(() {
        _status = TraceStatus.initializing;
        _errorMessage = '';
      });
    }

    try {
      final List<CameraDescription> cameras = await availableCameras();
      if (gen != _generation) return;

      if (cameras.isEmpty) {
        _setStatus(TraceStatus.noCamera);
        return;
      }

      final CameraDescription camera = cameras.firstWhere(
        (CameraDescription c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      await _disposeCamera();

      final CameraController controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );

      await controller.initialize();

      if (!mounted || gen != _generation) {
        await controller.dispose();
        return;
      }

      _controller = controller;
      _torchOn = false;
      _focusLocked = false;
      _setStatus(TraceStatus.ready);
    } on CameraException catch (e) {
      if (gen != _generation) return;
      if (e.code == 'CameraAccessDenied' ||
          e.code == 'CameraAccessDeniedWithoutPrompt' ||
          e.code == 'CameraAccessRestricted') {
        _setStatus(TraceStatus.permissionDenied);
        return;
      }
      _errorMessage = e.description == null
          ? 'خطای دوربین: ${e.code}'
          : 'خطای دوربین: ${e.code} - ${e.description}';
      _setStatus(TraceStatus.error);
    } catch (e) {
      if (gen != _generation) return;
      _errorMessage = 'خطای غیرمنتظره: $e';
      _setStatus(TraceStatus.error);
    } finally {
      _isBusy = false;
      if (_restartPending && mounted) {
        _restartPending = false;
        _startCamera();
      }
    }
  }

  void _setStatus(TraceStatus status) {
    if (!mounted) return;
    setState(() => _status = status);
  }

  // ---- کنترل‌های دوربین ----

  Future<void> _toggleTorch() async {
    final CameraController? c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final bool next = !_torchOn;
    try {
      await c.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() => _torchOn = next);
    } catch (_) {
      _showSnack('چراغ قوه در این دستگاه در دسترس نیست.');
    }
  }

  Future<void> _toggleFocusLock() async {
    final CameraController? c = _controller;
    if (c == null || !c.value.isInitialized) return;
    final bool next = !_focusLocked;
    try {
      await c.setFocusMode(next ? FocusMode.locked : FocusMode.auto);
      try {
        await c.setExposureMode(next ? ExposureMode.locked : ExposureMode.auto);
      } catch (_) {
        // برخی دستگاه‌ها قفل نوردهی را پشتیبانی نمی‌کنند.
      }
      if (!mounted) return;
      setState(() => _focusLocked = next);
    } catch (_) {
      _showSnack('قفل فوکوس در این دستگاه پشتیبانی نمی‌شود.');
    }
  }

  // ---- منطق overlay ----

  Future<void> _setOverlayImage(String? newPath) async {
    final String? oldPath = _imagePath;

    setState(() {
      _imagePath = newPath;
      _locked = false;
      if (newPath == null) _showNudge = false;
      _resetTransform();
    });
    await _saveSettings();

    if (oldPath != null && oldPath != newPath) {
      await _deleteIfOwned(oldPath);
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null || !mounted) return;

      // کپی در پوشه دائمی اپ تا با پاک شدن کش از بین نرود.
      final Directory dir = await _getStorageDir();
      final String source = picked.path;
      final int dot = source.lastIndexOf('.');
      final String ext = dot >= 0 ? source.substring(dot) : '.jpg';
      final String dest = '${dir.path}${Platform.pathSeparator}'
          '$_kImportedPrefix${DateTime.now().millisecondsSinceEpoch}$ext';

      String finalPath = source;
      try {
        await File(source).copy(dest);
        finalPath = dest;
      } catch (_) {
        // اگر کپی نشد، از همان مسیر موقت استفاده می‌شود.
      }

      if (!mounted) return;
      await _setOverlayImage(finalPath);
    } catch (e) {
      _showSnack('انتخاب تصویر ناموفق بود: $e');
    }
  }

  Future<void> _createTextImage() async {
    if (_fonts.isEmpty) {
      _showSnack('هیچ فونتی نصب نشده است.');
      return;
    }

    final _TextInputResult? result =
        await showModalBottomSheet<_TextInputResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        return _TextInputSheet(
          fonts: _fonts,
          initialText: _lastText,
          initialColorValue: _inkColorValue,
          initialOutline: _outline,
          initialThick: _thickStroke,
          initialAlignIndex: _alignIndex,
          initialFamily: _fontFamily,
          initialFontSize: _fontSize,
          initialLineHeight: _lineHeight,
        );
      },
    );

    if (result == null || !mounted) return;

    setState(() => _isRendering = true);
    try {
      final String path = await _renderTextToPng(result);
      if (!mounted) return;

      _lastText = result.text;
      _inkColorValue = result.color.toARGB32();
      _outline = result.outline;
      _thickStroke = result.thick;
      _alignIndex = result.alignIndex;
      _fontFamily = result.family;
      _fontSize = result.fontSize;
      _lineHeight = result.lineHeight;

      final SharedPreferences? prefs = _prefs;
      if (prefs != null) {
        await prefs.setString(_kLastText, _lastText);
        await prefs.setInt(_kInkColor, _inkColorValue);
        await prefs.setBool(_kOutline, _outline);
        await prefs.setBool(_kThick, _thickStroke);
        await prefs.setInt(_kAlign, _alignIndex);
        await prefs.setString(_kFontFamily, _fontFamily);
        await prefs.setDouble(_kFontSize, _fontSize);
        await prefs.setDouble(_kLineHeight, _lineHeight);
      }

      await _setOverlayImage(path);
    } catch (e) {
      _showSnack('ساخت تصویر از متن ناموفق بود: $e');
    } finally {
      if (mounted) {
        setState(() => _isRendering = false);
      }
    }
  }

  /// متن را با فونت انتخابی روی بوم شفاف می‌کشد و در پوشه دائمی ذخیره می‌کند.
  Future<String> _renderTextToPng(_TextInputResult input) async {
    final double fontSize = input.fontSize;
    final double maxLineWidth = fontSize * 16;
    // خطوط خوشنویسی از بالا، پایین و کناره‌ها بیرون می‌زنند.
    final double padX = fontSize * 0.65;
    final double padY = fontSize * 0.6;

    final TextStyle style = input.outline
        ? TextStyle(
            fontFamily: input.family,
            fontSize: fontSize,
            height: input.lineHeight,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = fontSize * (input.thick ? 0.05 : 0.025)
              ..strokeJoin = StrokeJoin.round
              ..color = input.color,
          )
        : TextStyle(
            fontFamily: input.family,
            fontSize: fontSize,
            height: input.lineHeight,
            color: input.color,
          );

    final TextPainter painter = TextPainter(
      text: TextSpan(text: input.text, style: style),
      textDirection: TextDirection.rtl,
      textAlign: _kTextAligns[input.alignIndex],
      textWidthBasis: TextWidthBasis.longestLine,
    );
    painter.layout(maxWidth: maxLineWidth);

    final int width = (painter.width + padX * 2).ceil();
    final int height = (painter.height + padY * 2).ceil();

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    painter.paint(canvas, Offset(padX, padY));
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image = await picture.toImage(width, height);
    final ByteData? bytes =
        await image.toByteData(format: ui.ImageByteFormat.png);

    image.dispose();
    picture.dispose();
    painter.dispose();

    if (bytes == null) {
      throw Exception('تبدیل تصویر به PNG انجام نشد.');
    }

    final Directory dir = await _getStorageDir();
    final String fileName =
        '$_kGeneratedPrefix${DateTime.now().millisecondsSinceEpoch}.png';
    final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
    return file.path;
  }

  Future<void> _confirmRemoveImage() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('حذف تصویر مرجع'),
          content: const Text(
            'تصویر از صفحه برداشته می‌شود. فایل اصلی در گالری حذف نمی‌شود.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('حذف'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;
    await _setOverlayImage(null);
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _resetTransform() {
    _offset = Offset.zero;
    _scale = 1.0;
    _rotation = 0.0;
    _quarterTurns = 0;
  }

  void _onScaleStart(ScaleStartDetails details) {
    _baseScale = _scale;
    _baseRotation = _rotation;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      _offset += details.focalPointDelta;
      _scale = (_baseScale * details.scale).clamp(0.1, 10.0);
      _rotation = _baseRotation + details.rotation;
    });
  }

  void _cycleDisplayMode() {
    setState(() {
      final int next = (_displayMode.index + 1) % _DisplayMode.values.length;
      _displayMode = _DisplayMode.values[next];
    });
    _saveSettings();
  }

  // ---- تنظیم دقیق ----

  void _nudgeMove(Offset direction) {
    if (_locked) return;
    setState(() => _offset += direction * _nudgeStep);
  }

  void _nudgeScale(double factor) {
    if (_locked) return;
    setState(() => _scale = (_scale * factor).clamp(0.1, 10.0));
  }

  void _nudgeRotate(double degrees) {
    if (_locked) return;
    setState(() => _rotation += degrees * math.pi / 180);
  }

  double get _totalDegrees {
    final double radians = _rotation + _quarterTurns * (math.pi / 2);
    double deg = radians * 180 / math.pi;
    deg = deg % 360;
    if (deg < 0) deg += 360;
    return deg;
  }

  // ---- رابط کاربری ----

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (!_settingsLoaded) {
      return const _CenterMessage(
        icon: Icons.hourglass_top,
        title: 'در حال بارگذاری',
        message: '',
        showSpinner: true,
      );
    }

    switch (_status) {
      case TraceStatus.initializing:
        return const _CenterMessage(
          icon: Icons.hourglass_top,
          title: 'در حال آماده‌سازی دوربین',
          message: 'لطفاً چند لحظه صبر کنید.',
          showSpinner: true,
        );

      case TraceStatus.permissionDenied:
        return _CenterMessage(
          icon: Icons.no_photography_outlined,
          title: 'دسترسی به دوربین داده نشد',
          message:
              'برای نمایش تصویر کاغذ، TracePaper به دوربین نیاز دارد.\n'
              'اگر دیالوگ مجوز دیگر نمایش داده نمی‌شود، از این مسیر آن را فعال کنید:\n'
              'Settings > Apps > TracePaper > Permissions > Camera',
          actionLabel: 'تلاش دوباره',
          onAction: _startCamera,
        );

      case TraceStatus.noCamera:
        return const _CenterMessage(
          icon: Icons.videocam_off_outlined,
          title: 'دوربینی پیدا نشد',
          message: 'این دستگاه دوربین قابل استفاده‌ای ندارد.',
        );

      case TraceStatus.error:
        return _CenterMessage(
          icon: Icons.error_outline,
          title: 'راه‌اندازی دوربین ناموفق بود',
          message: _errorMessage,
          actionLabel: 'تلاش دوباره',
          onAction: _startCamera,
        );

      case TraceStatus.ready:
        return _buildWorkspace();
    }
  }

  Widget _buildWorkspace() {
    final CameraController? controller = _controller;

    if (controller == null || !controller.value.isInitialized) {
      return const _CenterMessage(
        icon: Icons.hourglass_top,
        title: 'در حال آماده‌سازی دوربین',
        message: '',
        showSpinner: true,
      );
    }

    final Size? previewSize = controller.value.previewSize;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // لایه ۱: تصویر زنده دوربین
        ClipRect(
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: previewSize?.height ?? 1080,
              height: previewSize?.width ?? 1920,
              child: CameraPreview(controller),
            ),
          ),
        ),

        // لایه ۲: خطوط راهنما
        if (_showGrid)
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _GridPainter()),
            ),
          ),

        // لایه ۳: تصویر مرجع
        if (_imagePath != null) _buildOverlay(),

        // لایه ۴: نوار بالا
        if (_controlsVisible)
          Positioned(
            left: 10,
            right: 10,
            top: 10,
            child: _buildTopBar(),
          ),

        // لایه ۵: خروج از تمام‌صفحه
        if (!_controlsVisible)
          Positioned(
            top: 10,
            right: 10,
            child: _buildExitFullscreenButton(),
          ),

        // لایه ۶: پنل پایین
        if (_controlsVisible)
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: _buildControls(),
          ),

        // لایه ۷: نشانگر ساخت تصویر از متن
        if (_isRendering)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.5),
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),

        // لایه ۸: راهنمای اولین استفاده
        if (_showHint) _buildHint(),
      ],
    );
  }

  Widget _buildOverlay() {
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: _locked,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onScaleStart: _onScaleStart,
          onScaleUpdate: _onScaleUpdate,
          onScaleEnd: (_) => _saveSettings(),
          child: ClipRect(
            child: Center(
              child: Transform.translate(
                offset: _offset,
                child: Transform.rotate(
                  angle: _rotation + _quarterTurns * (math.pi / 2),
                  child: Transform.scale(
                    scale: _scale,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..scale(_mirror ? -1.0 : 1.0, 1.0, 1.0),
                      child: Opacity(
                        opacity: _opacity,
                        child: _applyDisplayMode(
                          Image.file(
                            File(_imagePath!),
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.broken_image_outlined,
                              size: 64,
                              color: Colors.white54,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _applyDisplayMode(Widget child) {
    switch (_displayMode) {
      case _DisplayMode.normal:
        return child;
      case _DisplayMode.invert:
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            -1, 0, 0, 0, 255, //
            0, -1, 0, 0, 255, //
            0, 0, -1, 0, 255, //
            0, 0, 0, 1, 0, //
          ]),
          child: child,
        );
      case _DisplayMode.line:
        const double c = 2.4;
        const double o = (0.5 - 0.5 * c) * 255;
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            c * 0.299, c * 0.587, c * 0.114, 0, o, //
            c * 0.299, c * 0.587, c * 0.114, 0, o, //
            c * 0.299, c * 0.587, c * 0.114, 0, o, //
            0, 0, 0, 1, 0, //
          ]),
          child: child,
        );
    }
  }

  Widget _buildTopBar() {
    final bool hasImage = _imagePath != null;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: <Widget>[
          _TopIconButton(
            tooltip: 'چراغ قوه',
            icon: _torchOn ? Icons.flashlight_on : Icons.flashlight_off,
            active: _torchOn,
            onPressed: _toggleTorch,
          ),
          _TopIconButton(
            tooltip: 'قفل فوکوس و نور',
            icon: _focusLocked ? Icons.lock : Icons.center_focus_weak,
            active: _focusLocked,
            onPressed: _toggleFocusLock,
          ),
          _TopIconButton(
            tooltip: 'خطوط راهنما',
            icon: Icons.grid_on,
            active: _showGrid,
            onPressed: () {
              setState(() => _showGrid = !_showGrid);
              _saveSettings();
            },
          ),
          _TopIconButton(
            tooltip: 'حالت نمایش',
            icon: switch (_displayMode) {
              _DisplayMode.normal => Icons.image_outlined,
              _DisplayMode.line => Icons.filter_b_and_w,
              _DisplayMode.invert => Icons.invert_colors,
            },
            active: _displayMode != _DisplayMode.normal,
            onPressed: hasImage ? _cycleDisplayMode : null,
          ),
          _TopIconButton(
            tooltip: 'آینه افقی',
            icon: Icons.flip,
            active: _mirror,
            onPressed: hasImage
                ? () {
                    setState(() => _mirror = !_mirror);
                    _saveSettings();
                  }
                : null,
          ),
          _TopIconButton(
            tooltip: 'چرخش ۹۰ درجه',
            icon: Icons.rotate_90_degrees_cw,
            active: _quarterTurns != 0,
            onPressed: hasImage && !_locked
                ? () {
                    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
                    _saveSettings();
                  }
                : null,
          ),
          _TopIconButton(
            tooltip: 'تمام‌صفحه',
            icon: Icons.fullscreen,
            active: false,
            onPressed: () => setState(() => _controlsVisible = false),
          ),
        ],
      ),
    );
  }

  Widget _buildExitFullscreenButton() {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: 'نمایش کنترل‌ها',
        icon: const Icon(Icons.fullscreen_exit, color: Colors.white),
        onPressed: () => setState(() => _controlsVisible = true),
      ),
    );
  }

  Widget _buildNudgePanel() {
    final bool enabled = !_locked;

    // جهت‌ها همیشه چپ‌به‌راست تا فلش‌ها با جهت واقعی بخوانند.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _RepeatButton(
                  icon: Icons.keyboard_arrow_up,
                  enabled: enabled,
                  onTrigger: () => _nudgeMove(const Offset(0, -1)),
                  onRelease: _saveSettings,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _RepeatButton(
                      icon: Icons.keyboard_arrow_left,
                      enabled: enabled,
                      onTrigger: () => _nudgeMove(const Offset(-1, 0)),
                      onRelease: _saveSettings,
                    ),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                        ),
                        onPressed: () {
                          setState(
                            () => _nudgeStep = _nudgeStep == 1.0 ? 5.0 : 1.0,
                          );
                          _saveSettings();
                        },
                        child: Text(
                          '${_nudgeStep.round()}px',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.amber,
                          ),
                        ),
                      ),
                    ),
                    _RepeatButton(
                      icon: Icons.keyboard_arrow_right,
                      enabled: enabled,
                      onTrigger: () => _nudgeMove(const Offset(1, 0)),
                      onRelease: _saveSettings,
                    ),
                  ],
                ),
                _RepeatButton(
                  icon: Icons.keyboard_arrow_down,
                  enabled: enabled,
                  onTrigger: () => _nudgeMove(const Offset(0, 1)),
                  onRelease: _saveSettings,
                ),
              ],
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _RepeatButton(
                      icon: Icons.zoom_out,
                      enabled: enabled,
                      onTrigger: () => _nudgeScale(0.99),
                      onRelease: _saveSettings,
                    ),
                    SizedBox(
                      width: 58,
                      child: Text(
                        '${(_scale * 100).toStringAsFixed(0)}%',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    _RepeatButton(
                      icon: Icons.zoom_in,
                      enabled: enabled,
                      onTrigger: () => _nudgeScale(1.01),
                      onRelease: _saveSettings,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _RepeatButton(
                      icon: Icons.rotate_left,
                      enabled: enabled,
                      onTrigger: () => _nudgeRotate(-0.5),
                      onRelease: _saveSettings,
                    ),
                    SizedBox(
                      width: 58,
                      child: Text(
                        '${_totalDegrees.toStringAsFixed(1)}°',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    _RepeatButton(
                      icon: Icons.rotate_right,
                      enabled: enabled,
                      onTrigger: () => _nudgeRotate(0.5),
                      onRelease: _saveSettings,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    final bool hasImage = _imagePath != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (hasImage && _showNudge) _buildNudgePanel(),
          if (hasImage) ...<Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.opacity, color: Colors.white70, size: 20),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      value: _opacity,
                      min: 0.05,
                      max: 1.0,
                      onChanged: (double v) => setState(() => _opacity = v),
                      onChangeEnd: (_) => _saveSettings(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 42,
                  child: Text(
                    '${(_opacity * 100).round()}%',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: <Widget>[
                _LabeledIconButton(
                  label: _locked ? 'قفل است' : 'قفل',
                  icon: _locked ? Icons.lock : Icons.lock_open,
                  color: _locked ? Colors.amber : Colors.white,
                  onPressed: () async {
                    setState(() => _locked = !_locked);
                    await _saveSettings();
                  },
                ),
                _LabeledIconButton(
                  label: 'دقیق',
                  icon: Icons.open_with,
                  color: _showNudge ? Colors.amber : Colors.white,
                  onPressed: () => setState(() => _showNudge = !_showNudge),
                ),
                _LabeledIconButton(
                  label: 'ریست',
                  icon: Icons.center_focus_strong,
                  color: _locked ? Colors.white30 : Colors.white,
                  onPressed: _locked
                      ? null
                      : () async {
                          setState(_resetTransform);
                          await _saveSettings();
                        },
                ),
                _LabeledIconButton(
                  label: 'حذف',
                  icon: Icons.delete_outline,
                  color: const Color(0xFFFF8A80),
                  onPressed: _confirmRemoveImage,
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _isRendering ? null : _pickImage,
                  icon: const Icon(Icons.image_outlined, size: 20),
                  label: const Text(
                    'انتخاب تصویر',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _isRendering ? null : _createTextImage,
                  icon: const Icon(Icons.text_fields, size: 20),
                  label: const Text(
                    'نوشتن متن',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHint() {
    return Positioned.fill(
      child: GestureDetector(
        onTap: _dismissHint,
        child: Container(
          color: Colors.black.withValues(alpha: 0.80),
          padding: const EdgeInsets.all(28),
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.touch_app_outlined,
                    size: 52,
                    color: Colors.white,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'راهنمای سریع',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '۱. یک تصویر انتخاب کنید یا با «نوشتن متن» خوشنویسی بسازید.\n'
                    '۲. گوشی را بالای کاغذ نگه دارید.\n'
                    '۳. با یک انگشت جابه‌جا کنید و با دو انگشت بزرگ و بچرخانید.\n'
                    '۴. برای تنظیم ریز، دکمه «دقیق» را بزنید.\n'
                    '۵. از نوار بالا چراغ قوه، قفل فوکوس و حالت نمایش را تنظیم کنید.\n'
                    '۶. با قفل، جایگاه را ثابت کنید و بکشید.',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.9,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _dismissHint,
                    child: const Text('متوجه شدم'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// خطوط راهنما
// ---------------------------------------------------------------------------

class _GridPainter extends CustomPainter {
  const _GridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;

    for (int i = 1; i < 3; i++) {
      final double dx = size.width * i / 3;
      final double dy = size.height * i / 3;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), paint);
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), paint);
    }

    final Paint center = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 1.4;
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      center,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      center,
    );
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) => false;
}

// ---------------------------------------------------------------------------
// فهرست انتخاب فونت
// ---------------------------------------------------------------------------

class _FontPickerPage extends StatelessWidget {
  const _FontPickerPage({
    required this.fonts,
    required this.selected,
  });

  final List<AppFont> fonts;
  final String selected;

  @override
  Widget build(BuildContext context) {
    final List<Widget> items = <Widget>[];

    for (final String category in kCategoryOrder) {
      final List<AppFont> group =
          fonts.where((AppFont f) => f.category == category).toList();
      if (group.isEmpty) continue;

      items.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
          child: Text(
            category,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.amber,
            ),
          ),
        ),
      );

      for (final AppFont font in group) {
        final bool isLatin = font.category == kCatLatin;
        items.add(
          ListTile(
            onTap: () => Navigator.of(context).pop(font.family),
            selected: font.family == selected,
            selectedTileColor: Colors.white.withValues(alpha: 0.08),
            title: Text(
              font.label,
              style: const TextStyle(fontSize: 13, color: Colors.white70),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 4),
              child: Text(
                isLatin ? _kSampleEn : _kSampleFa,
                textDirection: isLatin ? TextDirection.ltr : TextDirection.rtl,
                style: TextStyle(
                  fontFamily: font.family,
                  fontSize: 26,
                  height: font.baseHeight,
                  color: Colors.white,
                ),
              ),
            ),
            trailing: font.family == selected
                ? const Icon(Icons.check_circle, color: Colors.amber)
                : null,
          ),
        );
      }
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text('انتخاب فونت (${fonts.length})'),
      ),
      body: ListView(children: items),
    );
  }
}

// ---------------------------------------------------------------------------
// پنجره تایپ متن
// ---------------------------------------------------------------------------

class _TextInputResult {
  const _TextInputResult({
    required this.text,
    required this.color,
    required this.outline,
    required this.thick,
    required this.alignIndex,
    required this.family,
    required this.fontSize,
    required this.lineHeight,
  });

  final String text;
  final Color color;
  final bool outline;
  final bool thick;
  final int alignIndex;
  final String family;
  final double fontSize;
  final double lineHeight;
}

class _InkOption {
  const _InkOption(this.label, this.color);

  final String label;
  final Color color;
}

const List<_InkOption> _kInkOptions = <_InkOption>[
  _InkOption('مشکی', Color(0xFF000000)),
  _InkOption('سفید', Color(0xFFFFFFFF)),
  _InkOption('آبی', Color(0xFF1565C0)),
  _InkOption('قرمز', Color(0xFFC62828)),
];

class _TextInputSheet extends StatefulWidget {
  const _TextInputSheet({
    required this.fonts,
    required this.initialText,
    required this.initialColorValue,
    required this.initialOutline,
    required this.initialThick,
    required this.initialAlignIndex,
    required this.initialFamily,
    required this.initialFontSize,
    required this.initialLineHeight,
  });

  final List<AppFont> fonts;
  final String initialText;
  final int initialColorValue;
  final bool initialOutline;
  final bool initialThick;
  final int initialAlignIndex;
  final String initialFamily;
  final double initialFontSize;
  final double initialLineHeight;

  @override
  State<_TextInputSheet> createState() => _TextInputSheetState();
}

class _TextInputSheetState extends State<_TextInputSheet> {
  late final TextEditingController _textController =
      TextEditingController(text: widget.initialText);
  late int _colorValue = widget.initialColorValue;
  late bool _outline = widget.initialOutline;
  late bool _thick = widget.initialThick;
  late int _alignIndex = widget.initialAlignIndex;
  late String _family = widget.initialFamily;
  late double _fontSize = widget.initialFontSize;
  late double _lineHeight = widget.initialLineHeight;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _openFontPicker() async {
    final String? picked = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (BuildContext context) => _FontPickerPage(
          fonts: widget.fonts,
          selected: _family,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _family = picked;
      // فاصله خط پیشنهادی همان سبک اعمال می‌شود.
      _lineHeight = baseHeightOf(picked, widget.fonts);
    });
  }

  @override
  Widget build(BuildContext context) {
    final String text = _textController.text.trim();
    final bool canSubmit = text.isNotEmpty;
    final Color inkColor = Color(_colorValue);
    final bool darkPreview = _colorValue == 0xFFFFFFFF;
    final Color previewColor =
        text.isEmpty ? inkColor.withValues(alpha: 0.35) : inkColor;

    // اندازه پیش‌نمایش متناسب با اندازه واقعی قلم.
    final double previewSize = (_fontSize / 140 * 30).clamp(14.0, 54.0);

    final TextStyle previewStyle = _outline
        ? TextStyle(
            fontFamily: _family,
            fontSize: previewSize,
            height: _lineHeight,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = previewSize * (_thick ? 0.05 : 0.028)
              ..strokeJoin = StrokeJoin.round
              ..color = previewColor,
          )
        : TextStyle(
            fontFamily: _family,
            fontSize: previewSize,
            height: _lineHeight,
            color: previewColor,
          );

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'نوشتن متن',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'متن به تصویر تبدیل می‌شود و می‌توانید از روی آن بکشید.',
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _textController,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.right,
                keyboardType: TextInputType.multiline,
                decoration: const InputDecoration(
                  hintText: 'متن را اینجا بنویسید',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _openFontPicker,
                icon: const Icon(Icons.font_download_outlined, size: 20),
                label: Text(
                  'فونت: ${labelOf(_family, widget.fonts)}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'پیش‌نمایش',
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(
                  minHeight: 120,
                  maxHeight: 220,
                ),
                decoration: BoxDecoration(
                  color: darkPreview
                      ? const Color(0xFF333333)
                      : const Color(0xFFF5F5F0),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: double.infinity,
                      child: Text(
                        text.isEmpty ? 'نمونه متن' : text,
                        textAlign: _kTextAligns[_alignIndex],
                        textDirection: TextDirection.rtl,
                        style: previewStyle,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  const SizedBox(
                    width: 70,
                    child: Text(
                      'اندازه',
                      style: TextStyle(fontSize: 13, color: Colors.white60),
                    ),
                  ),
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Slider(
                        value: _fontSize,
                        min: 60,
                        max: 320,
                        divisions: 26,
                        onChanged: (double v) => setState(() => _fontSize = v),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      _fontSize.round().toString(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: <Widget>[
                  const SizedBox(
                    width: 70,
                    child: Text(
                      'فاصله خط',
                      style: TextStyle(fontSize: 13, color: Colors.white60),
                    ),
                  ),
                  Expanded(
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Slider(
                        value: _lineHeight,
                        min: 1.0,
                        max: 4.0,
                        divisions: 30,
                        onChanged: (double v) =>
                            setState(() => _lineHeight = v),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      _lineHeight.toStringAsFixed(1),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'رنگ جوهر',
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _kInkOptions.map((_InkOption option) {
                  final int value = option.color.toARGB32();
                  return ChoiceChip(
                    label: Text(option.label),
                    selected: _colorValue == value,
                    avatar: CircleAvatar(
                      radius: 8,
                      backgroundColor: option.color,
                    ),
                    onSelected: (_) => setState(() => _colorValue = value),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              const Text(
                'نوع خط',
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('توپر'),
                    selected: !_outline,
                    onSelected: (_) => setState(() => _outline = false),
                  ),
                  ChoiceChip(
                    label: const Text('توخالی نازک'),
                    selected: _outline && !_thick,
                    onSelected: (_) => setState(() {
                      _outline = true;
                      _thick = false;
                    }),
                  ),
                  ChoiceChip(
                    label: const Text('توخالی ضخیم'),
                    selected: _outline && _thick,
                    onSelected: (_) => setState(() {
                      _outline = true;
                      _thick = true;
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'تراز متن',
                style: TextStyle(fontSize: 13, color: Colors.white60),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: <Widget>[
                  ChoiceChip(
                    avatar: const Icon(Icons.format_align_right, size: 18),
                    label: const Text('راست'),
                    selected: _alignIndex == 0,
                    onSelected: (_) => setState(() => _alignIndex = 0),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.format_align_center, size: 18),
                    label: const Text('وسط'),
                    selected: _alignIndex == 1,
                    onSelected: (_) => setState(() => _alignIndex = 1),
                  ),
                  ChoiceChip(
                    avatar: const Icon(Icons.format_align_left, size: 18),
                    label: const Text('چپ'),
                    selected: _alignIndex == 2,
                    onSelected: (_) => setState(() => _alignIndex = 2),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('انصراف'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: canSubmit
                          ? () => Navigator.of(context).pop(
                                _TextInputResult(
                                  text: text,
                                  color: inkColor,
                                  outline: _outline,
                                  thick: _thick,
                                  alignIndex: _alignIndex,
                                  family: _family,
                                  fontSize: _fontSize,
                                  lineHeight: _lineHeight,
                                ),
                              )
                          : null,
                      child: const Text('ساخت تصویر'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// ویجت‌های کمکی
// ---------------------------------------------------------------------------

/// دکمه‌ای که با نگه‌داشتن، عملش را پشت سر هم تکرار می‌کند.
class _RepeatButton extends StatefulWidget {
  const _RepeatButton({
    required this.icon,
    required this.enabled,
    required this.onTrigger,
    this.onRelease,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTrigger;
  final VoidCallback? onRelease;

  @override
  State<_RepeatButton> createState() => _RepeatButtonState();
}

class _RepeatButtonState extends State<_RepeatButton> {
  Timer? _delayTimer;
  Timer? _repeatTimer;
  bool _pressed = false;

  void _start() {
    if (!widget.enabled) return;
    setState(() => _pressed = true);
    widget.onTrigger();
    _delayTimer = Timer(const Duration(milliseconds: 350), () {
      _repeatTimer = Timer.periodic(
        const Duration(milliseconds: 60),
        (_) => widget.onTrigger(),
      );
    });
  }

  void _stop() {
    final bool wasPressed = _pressed;
    _delayTimer?.cancel();
    _repeatTimer?.cancel();
    _delayTimer = null;
    _repeatTimer = null;
    if (mounted && _pressed) {
      setState(() => _pressed = false);
    }
    if (wasPressed) {
      widget.onRelease?.call();
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _repeatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color color = widget.enabled ? Colors.white : Colors.white24;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _start(),
      onTapUp: (_) => _stop(),
      onTapCancel: _stop,
      child: Container(
        width: 44,
        height: 44,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _pressed
              ? Colors.white.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.08),
        ),
        child: Icon(widget.icon, color: color, size: 24),
      ),
    );
  }
}

/// دکمه آیکون نوار بالا؛ وقتی فعال است رنگش عوض می‌شود.
class _TopIconButton extends StatelessWidget {
  const _TopIconButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final Color color = onPressed == null
        ? Colors.white24
        : (active ? Colors.amber : Colors.white);
    return IconButton(
      tooltip: tooltip,
      icon: Icon(icon, size: 22, color: color),
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
    );
  }
}

/// دکمه آیکون با برچسب کوچک زیرش.
class _LabeledIconButton extends StatelessWidget {
  const _LabeledIconButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterMessage extends StatelessWidget {
  const _CenterMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.showSpinner = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showSpinner;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 56, color: Colors.white70),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (message.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: Colors.white70,
                ),
              ),
            ],
            if (showSpinner) ...<Widget>[
              const SizedBox(height: 24),
              const CircularProgressIndicator(strokeWidth: 2),
            ],
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: 24),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}