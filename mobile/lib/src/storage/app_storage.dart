import 'package:flutter/material.dart';

import 'mock_data.dart';

/// In-memory application state store (no backend / API connections).
/// Mirrors `src/storage/meals.ts`.
class AppStorage extends ChangeNotifier {
  AppStorage({bool live = false}) {
    if (live) {
      _communityPosts = [];
      userName = selectedGovernorate = phoneNumber = '';
      _savedIds.clear();
      return;
    }
    for (final task in MockData.firstWeekChecklist) {
      _checklistDone[task.id] = task.initialDone;
    }
    _communityPosts = List<CommunityPost>.from(MockData.initialCommunityPosts);
  }

  // User Profile & Auth Form State
  bool isNewcomerMode = true;
  String userName = 'أحمد عبد الرحمن';
  String selectedGovernorate = MockData.governorates.first;
  String phoneNumber = '010 1234 5678';
  String userEmail = '';

  // Saved / Bookmarks
  final Set<String> _savedIds = {'el_ezaby'};
  bool isGuideSaved = false;
  bool isTechnicianFavorited = false;

  // Checklist
  final Map<String, bool> _checklistDone = {};

  // Booking Request State
  String selectedProblemChip = MockData.problemChips.first;
  String problemDescription = '';
  bool hasAttachedPhoto = true;
  bool isEmergencyTiming = true;
  String selectedDaySlot = 'اليوم (مساءً)';
  String selectedTimeSlot = '6:00 م - 8:00 م';
  String addressTitle = 'سكن المعادي الرئيسي';
  String addressDetails =
      'المعادي - شارع 10 متفرع من شارع 9، عمارة 14، الدور الثالث، شقة 5.';
  String addressNote = 'بجوار صيدلية العزبي - الرنان مكتوب عليه: د. مروان';

  // Tracking State
  int trackingStepIndex =
      1; // 0: confirmed, 1: on the way, 2: inspection, 3: done
  final List<String> chatMessages = [
    'أنا في أول شارع 10 داخل المعادي، 5 دقائق وأكون قدام العمارة.',
  ];

  // Community State
  late List<CommunityPost> _communityPosts;
  final Set<String> _upvotedPostIds = {};
  String selectedCommunityFilter = 'الكل';

  // Invoice & Rating State
  int selectedStars = 5;
  final Set<String> selectedPraiseChips = {
    'ملتزم بالتسعيرة المتفق عليها',
    'سريع ودقيق في الموعد',
    'لم يطلب أي إكراميات إضافية',
  };
  bool publishReviewToCommunity = true;
  String reviewText = '';

  // Getters
  String get firstName {
    final parts = userName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'أحمد' : parts.first;
  }

  String get currentDistrict {
    final parts = selectedGovernorate.split('—');
    return parts.length > 1 ? parts[1].trim() : selectedGovernorate;
  }

  String get currentCity {
    final parts = selectedGovernorate.split('—');
    return parts.first.trim();
  }

  bool isSaved(String id) => _savedIds.contains(id);

  bool isChecklistDone(String id) => _checklistDone[id] ?? false;

  int get completedChecklistCount =>
      _checklistDone.values.where((done) => done).length;

  int get totalChecklistCount => MockData.firstWeekChecklist.length;

  List<CommunityPost> get filteredCommunityPosts {
    if (selectedCommunityFilter == 'الكل') {
      return _communityPosts;
    }
    return _communityPosts
        .where((post) => post.category == selectedCommunityFilter)
        .toList();
  }

  bool isPostUpvoted(String postId) => _upvotedPostIds.contains(postId);

  // Mutators
  void setNewcomerMode(bool value) {
    isNewcomerMode = value;
    notifyListeners();
  }

  void updateUserInfo({
    String? name,
    String? governorate,
    String? phone,
    String? email,
  }) {
    if (name != null && name.trim().isNotEmpty) {
      userName = name.trim();
    }
    if (governorate != null) {
      selectedGovernorate = governorate;
    }
    if (phone != null && phone.trim().isNotEmpty) {
      phoneNumber = phone.trim();
    }
    if (email != null && email.trim().isNotEmpty) {
      userEmail = email.trim().toLowerCase();
    }
    notifyListeners();
  }

  void setGovernorate(String gov) {
    selectedGovernorate = gov;
    notifyListeners();
  }

  void toggleSaved(String id) {
    if (_savedIds.contains(id)) {
      _savedIds.remove(id);
    } else {
      _savedIds.add(id);
    }
    notifyListeners();
  }

  void toggleGuideSaved() {
    isGuideSaved = !isGuideSaved;
    notifyListeners();
  }

  void toggleTechnicianFavorite() {
    isTechnicianFavorited = !isTechnicianFavorited;
    notifyListeners();
  }

  void toggleChecklistTask(String id) {
    _checklistDone[id] = !(_checklistDone[id] ?? false);
    notifyListeners();
  }

  void setProblemChip(String chip) {
    selectedProblemChip = chip;
    notifyListeners();
  }

  void setProblemDescription(String text) {
    problemDescription = text;
    notifyListeners();
  }

  void toggleAttachedPhoto() {
    hasAttachedPhoto = !hasAttachedPhoto;
    notifyListeners();
  }

  void setTimingMode(bool emergency) {
    isEmergencyTiming = emergency;
    notifyListeners();
  }

  void setDaySlot(String day) {
    selectedDaySlot = day;
    notifyListeners();
  }

  void setTimeSlot(String slot) {
    selectedTimeSlot = slot;
    notifyListeners();
  }

  void updateAddress({
    required String title,
    required String details,
    required String note,
  }) {
    addressTitle = title;
    addressDetails = details;
    addressNote = note;
    notifyListeners();
  }

  void advanceTrackingStep() {
    if (trackingStepIndex < 3) {
      trackingStepIndex++;
      notifyListeners();
    }
  }

  void resetTracking() {
    trackingStepIndex = 1;
    notifyListeners();
  }

  void addChatMessage(String msg) {
    if (msg.trim().isEmpty) return;
    chatMessages.add(msg.trim());
    notifyListeners();
  }

  void setCommunityFilter(String filter) {
    selectedCommunityFilter = filter;
    notifyListeners();
  }

  void toggleUpvotePost(String postId) {
    final idx = _communityPosts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;
    final post = _communityPosts[idx];
    if (_upvotedPostIds.contains(postId)) {
      _upvotedPostIds.remove(postId);
      _communityPosts[idx] = post.copyWith(helpfulCount: post.helpfulCount - 1);
    } else {
      _upvotedPostIds.add(postId);
      _communityPosts[idx] = post.copyWith(helpfulCount: post.helpfulCount + 1);
    }
    notifyListeners();
  }

  void addCommunityPost({
    required String category,
    required String title,
    required String body,
  }) {
    final newPost = CommunityPost(
      id: 'post_${DateTime.now().millisecondsSinceEpoch}',
      category: category,
      authorName: userName,
      authorMeta: 'مقيم في $currentDistrict — الآن',
      authorBadge: 'سؤال جديد',
      timeAgo: 'الآن',
      questionTitle: title,
      body: body,
      helpfulCount: 1,
      repliesCount: 0,
    );
    _communityPosts.insert(0, newPost);
    notifyListeners();
  }

  void setStars(int stars) {
    selectedStars = stars;
    notifyListeners();
  }

  void togglePraiseChip(String chip) {
    if (selectedPraiseChips.contains(chip)) {
      selectedPraiseChips.remove(chip);
    } else {
      selectedPraiseChips.add(chip);
    }
    notifyListeners();
  }

  void setPublishReview(bool val) {
    publishReviewToCommunity = val;
    notifyListeners();
  }

  void setReviewText(String val) {
    reviewText = val;
  }
}

/// InheritedNotifier scope so screens & components can read AppStorage cleanly
/// without external state-management packages.
class AppStorageScope extends InheritedNotifier<AppStorage> {
  const AppStorageScope({
    super.key,
    required AppStorage storage,
    required super.child,
  }) : super(notifier: storage);

  static AppStorage of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppStorageScope>();
    assert(scope != null, 'AppStorageScope not found in widget tree');
    return scope!.notifier!;
  }

  static AppStorage read(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<AppStorageScope>();
    final scope = element?.widget as AppStorageScope?;
    assert(scope != null, 'AppStorageScope not found in widget tree');
    return scope!.notifier!;
  }
}
