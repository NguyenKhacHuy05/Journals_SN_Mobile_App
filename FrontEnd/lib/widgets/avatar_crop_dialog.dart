import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class AvatarCropDialog extends StatefulWidget {
  final Uint8List imageBytes;

  const AvatarCropDialog({super.key, required this.imageBytes});

  @override
  State<AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<AvatarCropDialog> {
  final GlobalKey _cropBoundaryKey = GlobalKey();
  final TransformationController _transformController =
      TransformationController();

  double _currentScale = 1.0;
  bool _isProcessing = false;

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  // Cập nhật mức phóng to từ thanh trượt Slider (phóng từ tâm khung cắt 260x260)
  void _onScaleSliderChanged(double newScale) {
    const double viewportCenter = 130.0;
    final double scaleRatio = newScale / _currentScale;

    final Matrix4 matrix = _transformController.value.clone()
      ..translate(viewportCenter, viewportCenter)
      ..scale(scaleRatio)
      ..translate(-viewportCenter, -viewportCenter);

    setState(() {
      _currentScale = newScale;
      _transformController.value = matrix;
    });
  }

  // Chụp vùng ảnh đã căn chỉnh trong khung và chuyển thành Base64
  void _cropAndConfirm() async {
    setState(() => _isProcessing = true);
    try {
      final boundary = _cropBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;

      final ui.Image croppedImage = await boundary.toImage(pixelRatio: 1.5);
      final ByteData? byteData =
          await croppedImage.toByteData(format: ui.ImageByteFormat.png);

      if (byteData != null && mounted) {
        final Uint8List pngBytes = byteData.buffer.asUint8List();
        final String base64String =
            'data:image/png;base64,${base64Encode(pngBytes)}';
        Navigator.pop(context, base64String);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi cắt ảnh: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1E1B4B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(26),
        side: BorderSide(color: Colors.white.withOpacity(0.25), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              children: [
                Icon(Icons.crop_rounded, color: Color(0xFF38BDF8), size: 24),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Căn chỉnh ảnh đại diện',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Kéo để di chuyển và phóng to để căn vừa khung tròn',
              style: TextStyle(
                color: Colors.white.withOpacity(0.7),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),

            // Khung cắt ảnh 260x260
            Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xFF38BDF8).withOpacity(0.6),
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Lớp ảnh tương tác (Zoom & Pan) được chụp lại khi bấm Lưu
                  RepaintBoundary(
                    key: _cropBoundaryKey,
                    child: SizedBox(
                      width: 260,
                      height: 260,
                      child: InteractiveViewer(
                        transformationController: _transformController,
                        minScale: 1.0,
                        maxScale: 4.0,
                        boundaryMargin: const EdgeInsets.all(80),
                        onInteractionUpdate: (_) {
                          final scale =
                              _transformController.value.getMaxScaleOnAxis();
                          setState(() {
                            _currentScale = scale.clamp(1.0, 4.0);
                          });
                        },
                        child: Image.memory(
                          widget.imageBytes,
                          width: 260,
                          height: 260,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),

                  // Lớp phủ mờ ngoài vòng tròn định vị (không chặn thao tác chạm)
                  IgnorePointer(
                    child: CustomPaint(
                      size: const Size(260, 260),
                      painter: _CircleOverlayPainter(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Thanh điều chỉnh Zoom
            Row(
              children: [
                Icon(Icons.zoom_out_rounded,
                    color: Colors.white.withOpacity(0.7), size: 20),
                Expanded(
                  child: Slider(
                    value: _currentScale,
                    min: 1.0,
                    max: 4.0,
                    activeColor: const Color(0xFF38BDF8),
                    inactiveColor: Colors.white.withOpacity(0.2),
                    onChanged: _isProcessing ? null : _onScaleSliderChanged,
                  ),
                ),
                Icon(Icons.zoom_in_rounded,
                    color: Colors.white.withOpacity(0.7), size: 20),
              ],
            ),
            const SizedBox(height: 12),

            // Nút Hủy và Lưu
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed:
                        _isProcessing ? null : () => Navigator.pop(context),
                    child: Text(
                      'Hủy',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.75),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
                      ),
                    ),
                    child: ElevatedButton(
                      onPressed: _isProcessing ? null : _cropAndConfirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isProcessing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Cắt & Lưu',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Vẽ khung tròn định vị vùng cắt avatar
class _CircleOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withOpacity(0.55);
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, paint);

    final borderPaint = Paint()
      ..color = const Color(0xFF38BDF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(center, radius, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}