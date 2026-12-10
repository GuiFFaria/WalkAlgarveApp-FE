import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Walk Algarve'**
  String get appTitle;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @language_switch_label.
  ///
  /// In en, this message translates to:
  /// **'Switch to Portuguese'**
  String get language_switch_label;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @description.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @zones.
  ///
  /// In en, this message translates to:
  /// **'Zones'**
  String get zones;

  /// No description provided for @trails.
  ///
  /// In en, this message translates to:
  /// **'Trails'**
  String get trails;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @explore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get explore;

  /// No description provided for @coming_soon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get coming_soon;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get account;

  /// No description provided for @email_label.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email_label;

  /// No description provided for @password_label.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password_label;

  /// No description provided for @confirm_password.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirm_password;

  /// No description provided for @username_label.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username_label;

  /// No description provided for @fill_all_fields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all fields.'**
  String get fill_all_fields;

  /// No description provided for @login_success.
  ///
  /// In en, this message translates to:
  /// **'Login successful!'**
  String get login_success;

  /// No description provided for @login_failed.
  ///
  /// In en, this message translates to:
  /// **'Login failed.'**
  String get login_failed;

  /// No description provided for @passwords_no_match.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get passwords_no_match;

  /// No description provided for @register_requires_internet.
  ///
  /// In en, this message translates to:
  /// **'You must be connected to the internet to register.'**
  String get register_requires_internet;

  /// No description provided for @register_success.
  ///
  /// In en, this message translates to:
  /// **'Registration successful! Please login.'**
  String get register_success;

  /// No description provided for @register_failed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed.'**
  String get register_failed;

  /// No description provided for @no_connection_login.
  ///
  /// In en, this message translates to:
  /// **'No connection — please log in online first.'**
  String get no_connection_login;

  /// No description provided for @session_expired.
  ///
  /// In en, this message translates to:
  /// **'Session expired — please log in again.'**
  String get session_expired;

  /// No description provided for @aboutZone.
  ///
  /// In en, this message translates to:
  /// **'About this zone'**
  String get aboutZone;

  /// No description provided for @viewTrails.
  ///
  /// In en, this message translates to:
  /// **'View Trails'**
  String get viewTrails;

  /// No description provided for @unlockZone.
  ///
  /// In en, this message translates to:
  /// **'Unlock zone'**
  String get unlockZone;

  /// No description provided for @unlock_zone_title.
  ///
  /// In en, this message translates to:
  /// **'Unlock {zone}?'**
  String unlock_zone_title(String zone);

  /// No description provided for @unlock_zone_body.
  ///
  /// In en, this message translates to:
  /// **'The zone is added to your account. It\'s free for now.'**
  String get unlock_zone_body;

  /// No description provided for @unlock_zone_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t unlock the zone. Check your connection.'**
  String get unlock_zone_failed;

  /// No description provided for @your_zones.
  ///
  /// In en, this message translates to:
  /// **'Your zones'**
  String get your_zones;

  /// No description provided for @other_zones.
  ///
  /// In en, this message translates to:
  /// **'Other zones'**
  String get other_zones;

  /// No description provided for @zone_unlocked.
  ///
  /// In en, this message translates to:
  /// **'Unlocked'**
  String get zone_unlocked;

  /// No description provided for @zone_locked.
  ///
  /// In en, this message translates to:
  /// **'Locked'**
  String get zone_locked;

  /// No description provided for @zone_photo.
  ///
  /// In en, this message translates to:
  /// **'Zone photo'**
  String get zone_photo;

  /// No description provided for @offline_zones.
  ///
  /// In en, this message translates to:
  /// **'No connection. Showing zones saved on this phone.'**
  String get offline_zones;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Algarve'**
  String get welcome;

  /// No description provided for @no_zones_available.
  ///
  /// In en, this message translates to:
  /// **'No zones available.'**
  String get no_zones_available;

  /// No description provided for @select_municipality.
  ///
  /// In en, this message translates to:
  /// **'Select Municipality'**
  String get select_municipality;

  /// No description provided for @show_all.
  ///
  /// In en, this message translates to:
  /// **'Show All'**
  String get show_all;

  /// No description provided for @no_description.
  ///
  /// In en, this message translates to:
  /// **'No description available.'**
  String get no_description;

  /// No description provided for @no_trails_available.
  ///
  /// In en, this message translates to:
  /// **'No trails available.'**
  String get no_trails_available;

  /// No description provided for @untitled_trail.
  ///
  /// In en, this message translates to:
  /// **'Untitled Trail'**
  String get untitled_trail;

  /// No description provided for @bike_friendly.
  ///
  /// In en, this message translates to:
  /// **'Bike Friendly'**
  String get bike_friendly;

  /// No description provided for @no_bikes.
  ///
  /// In en, this message translates to:
  /// **'No Bikes'**
  String get no_bikes;

  /// No description provided for @start_trail_title.
  ///
  /// In en, this message translates to:
  /// **'Start trail?'**
  String get start_trail_title;

  /// No description provided for @start_trail_body.
  ///
  /// In en, this message translates to:
  /// **'Do you want to start the trail now?'**
  String get start_trail_body;

  /// No description provided for @poi_default_name.
  ///
  /// In en, this message translates to:
  /// **'Point of Interest'**
  String get poi_default_name;

  /// No description provided for @fauna.
  ///
  /// In en, this message translates to:
  /// **'Fauna'**
  String get fauna;

  /// No description provided for @flora.
  ///
  /// In en, this message translates to:
  /// **'Flora'**
  String get flora;

  /// No description provided for @geology.
  ///
  /// In en, this message translates to:
  /// **'Geology'**
  String get geology;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messages;

  /// No description provided for @send_message.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get send_message;

  /// No description provided for @user_messages.
  ///
  /// In en, this message translates to:
  /// **'User messages'**
  String get user_messages;

  /// No description provided for @no_info.
  ///
  /// In en, this message translates to:
  /// **'No information available.'**
  String get no_info;

  /// No description provided for @leave_message.
  ///
  /// In en, this message translates to:
  /// **'Leave a message'**
  String get leave_message;

  /// No description provided for @poi_messages_empty.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get poi_messages_empty;

  /// No description provided for @poi_messages_error.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the messages. Please try again.'**
  String get poi_messages_error;

  /// No description provided for @poi_messages_offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Messages can\'t be loaded.'**
  String get poi_messages_offline;

  /// No description provided for @poi_message_send_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send your message. Please try again.'**
  String get poi_message_send_failed;

  /// No description provided for @poi_message_send_offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Your message wasn\'t sent.'**
  String get poi_message_send_offline;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @change_language.
  ///
  /// In en, this message translates to:
  /// **'Change language'**
  String get change_language;

  /// No description provided for @language_portuguese.
  ///
  /// In en, this message translates to:
  /// **'Português'**
  String get language_portuguese;

  /// No description provided for @language_english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get language_english;

  /// No description provided for @change_password.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get change_password;

  /// No description provided for @current_password_label.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get current_password_label;

  /// No description provided for @new_password_label.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get new_password_label;

  /// No description provided for @change_password_success.
  ///
  /// In en, this message translates to:
  /// **'Password updated.'**
  String get change_password_success;

  /// No description provided for @change_password_failed.
  ///
  /// In en, this message translates to:
  /// **'Could not update your password. Please try again.'**
  String get change_password_failed;

  /// No description provided for @change_password_wrong_current.
  ///
  /// In en, this message translates to:
  /// **'Your current password is incorrect.'**
  String get change_password_wrong_current;

  /// No description provided for @change_password_same_as_current.
  ///
  /// In en, this message translates to:
  /// **'The new password must be different from the current one.'**
  String get change_password_same_as_current;

  /// No description provided for @change_password_offline.
  ///
  /// In en, this message translates to:
  /// **'You are offline. Connect to the internet to change your password.'**
  String get change_password_offline;

  /// No description provided for @rate_limited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again in a minute.'**
  String get rate_limited;

  /// No description provided for @invalid_credentials.
  ///
  /// In en, this message translates to:
  /// **'Incorrect email or password.'**
  String get invalid_credentials;

  /// No description provided for @email_taken.
  ///
  /// In en, this message translates to:
  /// **'That email is already registered.'**
  String get email_taken;

  /// No description provided for @username_taken.
  ///
  /// In en, this message translates to:
  /// **'That username is already taken.'**
  String get username_taken;

  /// No description provided for @weak_password.
  ///
  /// In en, this message translates to:
  /// **'That password is too weak. Choose a stronger one.'**
  String get weak_password;

  /// No description provided for @hidden_author.
  ///
  /// In en, this message translates to:
  /// **'Hiker'**
  String get hidden_author;

  /// No description provided for @manage_offline_maps.
  ///
  /// In en, this message translates to:
  /// **'Manage offline maps'**
  String get manage_offline_maps;

  /// No description provided for @trail_history_option.
  ///
  /// In en, this message translates to:
  /// **'Trail history'**
  String get trail_history_option;

  /// No description provided for @trail_photo.
  ///
  /// In en, this message translates to:
  /// **'Trail photo'**
  String get trail_photo;

  /// No description provided for @view_map.
  ///
  /// In en, this message translates to:
  /// **'View map'**
  String get view_map;

  /// No description provided for @offline_saved_data.
  ///
  /// In en, this message translates to:
  /// **'No connection. Showing saved data.'**
  String get offline_saved_data;

  /// No description provided for @difficulty_easy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get difficulty_easy;

  /// No description provided for @difficulty_moderate.
  ///
  /// In en, this message translates to:
  /// **'Moderate'**
  String get difficulty_moderate;

  /// No description provided for @difficulty_hard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get difficulty_hard;

  /// No description provided for @favorite_add.
  ///
  /// In en, this message translates to:
  /// **'Add to favorites'**
  String get favorite_add;

  /// No description provided for @favorite_remove.
  ///
  /// In en, this message translates to:
  /// **'Remove from favorites'**
  String get favorite_remove;

  /// No description provided for @zone_subtitle.
  ///
  /// In en, this message translates to:
  /// **'{zone} zone'**
  String zone_subtitle(String zone);

  /// No description provided for @favorite_added.
  ///
  /// In en, this message translates to:
  /// **'Added to favorites'**
  String get favorite_added;

  /// No description provided for @favorite_removed.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites'**
  String get favorite_removed;

  /// No description provided for @favorite_added_offline.
  ///
  /// In en, this message translates to:
  /// **'Saved as favorite (offline)'**
  String get favorite_added_offline;

  /// No description provided for @favorite_removed_offline.
  ///
  /// In en, this message translates to:
  /// **'Removed from favorites (offline)'**
  String get favorite_removed_offline;

  /// No description provided for @finish_trail_button.
  ///
  /// In en, this message translates to:
  /// **'Finish trail'**
  String get finish_trail_button;

  /// No description provided for @finish_trail_title.
  ///
  /// In en, this message translates to:
  /// **'Finish Trail?'**
  String get finish_trail_title;

  /// No description provided for @finish_trail_body.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t reached the end yet. The walk is saved to your history as not completed.'**
  String get finish_trail_body;

  /// No description provided for @finish_trail_rating.
  ///
  /// In en, this message translates to:
  /// **'Rate this trail'**
  String get finish_trail_rating;

  /// No description provided for @review_comment_hint.
  ///
  /// In en, this message translates to:
  /// **'Leave a comment (optional)...'**
  String get review_comment_hint;

  /// No description provided for @finish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get finish;

  /// No description provided for @trail_completed_title.
  ///
  /// In en, this message translates to:
  /// **'You completed this trail!'**
  String get trail_completed_title;

  /// No description provided for @completion_distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get completion_distance;

  /// No description provided for @completion_duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get completion_duration;

  /// No description provided for @completion_points.
  ///
  /// In en, this message translates to:
  /// **'Points visited'**
  String get completion_points;

  /// No description provided for @completion_offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. The walk and your rating are kept and sent when you are back online.'**
  String get completion_offline;

  /// No description provided for @star_count.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 star} other{{count} stars}}'**
  String star_count(int count);

  /// No description provided for @not_now.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get not_now;

  /// No description provided for @total_distance.
  ///
  /// In en, this message translates to:
  /// **'Distance walked'**
  String get total_distance;

  /// No description provided for @total_time.
  ///
  /// In en, this message translates to:
  /// **'Total time'**
  String get total_time;

  /// No description provided for @walk_waiting.
  ///
  /// In en, this message translates to:
  /// **'Walk kept on this phone. It will be sent later.'**
  String get walk_waiting;

  /// No description provided for @walk_refused.
  ///
  /// In en, this message translates to:
  /// **'The walk couldn\'t be saved. It is kept on this phone, see Profile.'**
  String get walk_refused;

  /// No description provided for @walk_not_stored.
  ///
  /// In en, this message translates to:
  /// **'The walk couldn\'t be saved on this phone.'**
  String get walk_not_stored;

  /// No description provided for @walk_saved.
  ///
  /// In en, this message translates to:
  /// **'Walk saved.'**
  String get walk_saved;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @unsaved_walk_title.
  ///
  /// In en, this message translates to:
  /// **'Walk not saved'**
  String get unsaved_walk_title;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @discard_walk_title.
  ///
  /// In en, this message translates to:
  /// **'Discard this walk?'**
  String get discard_walk_title;

  /// No description provided for @discard_walk_body.
  ///
  /// In en, this message translates to:
  /// **'It will be deleted from this phone and cannot be recovered.'**
  String get discard_walk_body;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @tracking_notification_title.
  ///
  /// In en, this message translates to:
  /// **'Walk Algarve is tracking your walk'**
  String get tracking_notification_title;

  /// No description provided for @tracking_notification_text.
  ///
  /// In en, this message translates to:
  /// **'Tap to return to the map'**
  String get tracking_notification_text;

  /// No description provided for @tracking_notification_channel.
  ///
  /// In en, this message translates to:
  /// **'Walk tracking'**
  String get tracking_notification_channel;

  /// No description provided for @trail_history_incomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get trail_history_incomplete;

  /// No description provided for @trail_history_empty.
  ///
  /// In en, this message translates to:
  /// **'No walks yet. Finish a trail and it will show up here.'**
  String get trail_history_empty;

  /// No description provided for @trail_history_error.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your history. Please try again.'**
  String get trail_history_error;

  /// No description provided for @trail_history_offline_empty.
  ///
  /// In en, this message translates to:
  /// **'No connection, and no history is saved on this phone yet.'**
  String get trail_history_offline_empty;

  /// No description provided for @trail_history_refresh_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh your history. Showing saved data.'**
  String get trail_history_refresh_failed;

  /// No description provided for @favorites_empty.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet. Tap the heart on a trail to keep it here.'**
  String get favorites_empty;

  /// No description provided for @favorites_error.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your favorites. Please try again.'**
  String get favorites_error;

  /// No description provided for @favorites_offline_empty.
  ///
  /// In en, this message translates to:
  /// **'No connection, and no favorites are saved on this phone yet.'**
  String get favorites_offline_empty;

  /// No description provided for @favorites_refresh_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh your favorites. Showing saved data.'**
  String get favorites_refresh_failed;

  /// No description provided for @review_visibility_notice.
  ///
  /// In en, this message translates to:
  /// **'Your rating and comment are visible to other users.'**
  String get review_visibility_notice;

  /// No description provided for @review_publish.
  ///
  /// In en, this message translates to:
  /// **'Publish review'**
  String get review_publish;

  /// No description provided for @review_published_title.
  ///
  /// In en, this message translates to:
  /// **'Review published'**
  String get review_published_title;

  /// No description provided for @review_published_body.
  ///
  /// In en, this message translates to:
  /// **'Thank you for sharing your opinion.'**
  String get review_published_body;

  /// No description provided for @review_waiting_title.
  ///
  /// In en, this message translates to:
  /// **'Review saved'**
  String get review_waiting_title;

  /// No description provided for @review_waiting_body.
  ///
  /// In en, this message translates to:
  /// **'It will be published later, once it can be sent.'**
  String get review_waiting_body;

  /// No description provided for @review_publish_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t publish your review. Please try again.'**
  String get review_publish_failed;

  /// No description provided for @review_already.
  ///
  /// In en, this message translates to:
  /// **'You have already reviewed this trail.'**
  String get review_already;

  /// No description provided for @review_view_reviews.
  ///
  /// In en, this message translates to:
  /// **'View reviews'**
  String get review_view_reviews;

  /// No description provided for @review_view_history.
  ///
  /// In en, this message translates to:
  /// **'View history'**
  String get review_view_history;

  /// No description provided for @reviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get reviews;

  /// No description provided for @reviews_none.
  ///
  /// In en, this message translates to:
  /// **'No reviews yet'**
  String get reviews_none;

  /// No description provided for @reviews_empty_body.
  ///
  /// In en, this message translates to:
  /// **'Complete this trail to leave the first one.'**
  String get reviews_empty_body;

  /// No description provided for @reviews_error.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the reviews. Please try again.'**
  String get reviews_error;

  /// No description provided for @reviews_offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Reviews can\'t be loaded.'**
  String get reviews_offline;

  /// No description provided for @review_yours.
  ///
  /// In en, this message translates to:
  /// **'Your review'**
  String get review_yours;

  /// No description provided for @review_count.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 review} other{{count} reviews}}'**
  String review_count(int count);

  /// No description provided for @reviews_average.
  ///
  /// In en, this message translates to:
  /// **'Average out of 5 · {reviews}'**
  String reviews_average(String reviews);

  /// No description provided for @rating_out_of_five.
  ///
  /// In en, this message translates to:
  /// **'{rating} out of 5 stars'**
  String rating_out_of_five(int rating);

  /// No description provided for @profile_picture_upload_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload the photo. Please try again.'**
  String get profile_picture_upload_failed;

  /// No description provided for @profile_picture_offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. The photo wasn\'t uploaded.'**
  String get profile_picture_offline;

  /// No description provided for @profile_picture_unsupported.
  ///
  /// In en, this message translates to:
  /// **'This image format isn\'t supported. Choose a JPEG, PNG or WebP photo.'**
  String get profile_picture_unsupported;

  /// No description provided for @trail_progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get trail_progress;

  /// No description provided for @trail_time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get trail_time;

  /// No description provided for @trail_progress_total.
  ///
  /// In en, this message translates to:
  /// **'of {distance}'**
  String trail_progress_total(String distance);

  /// No description provided for @map_imagery_attribution.
  ///
  /// In en, this message translates to:
  /// **'Imagery: {sources}'**
  String map_imagery_attribution(String sources);

  /// No description provided for @map_osm_attribution.
  ///
  /// In en, this message translates to:
  /// **'© OpenStreetMap contributors'**
  String get map_osm_attribution;

  /// No description provided for @compass_title.
  ///
  /// In en, this message translates to:
  /// **'Compass'**
  String get compass_title;

  /// No description provided for @compass_open.
  ///
  /// In en, this message translates to:
  /// **'Open compass'**
  String get compass_open;

  /// No description provided for @compass_reading.
  ///
  /// In en, this message translates to:
  /// **'Reading the compass'**
  String get compass_reading;

  /// No description provided for @compass_unavailable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the compass on this phone.'**
  String get compass_unavailable;

  /// No description provided for @compass_needs_location.
  ///
  /// In en, this message translates to:
  /// **'The compass needs your location.'**
  String get compass_needs_location;

  /// No description provided for @compass_next_point.
  ///
  /// In en, this message translates to:
  /// **'Next point'**
  String get compass_next_point;

  /// No description provided for @compass_straight_line.
  ///
  /// In en, this message translates to:
  /// **'straight line'**
  String get compass_straight_line;

  /// No description provided for @compass_your_coordinates.
  ///
  /// In en, this message translates to:
  /// **'Your coordinates'**
  String get compass_your_coordinates;

  /// No description provided for @compass_no_location.
  ///
  /// In en, this message translates to:
  /// **'Location not available yet'**
  String get compass_no_location;

  /// No description provided for @compass_dial_label.
  ///
  /// In en, this message translates to:
  /// **'Heading {degrees} degrees, {direction}.'**
  String compass_dial_label(int degrees, String direction);

  /// No description provided for @compass_dial_point_label.
  ///
  /// In en, this message translates to:
  /// **'Point {letter} is at {bearing} degrees.'**
  String compass_dial_point_label(String letter, int bearing);

  /// No description provided for @compass_direction_name.
  ///
  /// In en, this message translates to:
  /// **'{point, select, n{North} nne{North-northeast} ne{Northeast} ene{East-northeast} e{East} ese{East-southeast} se{Southeast} sse{South-southeast} s{South} ssw{South-southwest} sw{Southwest} wsw{West-southwest} w{West} wnw{West-northwest} nw{Northwest} nnw{North-northwest} other{}}'**
  String compass_direction_name(String point);

  /// No description provided for @compass_direction_short.
  ///
  /// In en, this message translates to:
  /// **'{point, select, n{N} nne{NNE} ne{NE} ene{ENE} e{E} ese{ESE} se{SE} sse{SSE} s{S} ssw{SSW} sw{SW} wsw{WSW} w{W} wnw{WNW} nw{NW} nnw{NNW} other{}}'**
  String compass_direction_short(String point);

  /// No description provided for @permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissions;

  /// No description provided for @permission_location.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get permission_location;

  /// No description provided for @permission_notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get permission_notifications;

  /// No description provided for @settings_cannot_open.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the settings. Change this in your device or browser settings.'**
  String get settings_cannot_open;

  /// No description provided for @app_version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get app_version;

  /// No description provided for @map_data_credits.
  ///
  /// In en, this message translates to:
  /// **'Map data'**
  String get map_data_credits;

  /// No description provided for @offline_map_download.
  ///
  /// In en, this message translates to:
  /// **'Download map'**
  String get offline_map_download;

  /// No description provided for @offline_map_hint.
  ///
  /// In en, this message translates to:
  /// **'Shows the map without a connection, up to about 250 m from the trail.'**
  String get offline_map_hint;

  /// No description provided for @offline_map_downloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading map: {percent}%'**
  String offline_map_downloading(int percent);

  /// No description provided for @offline_map_ready.
  ///
  /// In en, this message translates to:
  /// **'Map available offline · {size}'**
  String offline_map_ready(String size);

  /// No description provided for @offline_map_offline.
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to download the map.'**
  String get offline_map_offline;

  /// No description provided for @offline_map_storage.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the map. Check the free space on your phone.'**
  String get offline_map_storage;

  /// No description provided for @offline_map_failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the map. Try again later.'**
  String get offline_map_failed;

  /// No description provided for @offline_maps_empty_title.
  ///
  /// In en, this message translates to:
  /// **'No offline maps'**
  String get offline_maps_empty_title;

  /// No description provided for @offline_maps_empty_body.
  ///
  /// In en, this message translates to:
  /// **'Open a trail and download its map to see it without a connection.'**
  String get offline_maps_empty_body;

  /// No description provided for @offline_map_delete.
  ///
  /// In en, this message translates to:
  /// **'Delete map'**
  String get offline_map_delete;

  /// No description provided for @offline_map_delete_title.
  ///
  /// In en, this message translates to:
  /// **'Delete this map?'**
  String get offline_map_delete_title;

  /// No description provided for @offline_map_delete_body.
  ///
  /// In en, this message translates to:
  /// **'{trail} will need a connection to show the map again.'**
  String offline_map_delete_body(String trail);

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @search_trails.
  ///
  /// In en, this message translates to:
  /// **'Search trails'**
  String get search_trails;

  /// No description provided for @clear_search.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clear_search;

  /// No description provided for @filters.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get filters;

  /// No description provided for @filter_difficulty.
  ///
  /// In en, this message translates to:
  /// **'Difficulty'**
  String get filter_difficulty;

  /// No description provided for @filter_max_distance.
  ///
  /// In en, this message translates to:
  /// **'Maximum distance · {value}'**
  String filter_max_distance(String value);

  /// No description provided for @filter_max_duration.
  ///
  /// In en, this message translates to:
  /// **'Maximum duration · {value}'**
  String filter_max_duration(String value);

  /// No description provided for @filter_no_limit.
  ///
  /// In en, this message translates to:
  /// **'no limit'**
  String get filter_no_limit;

  /// No description provided for @filter_up_to.
  ///
  /// In en, this message translates to:
  /// **'Up to {value}'**
  String filter_up_to(String value);

  /// No description provided for @filter_route_type.
  ///
  /// In en, this message translates to:
  /// **'Route type'**
  String get filter_route_type;

  /// No description provided for @filter_all_routes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filter_all_routes;

  /// No description provided for @filter_circular.
  ///
  /// In en, this message translates to:
  /// **'Circular'**
  String get filter_circular;

  /// No description provided for @filter_linear.
  ///
  /// In en, this message translates to:
  /// **'Linear'**
  String get filter_linear;

  /// No description provided for @filter_bikes.
  ///
  /// In en, this message translates to:
  /// **'Bikes'**
  String get filter_bikes;

  /// No description provided for @filter_bikes_only.
  ///
  /// In en, this message translates to:
  /// **'Only trails that allow them'**
  String get filter_bikes_only;

  /// No description provided for @sort_by.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sort_by;

  /// No description provided for @sort_distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get sort_distance;

  /// No description provided for @sort_duration.
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get sort_duration;

  /// No description provided for @sort_difficulty.
  ///
  /// In en, this message translates to:
  /// **'Difficulty'**
  String get sort_difficulty;

  /// No description provided for @sort_rating.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get sort_rating;

  /// No description provided for @clear_filters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clear_filters;

  /// No description provided for @show_trails.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 trail} other{Show {count} trails}}'**
  String show_trails(int count);

  /// No description provided for @trails_sorted_by.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 trail} other{{count} trails}} · sorted by {sort}'**
  String trails_sorted_by(int count, String sort);

  /// No description provided for @no_trails_found.
  ///
  /// In en, this message translates to:
  /// **'No trails found'**
  String get no_trails_found;

  /// No description provided for @no_trails_found_body.
  ///
  /// In en, this message translates to:
  /// **'Try another name or remove some filters.'**
  String get no_trails_found_body;

  /// No description provided for @clear_search_and_filters.
  ///
  /// In en, this message translates to:
  /// **'Clear search and filters'**
  String get clear_search_and_filters;

  /// No description provided for @condition_title.
  ///
  /// In en, this message translates to:
  /// **'Trail condition'**
  String get condition_title;

  /// No description provided for @condition_good.
  ///
  /// In en, this message translates to:
  /// **'Good condition'**
  String get condition_good;

  /// No description provided for @condition_muddy.
  ///
  /// In en, this message translates to:
  /// **'Muddy'**
  String get condition_muddy;

  /// No description provided for @condition_overgrown.
  ///
  /// In en, this message translates to:
  /// **'Overgrown'**
  String get condition_overgrown;

  /// No description provided for @condition_obstacle.
  ///
  /// In en, this message translates to:
  /// **'Obstacle on the path'**
  String get condition_obstacle;

  /// No description provided for @condition_other.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get condition_other;

  /// No description provided for @condition_still_there.
  ///
  /// In en, this message translates to:
  /// **'Still there'**
  String get condition_still_there;

  /// No description provided for @condition_resolved.
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get condition_resolved;

  /// No description provided for @condition_age.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =0{Today} =1{Yesterday} other{{days} days ago}}'**
  String condition_age(int days);

  /// No description provided for @condition_confirmations.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 walker confirms} other{{count} walkers confirm}}'**
  String condition_confirmations(int count);

  /// No description provided for @condition_see_all.
  ///
  /// In en, this message translates to:
  /// **'See all reports ({count})'**
  String condition_see_all(int count);

  /// No description provided for @condition_report.
  ///
  /// In en, this message translates to:
  /// **'Report condition'**
  String get condition_report;

  /// No description provided for @condition_reports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get condition_reports;

  /// No description provided for @condition_last_days.
  ///
  /// In en, this message translates to:
  /// **'Last 30 days'**
  String get condition_last_days;

  /// No description provided for @condition_none.
  ///
  /// In en, this message translates to:
  /// **'No recent reports'**
  String get condition_none;

  /// No description provided for @condition_none_body.
  ///
  /// In en, this message translates to:
  /// **'If you walked this trail recently, tell others how you found it.'**
  String get condition_none_body;

  /// No description provided for @condition_yours.
  ///
  /// In en, this message translates to:
  /// **'Your report'**
  String get condition_yours;

  /// No description provided for @condition_flag.
  ///
  /// In en, this message translates to:
  /// **'Flag report'**
  String get condition_flag;

  /// No description provided for @condition_flagged.
  ///
  /// In en, this message translates to:
  /// **'Flagged'**
  String get condition_flagged;

  /// No description provided for @condition_flag_confirm.
  ///
  /// In en, this message translates to:
  /// **'Flag reports that are false or offensive.'**
  String get condition_flag_confirm;

  /// No description provided for @condition_flag_action.
  ///
  /// In en, this message translates to:
  /// **'Flag'**
  String get condition_flag_action;

  /// No description provided for @condition_question.
  ///
  /// In en, this message translates to:
  /// **'How is the trail?'**
  String get condition_question;

  /// No description provided for @condition_note.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get condition_note;

  /// No description provided for @condition_note_hint.
  ///
  /// In en, this message translates to:
  /// **'What did you find, and where?'**
  String get condition_note_hint;

  /// No description provided for @condition_visibility.
  ///
  /// In en, this message translates to:
  /// **'Your report is visible to other users for 30 days.'**
  String get condition_visibility;

  /// No description provided for @condition_publish.
  ///
  /// In en, this message translates to:
  /// **'Publish report'**
  String get condition_publish;

  /// No description provided for @condition_published.
  ///
  /// In en, this message translates to:
  /// **'Report published.'**
  String get condition_published;

  /// No description provided for @condition_answer_sent.
  ///
  /// In en, this message translates to:
  /// **'Thanks for your answer.'**
  String get condition_answer_sent;

  /// No description provided for @condition_offline.
  ///
  /// In en, this message translates to:
  /// **'No connection. Reporting and answering need a connection.'**
  String get condition_offline;

  /// No description provided for @condition_needs_connection.
  ///
  /// In en, this message translates to:
  /// **'This needs an internet connection.'**
  String get condition_needs_connection;

  /// No description provided for @condition_load_failed.
  ///
  /// In en, this message translates to:
  /// **'The reports could not be loaded.'**
  String get condition_load_failed;

  /// No description provided for @condition_no_recent_walk.
  ///
  /// In en, this message translates to:
  /// **'Only people who walked this trail in the last 7 days can report on it. If you are walking it now, finish the walk first.'**
  String get condition_no_recent_walk;

  /// No description provided for @condition_report_flagged.
  ///
  /// In en, this message translates to:
  /// **'Your report on this trail was flagged. You cannot post a new one yet.'**
  String get condition_report_flagged;

  /// No description provided for @condition_own_report.
  ///
  /// In en, this message translates to:
  /// **'You cannot answer your own report.'**
  String get condition_own_report;

  /// No description provided for @condition_already_voted.
  ///
  /// In en, this message translates to:
  /// **'You have already answered this report.'**
  String get condition_already_voted;

  /// No description provided for @condition_already_flagged.
  ///
  /// In en, this message translates to:
  /// **'You have already flagged this report.'**
  String get condition_already_flagged;

  /// No description provided for @condition_gone.
  ///
  /// In en, this message translates to:
  /// **'This report is no longer active.'**
  String get condition_gone;

  /// No description provided for @condition_send_failed.
  ///
  /// In en, this message translates to:
  /// **'It could not be sent. Try again.'**
  String get condition_send_failed;

  /// No description provided for @achievements_title.
  ///
  /// In en, this message translates to:
  /// **'Passport and points'**
  String get achievements_title;

  /// No description provided for @points_today.
  ///
  /// In en, this message translates to:
  /// **'Today: {earned} of {cap} points'**
  String points_today(int earned, int cap);

  /// No description provided for @points_amount.
  ///
  /// In en, this message translates to:
  /// **'+{points} pts'**
  String points_amount(int points);

  /// No description provided for @points_history_empty.
  ///
  /// In en, this message translates to:
  /// **'No points yet'**
  String get points_history_empty;

  /// No description provided for @points_history_empty_body.
  ///
  /// In en, this message translates to:
  /// **'Visit points of interest and complete trails to earn your first points.'**
  String get points_history_empty_body;

  /// No description provided for @points_history_error.
  ///
  /// In en, this message translates to:
  /// **'The points history could not be loaded.'**
  String get points_history_error;

  /// No description provided for @points_history_offline_empty.
  ///
  /// In en, this message translates to:
  /// **'No connection and no saved points history.'**
  String get points_history_offline_empty;

  /// No description provided for @points_load_more.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get points_load_more;

  /// No description provided for @points_load_more_failed.
  ///
  /// In en, this message translates to:
  /// **'More entries could not be loaded. Try again.'**
  String get points_load_more_failed;

  /// No description provided for @points_kind_poi_first_visit.
  ///
  /// In en, this message translates to:
  /// **'First visit to a point of interest'**
  String get points_kind_poi_first_visit;

  /// No description provided for @points_kind_trail_completion.
  ///
  /// In en, this message translates to:
  /// **'Trail completed'**
  String get points_kind_trail_completion;

  /// No description provided for @points_kind_report_confirmed.
  ///
  /// In en, this message translates to:
  /// **'Trail report confirmed'**
  String get points_kind_report_confirmed;

  /// No description provided for @points_kind_other.
  ///
  /// In en, this message translates to:
  /// **'Points earned'**
  String get points_kind_other;

  /// No description provided for @badges_title.
  ///
  /// In en, this message translates to:
  /// **'Badges'**
  String get badges_title;

  /// No description provided for @badge_track_distance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get badge_track_distance;

  /// No description provided for @badge_track_trails.
  ///
  /// In en, this message translates to:
  /// **'Trails'**
  String get badge_track_trails;

  /// No description provided for @badge_track_reports.
  ///
  /// In en, this message translates to:
  /// **'Reporter'**
  String get badge_track_reports;

  /// No description provided for @badge_tier_bronze.
  ///
  /// In en, this message translates to:
  /// **'Bronze'**
  String get badge_tier_bronze;

  /// No description provided for @badge_tier_silver.
  ///
  /// In en, this message translates to:
  /// **'Silver'**
  String get badge_tier_silver;

  /// No description provided for @badge_tier_gold.
  ///
  /// In en, this message translates to:
  /// **'Gold'**
  String get badge_tier_gold;

  /// No description provided for @badge_progress_distance.
  ///
  /// In en, this message translates to:
  /// **'{progress} / {goal} km'**
  String badge_progress_distance(String progress, int goal);

  /// No description provided for @badge_progress_count.
  ///
  /// In en, this message translates to:
  /// **'{progress} / {goal}'**
  String badge_progress_count(int progress, int goal);

  /// No description provided for @badge_all_unlocked.
  ///
  /// In en, this message translates to:
  /// **'All levels unlocked'**
  String get badge_all_unlocked;

  /// No description provided for @badge_celebration_title.
  ///
  /// In en, this message translates to:
  /// **'Badge unlocked'**
  String get badge_celebration_title;

  /// No description provided for @passport_title.
  ///
  /// In en, this message translates to:
  /// **'Passport'**
  String get passport_title;

  /// No description provided for @passport_empty.
  ///
  /// In en, this message translates to:
  /// **'No stamps yet'**
  String get passport_empty;

  /// No description provided for @passport_empty_body.
  ///
  /// In en, this message translates to:
  /// **'Complete a trail to earn your first stamp.'**
  String get passport_empty_body;

  /// No description provided for @passport_stamp_on.
  ///
  /// In en, this message translates to:
  /// **'Completed {date}'**
  String passport_stamp_on(String date);

  /// No description provided for @achievements_how_title.
  ///
  /// In en, this message translates to:
  /// **'How to earn points'**
  String get achievements_how_title;

  /// No description provided for @achievements_how_body.
  ///
  /// In en, this message translates to:
  /// **'Visit points of interest on a trail, complete trails and get your trail reports confirmed by other walkers. You can earn up to {cap} points a day.'**
  String achievements_how_body(int cap);

  /// No description provided for @achievements_rewards_note.
  ///
  /// In en, this message translates to:
  /// **'Rewards from partners are in preparation.'**
  String get achievements_rewards_note;

  /// No description provided for @achievements_error.
  ///
  /// In en, this message translates to:
  /// **'Your passport and points could not be loaded.'**
  String get achievements_error;

  /// No description provided for @achievements_offline_empty.
  ///
  /// In en, this message translates to:
  /// **'No connection and nothing saved yet.'**
  String get achievements_offline_empty;

  /// No description provided for @achievements_refresh_failed.
  ///
  /// In en, this message translates to:
  /// **'Could not update. Showing saved data.'**
  String get achievements_refresh_failed;

  /// No description provided for @achievements_screen_title.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get achievements_screen_title;

  /// No description provided for @points_screen_title.
  ///
  /// In en, this message translates to:
  /// **'Your points'**
  String get points_screen_title;

  /// No description provided for @points_total.
  ///
  /// In en, this message translates to:
  /// **'{points} points'**
  String points_total(int points);

  /// No description provided for @points_see_history.
  ///
  /// In en, this message translates to:
  /// **'See history ›'**
  String get points_see_history;

  /// No description provided for @points_footer_note.
  ///
  /// In en, this message translates to:
  /// **'Points are awarded after the walk is sent.'**
  String get points_footer_note;

  /// No description provided for @badge_to_tier.
  ///
  /// In en, this message translates to:
  /// **'to {tier}'**
  String badge_to_tier(String tier);

  /// No description provided for @badge_unit_trails.
  ///
  /// In en, this message translates to:
  /// **'trails'**
  String get badge_unit_trails;

  /// No description provided for @badge_unit_reports.
  ///
  /// In en, this message translates to:
  /// **'confirmed reports'**
  String get badge_unit_reports;

  /// No description provided for @badge_celebration_view.
  ///
  /// In en, this message translates to:
  /// **'See achievements'**
  String get badge_celebration_view;

  /// No description provided for @badge_celebration_line.
  ///
  /// In en, this message translates to:
  /// **'{track} · {tier}: {text}'**
  String badge_celebration_line(String track, String tier, String text);

  /// No description provided for @badge_achievement_distance.
  ///
  /// In en, this message translates to:
  /// **'walked {goal} km.'**
  String badge_achievement_distance(int goal);

  /// No description provided for @badge_achievement_trails.
  ///
  /// In en, this message translates to:
  /// **'completed {goal, plural, =1{1 trail} other{{goal} trails}}.'**
  String badge_achievement_trails(int goal);

  /// No description provided for @badge_achievement_reports.
  ///
  /// In en, this message translates to:
  /// **'had {goal, plural, =1{1 trail report} other{{goal} trail reports}} confirmed.'**
  String badge_achievement_reports(int goal);

  /// No description provided for @notifications_section.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get notifications_section;

  /// No description provided for @notification_badges_title.
  ///
  /// In en, this message translates to:
  /// **'Badge alerts'**
  String get notification_badges_title;

  /// No description provided for @notification_badges_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell me when I unlock a badge while the app is closed'**
  String get notification_badges_subtitle;

  /// No description provided for @notification_weekly_title.
  ///
  /// In en, this message translates to:
  /// **'Weekly summary'**
  String get notification_weekly_title;

  /// No description provided for @notification_weekly_subtitle.
  ///
  /// In en, this message translates to:
  /// **'Mondays at 09:00, with last week\'s distance'**
  String get notification_weekly_subtitle;

  /// No description provided for @notification_blocked.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off for this app.'**
  String get notification_blocked;

  /// No description provided for @notification_open_settings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get notification_open_settings;

  /// No description provided for @weekly_summary_notification_title.
  ///
  /// In en, this message translates to:
  /// **'Your week on the trails'**
  String get weekly_summary_notification_title;

  /// No description provided for @weekly_summary_notification_body.
  ///
  /// In en, this message translates to:
  /// **'You walked {distance} last week. See your walks.'**
  String weekly_summary_notification_body(String distance);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
