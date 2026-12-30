// ignore_for_file: unused_field

import 'package:auto_route/auto_route.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:core_data/core_data.dart';
import 'package:core_localization/generated/l10n.dart';
import 'package:design_system/colors/app_colors.dart';
import 'package:design_system/theme/app_brand_theme.dart';
import 'package:fines_plus/core/helpers/push_helper.dart';
import 'package:fines_plus/features/analytics/data/models/event_model.dart';
import 'package:fines_plus/features/analytics/data/repository/analytics_repository.dart';
import 'package:fines_plus/features/analytics/presentation/cubit/analytics_cubit.dart';
import 'package:fines_plus/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:fines_plus/features/export/presentation/screens/export_screen.dart';

import 'package:fines_plus/features/fines/domain/fines_check_reminder.dart';
import 'package:fines_plus/features/fines/presentation/screens/fines_screeen.dart';
import 'package:fines_plus/features/history/domain/history_repository.dart';
import 'package:fines_plus/features/history/presentation/cubit/history_cubit.dart';
import 'package:fines_plus/features/home/presentation/cubit/quick_actions_cubit.dart';
import 'package:fines_plus/features/home/presentation/screens/home_screen.dart';
import 'package:fines_plus/features/registration/presentation/cubit/registration_cubit.dart';
import 'package:fines_plus/features/reminders/data/datasources/reminder_local_data_source.dart';
import 'package:fines_plus/features/reminders/data/datasources/reminder_remote_data_source.dart';
import 'package:fines_plus/features/reminders/data/repository/reminder_repository.dart';
import 'package:fines_plus/features/reminders/presentation/cubit/reminder_cubit.dart';
import 'package:fines_plus/features/reminders/presentation/screens/reminders_screen.dart';
import 'package:fines_plus/features/maintenance/data/repository/schedule_firebase_repository.dart';
import 'package:fines_plus/features/maintenance/presentation/cubit/maintenance_cubit.dart';
import 'package:fines_plus/features/maintenance/presentation/cubit/maintenance_state.dart';
import 'package:fines_plus/features/subscription/domain/premium_offer_policy.dart';
import 'package:fines_plus/features/schedule/data/repository/schedule_repository.dart';
import 'package:fines_plus/features/subscription/presentation/cubit/subscription_cubit.dart';
import 'package:fines_plus/features/vehicle/data/repository/car_info_repository.dart';
import 'package:fines_plus/features/vehicle/presentation/cubit/car_cubit.dart';
import 'package:fines_plus/features/vehicle/presentation/cubit/car_info_cubit.dart';
import 'package:fines_plus/features/vehicle/presentation/cubit/car_state.dart';
import 'package:fines_plus/features/vehicle/presentation/cubit/garage_cubit.dart';
import 'package:fines_plus/features/vehicle/presentation/screens/garage_screen.dart';
import 'package:fines_plus/features/maintenance/presentation/screens/car_wash_map_screen.dart';
import 'package:fines_plus/features/maintenance/presentation/screens/fuel_map_screen.dart';
import 'package:fines_plus/features/registration/presentation/screens/registration_screen.dart';
import 'package:fines_plus/features/schedule/presentation/screens/schedule_screen.dart';
import 'package:fines_plus/features/settings/presentation/screens/settings_screen.dart';
import 'package:fines_plus/features/subscription/presentation/screens/subscription_screen.dart';
import 'dart:async';
import 'dart:io';

import 'package:fines_plus/app/router/app_router.dart';
import 'package:fines_plus/core/config/app_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:fines_plus/features/analytics/presentation/screens/expense_history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HomePage {
  home,
  addCar,
  fines,
  reminders,
  analytics,
  settings,
  export,
  registration,
  schedule,
  subscription,
  fuelMap,
  carWashMap,
  garage,
  history,
}

@RoutePage()
class HomeScreenWrapper extends StatefulWidget {
  final HomePage initialPage;
  const HomeScreenWrapper({super.key, this.initialPage = HomePage.home});

  @override
  State<HomeScreenWrapper> createState() => HomeScreenWrapperState();
}

class HomeScreenWrapperState extends State<HomeScreenWrapper> {
  late final PageController _pageController;
  late int _currentIndex;
  List<EventModel> exportHistory = [];
  String? _carNumber;
  String? _docSeries;
  String? _docNumber;
  int _analyticsTabIndex = 0;
  late final HistoryCubit historyCubit;
  late final CarInfoCubit carInfoCubit;
  late final AnalyticsCubit analyticsCubit;
  late final GarageCubit garageCubit;
  ReminderCubit? _reminderCubit;
  String? _reminderCarId;
  StreamSubscription<CarState>? _carSubscription;
  final List<StreamSubscription<dynamic>> _valueSubscriptions = [];

  late final Map<HomePage, int> _pageIndexMap;
  DateTime? _lastPressedTime;
  @override
  void initState() {
    super.initState();

    _pageIndexMap = {
      HomePage.home: 0,
      HomePage.addCar: 1,

      HomePage.fines: 2,
      HomePage.reminders: 3,

      HomePage.analytics: 4,
      HomePage.settings: 5,
      HomePage.export: 6,
      HomePage.registration: 7,
      HomePage.subscription: 8,
      HomePage.schedule: 9,
      HomePage.fuelMap: 10,
      HomePage.carWashMap: 11,
      HomePage.garage: 12,
      HomePage.history: 13,
    };

    _currentIndex = _pageIndexMap[HomePage.home]!;
    debugPrint(
      'HomeScreenWrapper: initial computed _currentIndex = $_currentIndex',
    );
    _pageController = PageController(initialPage: _currentIndex);

    debugPrint('HomeScreenWrapper: widget.initialPage = ${widget.initialPage}');
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final user = FirebaseAuth.instance.currentUser;

      // A missing car number is a valid state here (e.g. right after
      // subscribing during onboarding) — HomeScreen already handles it by
      // prompting the user to add a car. Only an unauthenticated user needs
      // to be bounced back to onboarding.
      if (!kDebugMode && user == null) {
        context.router.replaceAll([const OnboardingRoute()]);
        return;
      }

      _loadCarNumber();
    });

    historyCubit = HistoryCubit(
      repository: context.read<HistoryRepository>(),
      carCubit: context.read<CarCubit>(),
    );
    carInfoCubit = CarInfoCubit(
      context.read<CarInfoRepository>(),
      historyCubit,
      context.read<AppConfig>().plateMarket,
    );
    analyticsCubit = AnalyticsCubit(
      repository: AnalyticsRepository(firestore: FirebaseFirestore.instance),
      carCubit: context.read<CarCubit>(),
    );
    garageCubit = GarageCubit(
      repository: context.read<CarInfoRepository>(),
      carCubit: context.read<CarCubit>(),
    );
  }

  void refreshUserData() {
    setState(() {});
  }

  Future<void> _loadCarNumber() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    // Guarantees a car id exists (creating a default, plate-less one if this
    // is a fresh account) before we compute hasCar/gating below.
    await context.read<CarCubit>().ensureCarId();
    if (!mounted) return;

    setState(() {
      _carNumber = prefs.getString('carNumber') ?? '';
      _docSeries = prefs.getString('docSeries') ?? '';
      _docNumber = prefs.getString('docNumber') ?? '';
    });

    _remindToCheckFinesOnceCarIsSet();
    // After the frame: the pages and the reminders cubit don't exist before it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _offerPremiumAfterFirstValue(PremiumOfferPolicy(prefs));
    });
  }

  /// Nothing is gated on a subscription. It is offered once, on the launch
  /// after the first expense or reminder; Settings keeps a permanent entry.
  Future<void> _offerPremiumAfterFirstValue(PremiumOfferPolicy policy) async {
    // iOS purchases aren't offered yet.
    if (Platform.isIOS) return;

    if (!policy.isDue) {
      final maintenanceCubit = context.read<MaintenanceCubit>();
      if (_hasRecords(maintenanceCubit.state) || (_reminderCubit?.state.reminders.isNotEmpty ?? false)) {
        await policy.markValueReached();
        return;
      }
      _valueSubscriptions.addAll([
        maintenanceCubit.stream.listen((state) {
          if (_hasRecords(state)) policy.markValueReached();
        }),
        if (_reminderCubit != null)
          _reminderCubit!.stream.listen((state) {
            if (state.reminders.isNotEmpty) policy.markValueReached();
          }),
      ]);
      return;
    }

    final subscribed = await context.read<RegistrationCubit>().checkSubscription();
    // Don't pull the user away if they've already gone somewhere else.
    if (!mounted || subscribed || _currentIndex != _pageIndexMap[HomePage.home]) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;
    await policy.markOffered();
    if (mounted) openPage(HomePage.subscription);
  }

  bool _hasRecords(MaintenanceState state) =>
      state.fuelRecords.isNotEmpty ||
      state.serviceRecords.isNotEmpty ||
      state.insuranceRecords.isNotEmpty ||
      state.tuningRecords.isNotEmpty ||
      state.carWashRecords.isNotEmpty ||
      state.otherRecords.isNotEmpty;

  /// The "check your fines" push waits until the user is fully set up -
  /// signed in, subscribed and with a plate entered - instead of firing at
  /// app start over the onboarding screens. Fresh accounts reach Home
  /// without a plate, so adding one later triggers it then.
  void _remindToCheckFinesOnceCarIsSet() {
    if (!context.read<AppConfig>().finesCheckEnabled) return;

    final carCubit = context.read<CarCubit>();
    if (carCubit.state.carNumber.isNotEmpty) {
      _showFinesCheckReminder();
      return;
    }
    _carSubscription = carCubit.stream.listen((state) {
      if (state.carNumber.isEmpty || !mounted) return;
      _carSubscription?.cancel();
      _carSubscription = null;
      _showFinesCheckReminder();
    });
  }

  Future<void> _showFinesCheckReminder() async {
    try {
      await FinesCheckReminder(
        context.read<PushHelper>(),
      ).showIfDue(S.of(context));
    } catch (e, s) {
      debugPrint('Failed to show fines check reminder: $e');
      FirebaseCrashlytics.instance.recordError(e, s);
    }
  }

  void openPage(HomePage page) {
    // Defense in depth: even if some call site still targets the Fines
    // page directly (bypassing the bottom-nav gating below), don't let a
    // brand/market without the feature navigate there.
    if (page == HomePage.fines &&
        !context.read<AppConfig>().finesCheckEnabled) {
      debugPrint(
        "Fines check disabled for this brand - ignoring navigation to HomePage.fines",
      );
      return;
    }

    final carState = context.read<CarCubit>().state;
    final bool hasCar = carState.carId.isNotEmpty;

    final index = _pageIndexMap[page] ?? 0;

    if (page == HomePage.analytics) {
      _analyticsTabIndex = 0;
    }

    if (!kDebugMode && !hasCar && index > 3) {
      debugPrint("Add a car to open this page");
      return;
    }

    // These 20 pages aren't an ordered strip — they're arbitrary, unrelated
    // app screens sharing one PageView as a navigation stack. animateToPage
    // scrolls linearly through every index in between on its way to the
    // target, which visibly flashes through unrelated screens (e.g. Home ->
    // Settings flipped through Fines and Statistics). jumpToPage cuts
    // straight there instead.
    _pageController.jumpToPage(index);

    setState(() => _currentIndex = index);

    // The reminders cubit is created once per car and kept alive for the
    // lifetime of this wrapper (see _reminderCubitFor) - without this,
    // reopening the Нагадування tab just showed whatever list was loaded
    // the first time the cubit was created, never picking up a reminder
    // added from another device in the meantime.
    if (page == HomePage.reminders) {
      _reminderCubit?.load();
    }
  }

  void openAnalyticsTab(int tabIndex) {
    _analyticsTabIndex = tabIndex;
    final index = _pageIndexMap[HomePage.analytics]!;
    _pageController.jumpToPage(index);
    setState(() => _currentIndex = index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    historyCubit.close();
    carInfoCubit.close();
    analyticsCubit.close();
    garageCubit.close();
    _reminderCubit?.close();
    _carSubscription?.cancel();
    for (final subscription in _valueSubscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  /// One reminders cubit per car, shared by the Home "ТО" button (planned
  /// services) and the Reminders tab so both always show the same list.
  ReminderCubit _reminderCubitFor(String carId) {
    if (_reminderCubit == null || _reminderCarId != carId) {
      _reminderCubit?.close();
      _reminderCarId = carId;
      _reminderCubit = ReminderCubit(
        repository: context.read<ReminderRepository>(),
        carNumber: carId,
        ownerId: FirebaseAuth.instance.currentUser?.uid ?? '',
        pushHelper: context.read<PushHelper>(),
        maintenanceCubit: context.read<MaintenanceCubit>(),
        scheduleRepository: context.read<ScheduleFirebaseRepository>(),
        scheduleCache: context.read<ScheduleRepository>(),
      );
      if (carId.isNotEmpty) _reminderCubit!.load();
    }
    return _reminderCubit!;
  }

  @override
  Widget build(BuildContext context) {
    final carState = context.watch<CarCubit>().state;
    final carNumber = carState.carNumber;
    final carId = carState.carId;
    final bool hasCar = carState.carId.isNotEmpty;
    final finesCheckEnabled = context.watch<AppConfig>().finesCheckEnabled;
    // Ukraine-only feature (talks to a UA government portal) - hidden from
    // the bottom nav entirely for brands/markets that don't have it.
    // Analytics is no longer reachable from navigation - its charts moved to
    // the dashboard and its History tab became the Історія tab below. The
    // screen itself is kept in the PageView for now.
    final navPages = <HomePage>[
      HomePage.home,
      if (hasCar) HomePage.history,
      if (finesCheckEnabled) HomePage.fines,
      HomePage.reminders,
      // Settings moved here from the home AppBar's gear. Only built into
      // the PageView once a car exists (see the `if (hasCar)` block below).
      if (hasCar) HomePage.settings,
    ];
    if (_carNumber == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return WillPopScope(
      onWillPop: () async {
        if (_currentIndex != _pageIndexMap[HomePage.home]) {
          openPage(HomePage.home);
          return false;
        }

        final now = DateTime.now();
        if (_lastPressedTime == null ||
            now.difference(_lastPressedTime!) > const Duration(seconds: 2)) {
          _lastPressedTime = now;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(S.of(context).click_again),
              duration: const Duration(seconds: 2),
            ),
          );
          return false;
        }

        await SystemChannels.platform.invokeMethod('SystemNavigator.pop');
        return false;
      },
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: historyCubit),
          BlocProvider.value(value: analyticsCubit),
          BlocProvider.value(value: garageCubit),
          BlocProvider.value(value: _reminderCubitFor(carId)),
          BlocProvider(
            create: (_) =>
                CarInfoCubit(
                  context.read<CarInfoRepository>(),
                  historyCubit,
                  context.read<AppConfig>().plateMarket,
                ),
          ),
        ],
        child: Scaffold(
          backgroundColor: AppColors.grey50,
          body: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),

            onPageChanged: (index) => setState(() => _currentIndex = index),
            children: [
              BlocProvider.value(
                value: context.read<QuickActionsCubit>(),
                child: HomeScreen(key: const ValueKey('home')),
              ),
              BlocProvider.value(
                value: analyticsCubit,
                child: AnalyticsScreen(
                  key: const ValueKey('analytics_tab'),
                  carNumber: carNumber,
                  onBack: () => openPage(HomePage.home),
                  initialTabIndex: _analyticsTabIndex,
                ),
              ),
              FinesScreen(
                key: const ValueKey('fines_screen'),
                onBack: () => openPage(HomePage.home),
              ),
              RemindersScreen(
                key: ValueKey('reminders_$carNumber'),
                ownerId: FirebaseAuth.instance.currentUser?.uid ?? '',
                onBack: () => openPage(HomePage.home),
              ),

              if (hasCar) ...[
                BlocProvider.value(
                  value: analyticsCubit,
                  child: AnalyticsScreen(
                    key: const ValueKey('analytics'),
                    carNumber: carNumber,
                    onBack: () => openPage(HomePage.home),
                    initialTabIndex: _analyticsTabIndex,
                  ),
                ),

                SettingsScreen(
                  key: const ValueKey('settings_screen'),
                  onBack: () => openPage(HomePage.home),
                ),
                ExportScreen(
                  key: const ValueKey('export'),
                  history: exportHistory,
                  carNumber: carNumber,
                  onBack: () => openPage(HomePage.history),
                ),
                MultiBlocProvider(
                  providers: [
                    BlocProvider.value(
                      value: context.read<RegistrationCubit>(),
                    ),
                    BlocProvider.value(
                      value: context.read<SubscriptionCubit>(),
                    ),
                  ],
                  child: RegistrationScreen(
                    key: const ValueKey('registration'),
                    onBack: () => openPage(HomePage.home),
                  ),
                ),

                BlocProvider.value(
                  value: context.read<SubscriptionCubit>(),
                  child: SubscriptionScreen(
                    onBack: () async {
                      final wrapperState = context
                          .findAncestorStateOfType<HomeScreenWrapperState>();
                      if (wrapperState != null) {
                        wrapperState.openPage(HomePage.home);
                        return;
                      }
                      context.router.root.replaceAll([
                        HomeRouteWrapper(initialPage: HomePage.home),
                      ]);
                    },
                    onPurchaseSuccess: () {
                      final wrapperState = context
                          .findAncestorStateOfType<HomeScreenWrapperState>();
                      if (wrapperState != null) {
                        wrapperState.openPage(HomePage.garage);
                        return;
                      }
                      context.router.root.replaceAll([
                        HomeRouteWrapper(initialPage: HomePage.garage),
                      ]);
                    },
                  ),
                ),

                Builder(
                  key: const ValueKey('schedule_screen'),
                  builder: (context) {
                    return FutureBuilder<SharedPreferences>(
                      future: SharedPreferences.getInstance(),
                      builder: (context, snapshot) {
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final prefs = snapshot.data!;
                        final localDataSource = ReminderLocalDataSourceImpl(
                          SharedPrefsManager(prefs),
                        );
                        final remoteDataSource = ReminderRemoteDataSourceImpl(
                          FirebaseFirestore.instance,
                        );

                        final reminderRepository = ReminderRepository(
                          localDataSource: localDataSource,
                          remoteDataSource: remoteDataSource,
                        );

                        final scheduleRepository = ScheduleRepository();

                        return ScheduleScreen(
                          repository: scheduleRepository,
                          reminderRepository: reminderRepository,
                          pushHelper: PushHelper(
                            FlutterLocalNotificationsPlugin(),
                          ),
                          carNumber: carId,
                          ownerId: FirebaseAuth.instance.currentUser?.uid ?? '',
                        );
                      },
                    );
                  },
                ),
                FuelMapScreen(key: const ValueKey('fuel-map')),
                CarWashMapScreen(key: const ValueKey('car-wash-map')),
                GarageScreen(
                  key: const ValueKey('garage_screen'),
                  onBack: () => openPage(HomePage.home),
                  onContinue: () => openPage(HomePage.home),
                ),
                ExpenseHistoryScreen(
                  key: const ValueKey('expense_history'),
                  onBack: () => openPage(HomePage.home),
                ),
              ],
            ],
          ),
          bottomNavigationBar: _isMainTab(_currentIndex)
              ? Container(
                  decoration: BoxDecoration(
                    color: AppColors.neutreBlanc,
                    border: Border(
                      top: BorderSide(color: context.brandTheme.surfaceBorder),
                    ),
                  ),
                  child: BottomNavigationBar(
                    backgroundColor: AppColors.neutreBlanc,
                    elevation: 0,
                    type: BottomNavigationBarType.fixed,
                    iconSize: 22,
                    selectedItemColor: Theme.of(context).colorScheme.primary,
                    unselectedItemColor: AppColors.catOther,
                    selectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
                    unselectedLabelStyle: const TextStyle(
                      fontWeight: FontWeight.w500,
                      fontSize: 10.5,
                    ),
                    currentIndex: _bottomNavIndexFor(_currentIndex, navPages),
                    onTap: (i) => openPage(navPages[i]),
                    items: [
                      for (final page in navPages)
                        BottomNavigationBarItem(
                          icon: _navIconWidget(page, AppColors.catOther),
                          activeIcon: _navIconWidget(
                            page,
                            Theme.of(context).colorScheme.primary,
                          ),
                          label: _navLabel(context, page),
                        ),
                    ],
                  ),
                )
              : null,
        ),
      ),
    );
  }

  bool _isMainTab(int index) {
    return index == _pageIndexMap[HomePage.home] ||
        index == _pageIndexMap[HomePage.fines] ||
        index == _pageIndexMap[HomePage.reminders] ||
        index == _pageIndexMap[HomePage.addCar] ||
        index == _pageIndexMap[HomePage.analytics] ||
        index == _pageIndexMap[HomePage.schedule] ||
        index == _pageIndexMap[HomePage.settings] ||
        index == _pageIndexMap[HomePage.history];
  }

  int _bottomNavIndexFor(int pageIndex, List<HomePage> navPages) {
    for (var i = 0; i < navPages.length; i++) {
      if (_pageIndexMap[navPages[i]] == pageIndex) return i;
    }
    return 0;
  }

  /// Material icons take the bar's selected/unselected color from the
  /// IconTheme; the History glyph is an SVG, so it gets [color] explicitly.
  Widget _navIconWidget(HomePage page, Color color) {
    if (page == HomePage.history) {
      return SvgPicture.asset(
        'assets/icons/history.svg',
        width: 22,
        height: 22,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    }
    return Icon(_navIcon(page));
  }

  IconData _navIcon(HomePage page) {
    switch (page) {
      case HomePage.fines:
        return Icons.confirmation_number_outlined;
      case HomePage.reminders:
        return Icons.notifications_none;
      case HomePage.settings:
        return Icons.settings_outlined;
      case HomePage.home:
      default:
        return Icons.home;
    }
  }

  String _navLabel(BuildContext context, HomePage page) {
    switch (page) {
      case HomePage.fines:
        return S.of(context).fines;
      case HomePage.reminders:
        return S.of(context).notifications;
      case HomePage.settings:
        return S.of(context).settings;
      case HomePage.history:
        return S.of(context).history;
      case HomePage.home:
      default:
        return S.of(context).home;
    }
  }
}
