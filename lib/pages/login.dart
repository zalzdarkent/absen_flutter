import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_application_absen/services/auth_service.dart';
import 'package:flutter_application_absen/pages/home.dart';
import 'dart:convert';

class Login extends StatefulWidget {
  const Login({super.key});

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> with TickerProviderStateMixin {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;
  
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    ));
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutBack,
    ));
    
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      _isLoading = true;
    });
    
    // Try different server URLs for different environments
    List<String> serverUrls = [
      'http://10.0.2.2:8000/api/login',    // Android Emulator
      'http://127.0.0.1:8000/api/login',   // Desktop/Web
      'http://localhost:8000/api/login',   // Alternative localhost
      'http://192.168.1.100:8000/api/login', // Replace with your actual IP
    ];
    
    bool loginSuccess = false;
    String lastError = '';
    
    for (String url in serverUrls) {
      try {
        // Debug: Print request info
        print('Trying login request to: $url');
        print('Email: ${_emailController.text.trim()}');
        print('Password length: ${_passwordController.text.length}');
        
        final response = await http.post(
          Uri.parse(url),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'User-Agent': 'Flutter-App/1.0',
          },
          body: jsonEncode({
            'email': _emailController.text.trim(),
            'password': _passwordController.text,
          }),
        ).timeout(
          const Duration(seconds: 5), // Shorter timeout for trying multiple URLs
          onTimeout: () {
            throw Exception('Request timeout');
          },
        );
        
        // Debug: Print response info
        print('Response status for $url: ${response.statusCode}');
        print('Response headers: ${response.headers}');
        print('Response body: ${response.body}');
        
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          
          // Simpan token dan data user menggunakan AuthService
          await AuthService.saveLoginData(
            token: data['token'] ?? 'dummy_token',
            userData: data['user'],
          );
          
          // Debug: Print response data (remove in production)
          print('Login successful with URL: $url');
          print('Response data: $data');
          
          loginSuccess = true;
          
          if (mounted) {
            _showSuccessDialog();
          }
          break; // Exit loop on success
        } else if (response.statusCode == 422) {
          // Validation errors
          try {
            final errorData = jsonDecode(response.body);
            String errorMessage = errorData['message'] ?? 'Validation error';
            if (errorData['errors'] != null) {
              final errors = errorData['errors'] as Map<String, dynamic>;
              List<String> errorList = [];
              errors.forEach((key, value) {
                if (value is List) {
                  errorList.addAll(value.cast<String>());
                }
              });
              if (errorList.isNotEmpty) {
                errorMessage = errorList.join('\n');
              }
            }
            _showErrorDialog(errorMessage);
            return; // Don't try other URLs for validation errors
          } catch (e) {
            _showErrorDialog('Validation error: ${response.statusCode}');
            return;
          }
        } else if (response.statusCode == 401) {
          _showErrorDialog('Email atau password salah');
          return; // Don't try other URLs for auth errors
        } else if (response.statusCode == 500) {
          _showErrorDialog('Server error. Periksa konfigurasi Laravel Anda');
          return; // Don't try other URLs for server errors
        } else {
          lastError = 'HTTP ${response.statusCode}: ${response.body}';
          print('Failed with URL $url: $lastError');
          continue; // Try next URL
        }
      } on Exception catch (e) {
        print('Exception with URL $url: $e');
        lastError = e.toString();
        continue; // Try next URL
      } catch (e) {
        print('Error with URL $url: $e');
        lastError = e.toString();
        continue; // Try next URL
      }
    }
    
    // If we get here and loginSuccess is false, show error
    if (!loginSuccess && mounted) {
      if (lastError.contains('timeout')) {
        _showErrorDialog('Request timeout. Pastikan server Laravel berjalan dan dapat diakses');
      } else if (lastError.contains('SocketException') || lastError.contains('Connection')) {
        _showErrorDialog('Tidak dapat terhubung ke server.\n\nPastikan:\n1. Laravel server berjalan (php artisan serve)\n2. Coba jalankan: php artisan serve --host=0.0.0.0 --port=8000\n3. Periksa firewall dan network settings');
      } else {
        _showErrorDialog('Semua server URL gagal diakses:\n$lastError\n\nCoba:\n1. Ganti IP di kode dengan IP komputer Anda\n2. Jalankan: php artisan serve --host=0.0.0.0');
      }
    }
    
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              SizedBox(width: 10),
              Text('Login Berhasil'),
            ],
          ),
          content: Text('Selamat datang di Sistem Absensi Aslab!'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Navigate to home page
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const HomePage()),
                );
              },
              child: Text('Lanjutkan'),
            ),
          ],
        );
      },
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Row(
            children: [
              Icon(Icons.error, color: Colors.red, size: 28),
              SizedBox(width: 10),
              Text('Login Gagal'),
            ],
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.purple.shade400,
              Colors.purple.shade600,
              Colors.purple.shade800,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Logo Section
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.school,
                          size: 60,
                          color: Colors.purple.shade600,
                        ),
                      ),
                      
                      const SizedBox(height: 30),
                      
                      // Title
                      Text(
                        'Absensi Aslab',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                              offset: const Offset(0, 2),
                              blurRadius: 4,
                              color: Colors.black.withOpacity(0.3),
                            ),
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 10),
                      
                      Text(
                        'Masuk ke akun Anda',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                      
                      const SizedBox(height: 50),
                      
                      // Login Form Card
                      Container(
                        padding: const EdgeInsets.all(30),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(25),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 30,
                              offset: const Offset(0, 15),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              // Email Field
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                decoration: InputDecoration(
                                  labelText: 'Email',
                                  hintText: 'Masukkan email Anda',
                                  prefixIcon: Icon(
                                    Icons.email_outlined,
                                    color: Colors.purple.shade400,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(15),
                                    borderSide: BorderSide.none,
                                  ),
                                  filled: true,
                                  fillColor: Colors.grey.shade50,
                                  labelStyle: TextStyle(
                                    color: Colors.purple.shade600,
                                  ),
                                ),
                                validator: (value) {
                                  if (value?.isEmpty ?? true) {
                                    return 'Email tidak boleh kosong';
                                  }
                                  if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,}$')
                                      .hasMatch(value!)) {
                                    return 'Format email tidak valid';
                                  }
                                  return null;
                                },
                              ),
                              
                              const SizedBox(height: 20),
                              
                              // Password Field
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  hintText: 'Masukkan password Anda',
                                  prefixIcon: Icon(
                                    Icons.lock_outlined,
                                    color: Colors.purple.shade400,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: Colors.purple.shade400,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _obscurePassword = !_obscurePassword;
                                      });
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(15),
                                    borderSide: BorderSide.none,
                                  ),
                                  filled: true,
                                  fillColor: Colors.grey.shade50,
                                  labelStyle: TextStyle(
                                    color: Colors.purple.shade600,
                                  ),
                                ),
                                validator: (value) {
                                  if (value?.isEmpty ?? true) {
                                    return 'Password tidak boleh kosong';
                                  }
                                  if (value!.length < 6) {
                                    return 'Password minimal 6 karakter';
                                  }
                                  return null;
                                },
                              ),
                              
                              const SizedBox(height: 15),
                              
                              // Remember Me & Forgot Password
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Checkbox(
                                        value: _rememberMe,
                                        onChanged: (value) {
                                          setState(() {
                                            _rememberMe = value ?? false;
                                          });
                                        },
                                        activeColor: Colors.purple.shade600,
                                      ),
                                      const Text('Ingat saya'),
                                    ],
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      // Navigate to forgot password
                                    },
                                    child: Text(
                                      'Lupa password?',
                                      style: TextStyle(
                                        color: Colors.purple.shade600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              
                              const SizedBox(height: 30),
                              
                              // Login Button
                              SizedBox(
                                width: double.infinity,
                                height: 55,
                                child: ElevatedButton(
                                  onPressed: _isLoading ? null : _login,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.purple.shade600,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    elevation: 5,
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text(
                                          'Masuk',
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),
                              
                              const SizedBox(height: 20),
                              
                              // Register Link
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text('Belum punya akun? '),
                                  TextButton(
                                    onPressed: () {
                                      // Navigate to register page
                                    },
                                    child: Text(
                                      'Daftar disini',
                                      style: TextStyle(
                                        color: Colors.purple.shade600,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}