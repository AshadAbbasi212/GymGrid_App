import 'package:material_ui/material_ui.dart';

import '../data/models/auth_models.dart';
import '../data/repositories/admin_repository.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/member_repository.dart';
import '../data/repositories/trainer_repository.dart';
import '../data/services/api_client.dart';
import '../data/services/token_storage.dart';

/// Holds global authentication session, theme mode, and API URL configuration.
class SessionController extends ChangeNotifier {
  SessionController({
    required this._authRepository,
    required this._tokenStorage,
    required this._apiClient,
  });

  final AuthRepository _authRepository;
  final TokenStorage _tokenStorage;
  final ApiClient _apiClient;

  bool _isInitializing = true;
  bool get isInitializing => _isInitializing;

  UserModel? _user;
  UserModel? get user => _user;

  bool get isAuthenticated => _user != null;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  String get apiBaseUrl => _apiClient.baseUrl;

  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();
    try {
      _themeMode = await _tokenStorage.getThemeMode();
      final urlOverride = await _tokenStorage.getApiBaseUrlOverride();
      if (urlOverride != null && urlOverride.isNotEmpty) {
        _apiClient.setBaseUrl(urlOverride);
      }
      _user = await _authRepository.restoreSession();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<UserModel> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    final user = await _authRepository.login(
      usernameOrEmail: usernameOrEmail,
      password: password,
    );
    _user = user;
    notifyListeners();
    return user;
  }

  Future<UserModel> registerGymAdmin({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String phone = '',
    String address = '',
  }) async {
    final user = await _authRepository.registerGymAdmin(
      username: username,
      email: email,
      password: password,
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      address: address,
    );
    _user = user;
    notifyListeners();
    return user;
  }

  Future<void> refreshUser() async {
    if (_user == null) return;
    _user = await _authRepository.fetchMe();
    notifyListeners();
  }

  Future<void> updateProfile({
    String? firstName,
    String? lastName,
    String? phone,
    String? address,
  }) async {
    _user = await _authRepository.updateProfile(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      address: address,
    );
    notifyListeners();
  }

  Future<void> logout() async {
    await _authRepository.logout();
    _user = null;
    notifyListeners();
  }

  void handleSessionExpired() {
    if (_user != null) {
      _user = null;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _tokenStorage.saveThemeMode(mode);
  }

  Future<void> toggleTheme(Brightness currentBrightness) {
    return setThemeMode(
      currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  Future<void> setApiBaseUrl(String rawUrl) async {
    _apiClient.setBaseUrl(rawUrl);
    await _tokenStorage.saveApiBaseUrlOverride(rawUrl);
    notifyListeners();
  }
}

/// Dependency container exposed cleanly down the widget tree.
class AppDependencies {
  AppDependencies({
    required this.tokenStorage,
    required this.apiClient,
    required this.authRepository,
    required this.adminRepository,
    required this.memberRepository,
    required this.trainerRepository,
    required this.session,
  });

  final TokenStorage tokenStorage;
  final ApiClient apiClient;
  final AuthRepository authRepository;
  final AdminRepository adminRepository;
  final MemberRepository memberRepository;
  final TrainerRepository trainerRepository;
  final SessionController session;

  factory AppDependencies.create() {
    final storage = TokenStorage();
    late final SessionController session;
    final apiClient = ApiClient(
      tokenStorage: storage,
      onSessionExpired: () => session.handleSessionExpired(),
    );
    final authRepo = AuthRepository(apiClient: apiClient, tokenStorage: storage);
    session = SessionController(
      authRepository: authRepo,
      tokenStorage: storage,
      apiClient: apiClient,
    );
    return AppDependencies(
      tokenStorage: storage,
      apiClient: apiClient,
      authRepository: authRepo,
      adminRepository: AdminRepository(apiClient: apiClient),
      memberRepository: MemberRepository(apiClient: apiClient),
      trainerRepository: TrainerRepository(apiClient: apiClient),
      session: session,
    );
  }
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.deps,
    required super.child,
  });

  final AppDependencies deps;

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.deps;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => deps != oldWidget.deps;
}
