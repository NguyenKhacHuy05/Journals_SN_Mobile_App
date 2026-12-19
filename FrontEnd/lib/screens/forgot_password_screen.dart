import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _apiService = ApiService();

  // 6 Controller và FocusNode riêng biệt cho 6 ô OTP
  final List<TextEditingController> _otpControllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _otpFocusNodes = List.generate(6, (_) => FocusNode());

  bool _isOtpSent = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  // Đồng hồ đếm ngược 10 phút (600 giây)
  Timer? _timer;
  int _remainingSeconds = 600;

  @override
  void dispose() {
    _timer?.cancel();
    _emailController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    for (var c in _otpControllers) {
      c.dispose();
    }
    for (var f in _otpFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _remainingSeconds = 600);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 0) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
      }
    });
  }

  String get _formattedTime {
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String get _otpCode => _otpControllers.map((c) => c.text).join();

  // Dán nhanh mã 6 số từ Clipboard
  void _pasteOtpFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (text.length >= 6) {
      for (int i = 0; i < 6; i++) {
        _otpControllers[i].text = text[i];
      }
      _otpFocusNodes[5].requestFocus();
      HapticFeedback.selectionClick();
    } else {
      _showSnackBar('Không tìm thấy mã OTP 6 số trong bộ nhớ tạm', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError ? Colors.redAccent.shade700 : Colors.teal.shade600,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // Bước 1: Gửi mã OTP
  void _handleSendOtp() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      HapticFeedback.lightImpact();
      _showSnackBar('Vui lòng nhập địa chỉ Email hợp lệ', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    final result = await _apiService.forgotPassword(email);
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      HapticFeedback.mediumImpact();
      setState(() => _isOtpSent = true);
      _startCountdown();
      _showSnackBar(result['message']);
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _otpFocusNodes[0].requestFocus();
      });
    } else {
      HapticFeedback.heavyImpact();
      _showSnackBar(result['message'], isError: true);
    }
  }

  // Bước 2: Xác nhận OTP & Đặt mật khẩu mới
  void _handleResetPassword() async {
    final email = _emailController.text.trim();
    final otp = _otpCode;
    final newPassword = _newPasswordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (otp.length != 6) {
      HapticFeedback.lightImpact();
      _showSnackBar('Vui lòng nhập đủ 6 chữ số OTP', isError: true);
      return;
    }

    if (newPassword.length < 6) {
      HapticFeedback.lightImpact();
      _showSnackBar('Mật khẩu mới phải có ít nhất 6 ký tự', isError: true);
      return;
    }

    if (newPassword != confirmPassword) {
      HapticFeedback.lightImpact();
      _showSnackBar('Mật khẩu xác nhận không khớp', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    final result = await _apiService.resetPassword(email, otp, newPassword);
    setState(() => _isLoading = false);

    if (result['success'] == true) {
      HapticFeedback.mediumImpact();
      _showSnackBar(result['message']);
      if (mounted) Navigator.pop(context);
    } else {
      HapticFeedback.heavyImpact();
      _showSnackBar(result['message'], isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.3)),
            ),
            child: const Icon(Icons.arrow_back_ios_new, size: 18, color: Colors.white),
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          // 1. Nền Gradient chuyển sắc sâu
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF0F172A), // Xanh đen sâu
                  Color(0xFF1E1B4B), // Tím than Indigo
                  Color(0xFF312E81), // Tím xanh hoàng gia
                ],
              ),
            ),
          ),

          // 2. Các khối ánh sáng mờ (Ambient Light Orbs) tạo chiều sâu cho kính
          Positioned(
            top: -80,
            right: -60,
            child: _buildGlowOrb(240, const Color(0xFF6366F1).withOpacity(0.45)),
          ),
          Positioned(
            bottom: -100,
            left: -70,
            child: _buildGlowOrb(280, const Color(0xFF06B6D4).withOpacity(0.35)),
          ),
          Positioned(
            top: MediaQuery.of(context).size.height * 0.4,
            left: 30,
            child: _buildGlowOrb(140, const Color(0xFFEC4899).withOpacity(0.25)),
          ),

          // 3. Khung Glassmorphism chính
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Container(
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.22),
                            width: 1.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.25),
                              blurRadius: 30,
                              offset: const Offset(0, 15),
                            ),
                          ],
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0.05, 0),
                                  end: Offset.zero,
                                ).animate(animation),
                                child: child,
                              ),
                            );
                          },
                          child: _isOtpSent ? _buildStepTwoReset() : _buildStepOneEmail(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Khối tròn phát sáng nền
  Widget _buildGlowOrb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withOpacity(0)],
        ),
      ),
    );
  }

  // Biểu tượng Header phát sáng
  Widget _buildHeaderIcon(IconData icon) {
    return Container(
      width: 76,
      height: 76,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF38BDF8), Color(0xFF818CF8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF38BDF8).withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(icon, size: 38, color: Colors.white),
    );
  }

  // Giao diện Bước 1: Nhập Email
  Widget _buildStepOneEmail() {
    return Column(
      key: const ValueKey('step1'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _buildHeaderIcon(Icons.mark_email_unread_outlined)),
        const SizedBox(height: 22),
        const Text(
          'Quên mật khẩu?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Nhập địa chỉ Email đã liên kết với tài khoản của bạn. Chúng tôi sẽ gửi mã xác thực OTP 6 chữ số.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: Colors.white.withOpacity(0.75),
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        _buildGlassTextField(
          controller: _emailController,
          label: 'Địa chỉ Email',
          hint: 'example@domain.com',
          icon: Icons.alternate_email_rounded,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 26),
        _buildGradientButton(
          label: 'Gửi mã xác thực',
          icon: Icons.send_rounded,
          onPressed: _isLoading ? null : _handleSendOtp,
        ),
      ],
    );
  }

  // Giao diện Bước 2: Nhập 6 ô OTP & Mật khẩu mới
  Widget _buildStepTwoReset() {
    return Column(
      key: const ValueKey('step2'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _buildHeaderIcon(Icons.shield_outlined)),
        const SizedBox(height: 18),
        const Text(
          'Xác thực & Đổi mật khẩu',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),

        // Hiển thị Email + Nút đổi Email nhanh
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Mã đã gửi tới ',
              style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 13.5),
            ),
            Text(
              _emailController.text.trim(),
              style: const TextStyle(
                color: Color(0xFF38BDF8),
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
            InkWell(
              onTap: _isLoading
                  ? null
                  : () {
                      _timer?.cancel();
                      setState(() {
                        _isOtpSent = false;
                        for (var c in _otpControllers) {
                          c.clear();
                        }
                      });
                    },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Icon(Icons.edit_rounded, size: 16, color: Color(0xFF38BDF8)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // Thanh trạng thái thời gian & Nút dán mã
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 16,
                  color: _remainingSeconds < 60 ? Colors.redAccent : const Color(0xFF38BDF8),
                ),
                const SizedBox(width: 4),
                Text(
                  'Hết hạn sau $_formattedTime',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _remainingSeconds < 60
                        ? Colors.redAccent
                        : Colors.white.withOpacity(0.8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            TextButton.icon(
              onPressed: _isLoading ? null : _pasteOtpFromClipboard,
              icon: const Icon(Icons.content_paste_rounded, size: 15, color: Color(0xFF38BDF8)),
              label: const Text(
                'Dán mã',
                style: TextStyle(color: Color(0xFF38BDF8), fontSize: 12.5),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Hàng 6 ô OTP tách rời
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(6, (index) => _buildOtpBox(index)),
        ),
        const SizedBox(height: 20),

        // Mật khẩu mới
        _buildGlassTextField(
          controller: _newPasswordController,
          label: 'Mật khẩu mới',
          hint: 'Tối thiểu 6 ký tự',
          icon: Icons.lock_outline_rounded,
          obscureText: _obscurePassword,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              color: Colors.white70,
              size: 20,
            ),
            onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),
        const SizedBox(height: 14),

        // Xác nhận mật khẩu
        _buildGlassTextField(
          controller: _confirmPasswordController,
          label: 'Xác nhận mật khẩu',
          hint: 'Nhập lại mật khẩu mới',
          icon: Icons.lock_reset_rounded,
          obscureText: _obscurePassword,
        ),
        const SizedBox(height: 24),

        // Nút xác nhận đổi mật khẩu
        _buildGradientButton(
          label: 'Đặt lại mật khẩu',
          icon: Icons.check_circle_outline_rounded,
          onPressed: _isLoading ? null : _handleResetPassword,
        ),
        const SizedBox(height: 12),

        // Nút gửi lại mã OTP
        Center(
          child: TextButton(
            onPressed: _isLoading ? null : _handleSendOtp,
            child: Text(
              'Chưa nhận được mã? Gửi lại OTP',
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 13,
                decoration: TextDecoration.underline,
                decorationColor: Colors.white54,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Ô nhập từng chữ số OTP phong cách kính
  Widget _buildOtpBox(int index) {
    return SizedBox(
      width: 46,
      height: 54,
      child: TextField(
        controller: _otpControllers[index],
        focusNode: _otpFocusNodes[index],
        enabled: !_isLoading,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: Colors.white.withOpacity(0.12),
          contentPadding: EdgeInsets.zero,
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.25)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 2),
          ),
        ),
        onChanged: (value) {
          if (value.isNotEmpty) {
            if (index < 5) {
              _otpFocusNodes[index + 1].requestFocus();
            } else {
              _otpFocusNodes[index].unfocus();
            }
          } else if (value.isEmpty && index > 0) {
            _otpFocusNodes[index - 1].requestFocus();
          }
        },
      ),
    );
  }

  // Ô nhập liệu phong cách kính mờ
  Widget _buildGlassTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return TextField(
      controller: controller,
      enabled: !_isLoading,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
        prefixIcon: Icon(icon, color: const Color(0xFF38BDF8), size: 21),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withOpacity(0.08),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF38BDF8), width: 1.8),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  // Nút bấm Gradient phát sáng
  Widget _buildGradientButton({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFF0284C7), Color(0xFF6366F1)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(icon, color: Colors.white, size: 20),
                ],
              ),
      ),
    );
  }
}